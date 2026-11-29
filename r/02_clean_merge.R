# 02_clean_merge.R
# Phase 3: clean and merge
#
# Builds one table with one row per player for 2025-26 from the raw files in
# data/raw/. Every rule used here is logged in docs/decisions.md. No scaling,
# transforms, PCA or clustering happen here; that is Phase 4.
#
# Inputs
#   data/raw/*                      read only (the draft file is downloaded
#                                   if it is missing, and never overwritten)
#   data/interim/name_fixes.csv     hand-made name fixes (a copy is saved to
#                                   output/tables/name_fixes_applied.csv)
# Outputs
#   data/interim/players_all_2025_26.csv   every 2025-26 player
#   data/processed/players_2025_26.csv     players with 1,000+ minutes
#   output/tables/*.csv                    checks and side tables
#
# No randomness is used, so no seed is set.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
})

raw_dir    <- "data/raw"
interim    <- "data/interim"
processed  <- "data/processed"
tables_dir <- "output/tables"
for (d in c(interim, processed, tables_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)

read_raw <- function(file, ...) {
  utils::read.csv(file.path(raw_dir, file), check.names = FALSE, na.strings = "NA",
                  fileEncoding = "UTF-8", stringsAsFactors = FALSE, ...)
}
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

# Every row removal is recorded here and saved to output/tables/row_counts_phase3.csv.
row_log <- list()
log_step <- function(source, step, before, after, players = NA, why = "") {
  row_log[[length(row_log) + 1]] <<- data.frame(
    source = source, step = step, rows_before = before, rows_after = after,
    rows_removed = before - after, players_after = players, why = why
  )
  message(sprintf("  %-22s %-48s %6d -> %6d rows (removed %d)", source, step, before, after, before - after))
}

# ---------------------------------------------------------------------------
# Name key (rule 3): lowercase, no accents, no punctuation, no suffixes.
# Non-Latin letters (e.g. the Cyrillic "ё" in Egor Dёmin) are turned into
# plain Latin letters too. Hyphens become spaces; other punctuation is removed.
# Suffixes (Jr, Sr, II, III, IV) are removed only at the end of a name.
# ---------------------------------------------------------------------------
name_key <- function(x) {
  x <- stringi::stri_trans_general(x, "Any-Latin; Latin-ASCII")
  x <- tolower(x)
  x <- gsub("-", " ", x)
  x <- gsub("[[:punct:]]", "", x)
  x <- gsub("\\s+", " ", trimws(x))
  x <- gsub("( (jr|sr|ii|iii|iv))+$", "", x)
  trimws(x)
}

# Hand-made name fixes (rule 6): each row points a name in one source at the
# matching name in another source, and the fixed row takes that name's key.
fixes_file <- file.path(interim, "name_fixes.csv")
if (!file.exists(fixes_file)) {
  stop("Missing ", fixes_file, ". Restore it from output/tables/name_fixes_applied.csv.")
}
fixes <- utils::read.csv(fixes_file, colClasses = "character", fileEncoding = "UTF-8")
fixes$times_applied <- 0L
apply_fixes <- function(names, src) {
  keys <- name_key(names)
  for (i in which(fixes$source == src)) {
    hit <- names == fixes$source_name[i]
    keys[hit] <- name_key(fixes$matched_name[i])
    fixes$times_applied[i] <<- fixes$times_applied[i] + sum(hit)
  }
  keys
}

# Team codes: NBA.com and ESPN use different team labels from Basketball-Reference.
nba_to_bref <- c(BKN = "BRK", CHA = "CHO", PHX = "PHO")
espn_to_bref <- c(
  "Atlanta Hawks" = "ATL", "Boston Celtics" = "BOS", "Brooklyn Nets" = "BRK",
  "Charlotte Hornets" = "CHO", "Chicago Bulls" = "CHI", "Cleveland Cavaliers" = "CLE",
  "Dallas Mavericks" = "DAL", "Denver Nuggets" = "DEN", "Detroit Pistons" = "DET",
  "Golden State Warriors" = "GSW", "Houston Rockets" = "HOU", "Indiana Pacers" = "IND",
  "LA Clippers" = "LAC", "Los Angeles Lakers" = "LAL", "Memphis Grizzlies" = "MEM",
  "Miami Heat" = "MIA", "Milwaukee Bucks" = "MIL", "Minnesota Timberwolves" = "MIN",
  "New Orleans Pelicans" = "NOP", "New York Knicks" = "NYK", "Oklahoma City Thunder" = "OKC",
  "Orlando Magic" = "ORL", "Philadelphia 76ers" = "PHI", "Phoenix Suns" = "PHO",
  "Portland Trail Blazers" = "POR", "Sacramento Kings" = "SAC", "San Antonio Spurs" = "SAS",
  "Toronto Raptors" = "TOR", "Utah Jazz" = "UTA", "Washington Wizards" = "WAS"
)
in_teams <- function(team, teams) mapply(function(t, ts) t %in% strsplit(ts, ", ")[[1]], team, teams)

message("Phase 3: clean and merge")

# ---------------------------------------------------------------------------
# 1. Basketball-Reference: season 2026, NBA only, combined rows for traded
#    players, list of teams, join the five stat files, All-Star flag.
# ---------------------------------------------------------------------------
message("\n1. Basketball-Reference")
bref_files <- c(
  advanced = "Advanced.csv", shooting = "Player Shooting.csv", totals = "Player Totals.csv",
  season_info = "Player Season Info.csv", play_by_play = "Player Play By Play.csv"
)
is_combined <- function(team) grepl("^[0-9]+TM$", team)

bref_2026 <- list()
bref_comb <- list()
for (nm in names(bref_files)) {
  df <- read_raw(bref_files[[nm]])
  d26 <- df |> filter(season == 2026, lg == "NBA")
  log_step(nm, "keep season 2026 (= 2025-26), NBA only", nrow(df), nrow(d26),
           n_distinct(d26$player_id), "other seasons and leagues")
  comb <- d26 |> group_by(player_id) |> filter(n() == 1 | is_combined(team)) |> ungroup()
  if (anyDuplicated(comb$player_id) || !setequal(comb$player_id, d26$player_id)) {
    stop(nm, ": a traded player has no single combined row")
  }
  log_step(nm, "traded players: keep combined row (2TM, 3TM, 4TM)", nrow(d26), nrow(comb),
           n_distinct(comb$player_id), "per-team rows of traded players")
  bref_2026[[nm]] <- d26
  bref_comb[[nm]] <- comb
}
ids <- lapply(bref_comb, `[[`, "player_id")
if (!all(vapply(ids, function(x) setequal(x, ids[[1]]), logical(1)))) {
  stop("The five Basketball-Reference files do not hold the same players")
}

team_lists <- bref_2026$advanced |>
  filter(!is_combined(team)) |>
  group_by(player_id) |>
  summarise(teams = paste(team, collapse = ", "), .groups = "drop")

bref <- bref_comb$advanced |>
  select(player_id, player, team, age, g, mp,
         usg_percent, ast_percent, x3p_ar, f_tr, orb_percent, drb_percent, blk_percent, stl_percent,
         vorp, ws, bpm, ts_percent) |>
  left_join(bref_comb$shooting |>
              select(player_id, percent_fga_from_x0_3_range, percent_fga_from_x3_10_range,
                     percent_fga_from_x16_3p_range, percent_dunks_of_fga), by = "player_id") |>
  left_join(bref_comb$totals |> select(player_id, x3p, x3pa), by = "player_id") |>
  left_join(bref_comb$season_info |> select(player_id, experience), by = "player_id") |>
  left_join(bref_comb$play_by_play |>
              select(player_id, pg_percent, sg_percent, sf_percent, pf_percent, c_percent), by = "player_id") |>
  left_join(team_lists, by = "player_id")

all_star <- read_raw("All-Star Selections.csv") |> filter(season == 2026, lg == "NBA")
bref$all_star <- bref$player_id %in% all_star$player_id   # selected, including replaced players
message(sprintf("  All-Stars flagged: %d of %d 2026 selections", sum(bref$all_star), nrow(all_star)))

# ---------------------------------------------------------------------------
# 2. Draft round from Draft Pick History.csv (same repo and commit as the
#    other Basketball-Reference files).
# ---------------------------------------------------------------------------
message("\n2. Draft history")
draft_file <- file.path(raw_dir, "Draft Pick History.csv")
if (!file.exists(draft_file)) {
  utils::download.file(
    "https://raw.githubusercontent.com/sumitrodatta/bball-reference-datasets/3981e43c07e963db539c527beb8a7b4b99ec8716/Data/Draft%20Pick%20History.csv",
    draft_file, mode = "wb", quiet = TRUE
  )
}
draft <- read_raw("Draft Pick History.csv") |> filter(lg == "NBA", !is.na(player_id))
draft_latest <- draft |>
  arrange(desc(season)) |>
  distinct(player_id, .keep_all = TRUE) |>
  transmute(player_id, draft_year = season, draft_round = round)
rookie_scale_ids <- draft |> filter(season %in% 2022:2025, round == 1) |> pull(player_id)
bref <- bref |> left_join(draft_latest, by = "player_id")
message(sprintf("  players with a draft record: %d of %d", sum(!is.na(bref$draft_year)), nrow(bref)))

# ---------------------------------------------------------------------------
# 3. Name key for Basketball-Reference.
# ---------------------------------------------------------------------------
message("\n3. Name keys")
bref$name_key <- apply_fixes(bref$player, "bref")
dup_bref <- bref |> group_by(name_key) |> filter(n() > 1) |> ungroup()
if (nrow(dup_bref) > 0) {
  print(dup_bref |> select(player, player_id, team, name_key))
  stop("Two Basketball-Reference players share a name key; tell them apart by team before joining")
}
message("  Basketball-Reference: every player has a unique name key")

# ---------------------------------------------------------------------------
# 4. Play types: clean names, combine traded players, join, 0 when missing.
# ---------------------------------------------------------------------------
message("\n4. Play types")
pt_files <- c(
  pnr_handler = "playtype_pnr_handler.csv", iso = "playtype_isolation.csv",
  spot_up = "playtype_spot_up.csv", roll_man = "playtype_roll_man.csv", cut = "playtype_cut.csv"
)
pt_long <- bind_rows(lapply(names(pt_files), function(p) {
  read_raw(pt_files[[p]]) |> janitor::clean_names() |> mutate(play_type = p)
})) |>
  mutate(
    team_bref = ifelse(team %in% names(nba_to_bref), nba_to_bref[team], team),
    name_key = apply_fixes(player, "nba_playtypes"),
    team_total_poss = poss / (freq_percent / 100)   # a team's total possessions = Poss / Freq
  )
if (any(pt_long$freq_percent <= 0)) stop("A play-type row has a frequency of 0 or less")

pt_comb <- pt_long |>
  group_by(play_type, name_key) |>
  summarise(player = first(player), n_team_rows = n(), teams = paste(team_bref, collapse = ", "),
            poss = sum(poss), total_poss = sum(team_total_poss), .groups = "drop") |>
  mutate(freq = poss / total_poss)
for (p in names(pt_files)) {
  log_step(paste0("playtype_", p), "traded players: combine per-team rows", sum(pt_long$play_type == p),
           sum(pt_comb$play_type == p), sum(pt_comb$play_type == p), "per-team rows merged into one")
}

pt_unmatched <- pt_comb |> filter(!name_key %in% bref$name_key)
pt_matched <- pt_comb |> filter(name_key %in% bref$name_key)
for (p in names(pt_files)) {
  log_step(paste0("playtype_", p), "join to Basketball-Reference on name key", sum(pt_comb$play_type == p),
           sum(pt_matched$play_type == p), NA, "no matching Basketball-Reference player")
}

# Team check: every play-type row's team should be one of the player's teams,
# and a name listed on several teams should belong to a traded player.
pt_team_check <- pt_long |>
  inner_join(bref |> select(name_key, bref_player = player, bref_team = team, teams), by = "name_key") |>
  mutate(team_ok = in_teams(team_bref, teams))
pt_multi_not_traded <- pt_comb |>
  filter(n_team_rows > 1) |>
  inner_join(bref |> select(name_key, bref_team = team), by = "name_key") |>
  filter(!is_combined(bref_team))

pt_wide <- pt_matched |>
  select(play_type, name_key, freq) |>
  pivot_wider(names_from = play_type, values_from = freq, names_prefix = "freq_")
bref <- bref |>
  left_join(pt_wide, by = "name_key") |>
  mutate(across(starts_with("freq_"), ~ coalesce(.x, 0)))   # missing = didn't qualify = 0

# ---------------------------------------------------------------------------
# 5. ESPN salaries: drop repeated headers and the non-NBA row, split name and
#    position, salaries to numbers, join on name key.
# ---------------------------------------------------------------------------
message("\n5. ESPN salaries")
espn_raw <- read_raw("salaries_2025_26_espn.csv", colClasses = "character")
espn1 <- espn_raw |> filter(!(RK == "RK" & NAME == "NAME" & TEAM == "TEAM" & SALARY == "SALARY"))
log_step("espn", "drop repeated header rows", nrow(espn_raw), nrow(espn1), nrow(espn1),
         "ESPN's header row, repeated inside the table (the file's first line is read as column names)")
non_nba <- espn1 |> filter(!TEAM %in% names(espn_to_bref))
espn2 <- espn1 |> filter(TEAM %in% names(espn_to_bref))
log_step("espn", "drop non-NBA team rows", nrow(espn1), nrow(espn2), nrow(espn2),
         paste0("non-NBA team: ", paste0(non_nba$NAME, " (", non_nba$TEAM, ")", collapse = "; ")))
espn <- espn2 |>
  mutate(
    name = trimws(sub(",[^,]*$", "", NAME)),
    espn_position = trimws(sub("^.*,", "", NAME)),
    salary = as.numeric(gsub("[$,]", "", SALARY)),
    espn_team = unname(espn_to_bref[TEAM]),
    name_key = apply_fixes(name, "espn")
  )
if (anyNA(espn$salary)) stop("An ESPN salary could not be read as a number")
if (anyDuplicated(espn$name_key)) stop("Two ESPN players share a name key; tell them apart by team")

espn_unmatched <- espn |> filter(!name_key %in% bref$name_key)
log_step("espn", "join to Basketball-Reference on name key", nrow(espn), nrow(espn) - nrow(espn_unmatched), NA,
         "no 2025-26 Basketball-Reference row (did not play)")
bref <- bref |>
  left_join(espn |> select(name_key, salary_2025_26 = salary, espn_team), by = "name_key") |>
  mutate(salary_source = ifelse(is.na(salary_2025_26), NA, "espn"))
espn_team_check <- bref |>
  filter(!is.na(espn_team)) |>
  mutate(team_ok = in_teams(espn_team, teams)) |>
  filter(!team_ok) |>
  select(player, teams, espn_team)

# ---------------------------------------------------------------------------
# 7. Cross-check ESPN against salary.csv (0.0 and Dead Cap rows ignored).
# ---------------------------------------------------------------------------
message("\n7. Salary cross-check")
sc_raw <- read_raw("salary.csv")
sc1 <- sc_raw |> filter(Player != "Dead Cap")
log_step("salary_csv", "drop Dead Cap rows", nrow(sc_raw), nrow(sc1), NA, "dead money, not players")
sc2 <- sc1 |> filter(!is.na(`2025-26`), `2025-26` != 0)
log_step("salary_csv", "drop 0.0 salaries", nrow(sc1), nrow(sc2), NA, "0.0 means no salary recorded")
sc <- sc2 |> mutate(name_key = apply_fixes(Player, "salary_csv"))
if (anyDuplicated(sc$name_key)) stop("Two salary.csv players share a name key; tell them apart by team")

crosscheck <- sc |>
  inner_join(espn |> select(name_key, espn_name = name, espn_team_name = TEAM, espn_salary = salary), by = "name_key") |>
  transmute(player = espn_name, salary_csv_name = Player, espn_team = espn_team_name,
            salary_csv_team = Team, espn_salary, salary_csv_salary = `2025-26`,
            difference = espn_salary - salary_csv_salary,
            pct_difference = round(100 * difference / espn_salary, 2))
crosscheck_disagree <- crosscheck |> filter(abs(pct_difference) > 1) |> arrange(desc(abs(pct_difference)))
sc_unmatched <- sc |> filter(!name_key %in% espn$name_key)
message(sprintf("  players in both: %d | differ by more than 1%%: %d | salary.csv players not on ESPN: %d",
                nrow(crosscheck), nrow(crosscheck_disagree), nrow(sc_unmatched)))

# ---------------------------------------------------------------------------
# 8. contract_group, checked in order.
# ---------------------------------------------------------------------------
message("\n8. Contract groups")
cap <- read_raw("cap_reference.csv")
salary_cap <- cap$value[cap$item == "salary_cap"]
min_salary_cutoff <- 1272870
max_level_cutoff <- 0.24 * salary_cap
# released_and_resigned (checked first): ESPN lists only a player's latest
# deal, so a player released and re-signed shows far less than his 2025-26
# pay. Flag him when ESPN's salary is less than half of salary.csv's.
sc_salary <- sc |> select(name_key, salary_csv_2025_26 = `2025-26`, salary_csv_team = Team)
bref <- bref |> left_join(sc_salary, by = "name_key")
contract_group <- function(salary, salary_csv, rookie) {
  case_when(
    !is.na(salary) & !is.na(salary_csv) & salary < 0.5 * salary_csv ~ "released_and_resigned",
    !is.na(salary) & salary < min_salary_cutoff ~ "two_way_or_partial",
    rookie ~ "rookie_scale",
    !is.na(salary) & salary >= max_level_cutoff ~ "max_level",
    !is.na(salary) ~ "veteran_non_max",
    TRUE ~ "unknown"
  )
}
bref$contract_group <- contract_group(bref$salary_2025_26, bref$salary_csv_2025_26,
                                      bref$player_id %in% rookie_scale_ids)
message(sprintf("  max_level cutoff: 24%% of $%s = $%s", format(salary_cap, big.mark = ","),
                format(max_level_cutoff, big.mark = ",")))

# ---------------------------------------------------------------------------
# 9. Save the full table, apply the 1,000-minute filter, save side tables.
# ---------------------------------------------------------------------------
message("\n9. Save")
role_vars <- c("usg_percent", "ast_percent", "x3p_ar", "f_tr", "orb_percent", "drb_percent",
               "blk_percent", "stl_percent", "percent_fga_from_x0_3_range", "percent_fga_from_x3_10_range",
               "percent_fga_from_x16_3p_range", "percent_dunks_of_fga",
               "freq_pnr_handler", "freq_iso", "freq_spot_up", "freq_roll_man", "freq_cut")
share_vars <- c("percent_fga_from_x0_3_range", "percent_fga_from_x3_10_range",
                "percent_fga_from_x16_3p_range", "percent_dunks_of_fga",
                "freq_pnr_handler", "freq_iso", "freq_spot_up", "freq_roll_man", "freq_cut")

players_all <- bref |>
  select(player_id, player, name_key, team, teams, age, experience, g, mp, draft_year, draft_round, all_star,
         all_of(role_vars), vorp, ws, bpm, ts_percent, x3p, x3pa,
         pg_percent, sg_percent, sf_percent, pf_percent, c_percent,
         salary_2025_26, salary_source, contract_group) |>
  arrange(desc(mp))
if (anyDuplicated(players_all$player_id)) stop("Duplicate players in the full table")
write_out(players_all, file.path(interim, "players_all_2025_26.csv"))

players <- players_all |> filter(mp >= 1000)
log_step("players", "1,000-minute filter (mp >= 1000)", nrow(players_all), nrow(players), nrow(players),
         "fewer than 1,000 minutes")
write_out(players, file.path(processed, "players_2025_26.csv"))

# Side table: the 25 highest-paid players under 1,000 minutes, including
# players ESPN paid who never played in 2025-26 (0 minutes).
dnp_all <- espn_unmatched |>
  left_join(draft |> mutate(name_key = name_key(player)) |> filter(season %in% 2022:2025, round == 1) |>
              distinct(name_key) |> mutate(rookie = TRUE), by = "name_key") |>
  left_join(sc_salary, by = "name_key") |>
  mutate(contract_group = contract_group(salary, salary_csv_2025_26, coalesce(rookie, FALSE)))
dnp <- dnp_all |>
  transmute(player = name, teams = espn_team, games = 0L, mp = 0L, salary_2025_26 = salary,
            contract_group, did_not_play = TRUE)
under_1000 <- players_all |>
  filter(mp < 1000, !is.na(salary_2025_26)) |>
  transmute(player, teams, games = g, mp, salary_2025_26, contract_group, did_not_play = FALSE)
top25_under_1000 <- bind_rows(under_1000, dnp) |>
  arrange(desc(salary_2025_26)) |>
  slice_head(n = 25) |>
  mutate(rank = row_number(), .before = 1)
write_out(top25_under_1000, file.path(tables_dir, "top25_paid_under_1000_min.csv"))

# Players flagged released_and_resigned, with both salaries.
released_and_resigned <- bind_rows(
  bref |> filter(contract_group == "released_and_resigned") |>
    transmute(player, teams, espn_team, salary_csv_team, g, mp, in_final_sample = mp >= 1000,
              did_not_play = FALSE, espn_salary = salary_2025_26, salary_csv_salary = salary_csv_2025_26),
  dnp_all |> filter(contract_group == "released_and_resigned") |>
    transmute(player = name, teams = NA_character_, espn_team, salary_csv_team, g = 0L, mp = 0L,
              in_final_sample = FALSE, did_not_play = TRUE, espn_salary = salary, salary_csv_salary = salary_csv_2025_26)
) |>
  mutate(espn_share_of_salary_csv = round(espn_salary / salary_csv_salary, 3)) |>
  arrange(desc(salary_csv_salary))
write_out(released_and_resigned, file.path(tables_dir, "released_and_resigned.csv"))

# Unmatched names, in every direction.
unmatched <- bind_rows(
  pt_unmatched |> group_by(name_key) |>
    summarise(name = first(player), team = first(teams), play_types = paste(play_type, collapse = ", "), .groups = "drop") |>
    transmute(source = "nba_playtypes", name, team, mp = NA_integer_, in_final_sample = NA,
              note = paste("no Basketball-Reference match; play types:", play_types)),
  espn_unmatched |>
    transmute(source = "espn", name, team = espn_team, mp = NA_integer_, in_final_sample = FALSE,
              note = paste0("no 2025-26 Basketball-Reference row (did not play); ESPN salary ", SALARY)),
  players_all |> filter(is.na(salary_2025_26)) |>
    transmute(source = "bref_no_espn_salary", name = player, team = teams, mp, in_final_sample = mp >= 1000,
              note = "played in 2025-26 but has no ESPN salary"),
  sc_unmatched |>
    transmute(source = "salary_csv", name = Player, team = Team, mp = NA_integer_, in_final_sample = NA,
              note = "not on ESPN's 2025-26 list (cross-check only)")
)
write_out(unmatched, file.path(tables_dir, "unmatched_names.csv"))
write_out(crosscheck_disagree, file.path(tables_dir, "salary_crosscheck.csv"))
write_out(fixes, file.path(tables_dir, "name_fixes_applied.csv"))

# Two traded players: per-team play-type rows next to the combined result.
example_keys <- pt_comb |>
  filter(n_team_rows > 1, name_key %in% bref$name_key) |>
  group_by(name_key) |>
  summarise(n_types = n(), poss = sum(poss), .groups = "drop") |>
  arrange(desc(n_types), desc(poss)) |>
  slice_head(n = 2) |>
  pull(name_key)
traded_examples <- bind_rows(
  pt_long |> filter(name_key %in% example_keys) |>
    transmute(player, play_type, row = "per team", team = team_bref, poss,
              freq = freq_percent / 100, team_total_poss = round(team_total_poss, 1)),
  pt_comb |> filter(name_key %in% example_keys) |>
    transmute(player, play_type, row = "combined", team = teams, poss,
              freq = round(freq, 4), team_total_poss = round(total_poss, 1))
) |> arrange(player, play_type, desc(row == "per team"))
write_out(traded_examples, file.path(tables_dir, "traded_playtype_examples.csv"))

# Check tables.
playtype_zeros <- data.frame(
  play_type = sub("freq_", "", grep("^freq_", names(players_all), value = TRUE)),
  zeros_all_players = sapply(players_all |> select(starts_with("freq_")), function(x) sum(x == 0)),
  zeros_final_sample = sapply(players |> select(starts_with("freq_")), function(x) sum(x == 0)),
  players_final_sample = nrow(players), row.names = NULL
)
write_out(playtype_zeros, file.path(tables_dir, "playtype_zeros.csv"))
contract_groups <- players_all |>
  count(contract_group, name = "all_players") |>
  full_join(players |> count(contract_group, name = "final_sample"), by = "contract_group") |>
  mutate(final_sample = coalesce(final_sample, 0L))
write_out(contract_groups, file.path(tables_dir, "contract_groups.csv"))
team_checks <- bind_rows(
  pt_team_check |> filter(!team_ok) |>
    transmute(check = "play-type team not among player's teams", player = bref_player, teams,
              other_team = team_bref, detail = play_type),
  pt_multi_not_traded |>
    transmute(check = "listed on several teams but not traded in Basketball-Reference", player, teams = bref_team,
              other_team = teams, detail = play_type),
  espn_team_check |>
    transmute(check = "ESPN team not among player's teams", player, teams, other_team = espn_team, detail = "")
)
write_out(team_checks, file.path(tables_dir, "team_mismatches.csv"))
row_counts <- bind_rows(row_log)
write_out(row_counts, file.path(tables_dir, "row_counts_phase3.csv"))

checks <- data.frame(
  check = c("duplicate players in final table",
            "missing values in the 17 role variables (final table)",
            "share variables outside 0-1 (final table)",
            "players with a salary (final table)",
            "name fixes applied / in file"),
  result = c(sum(duplicated(players$player_id)),
             sum(is.na(players[role_vars])),
             sum(players[share_vars] < 0 | players[share_vars] > 1, na.rm = TRUE),
             sprintf("%d of %d", sum(!is.na(players$salary_2025_26)), nrow(players)),
             sprintf("%d / %d", sum(fixes$times_applied > 0), nrow(fixes)))
)
write_out(checks, file.path(tables_dir, "checks_phase3.csv"))

message("\nDone.")
message(sprintf("  data/interim/players_all_2025_26.csv: %d players", nrow(players_all)))
message(sprintf("  data/processed/players_2025_26.csv:   %d players", nrow(players)))
print(checks, row.names = FALSE)
