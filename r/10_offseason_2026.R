# 10_offseason_2026.R
# Exploratory: summer 2026 moves judged with the 2025-26 model
#
# 2025-26 performance is used to assess 2026-27 decisions. Every player's
# production, role, trend line and team context are from 2025-26; only his
# 2026-27 team and salary are new. The user's rules are logged in
# docs/decisions.md ("Exploratory: summer 2026 moves", 2026-12-04).
#
# Inputs (read only)
#   data/raw/salaries_2026_27_espn.csv      ESPN 2026-27 salaries (scraped here once, as scraped)
#   data/raw/cap_reference.csv, data/raw/cap_reference_2026_27.csv
#   data/interim/name_fixes.csv             Phase 3 name fixes
#   data/processed/players_2025_26.csv, kmeans_k6_players.csv, value_residuals.csv
# Outputs: see section 6.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
})

read_csv  <- function(path, ...) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE, ...)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")
tables_dir <- "output/tables"

# ---------------------------------------------------------------------------
# 1. ESPN 2026-27 salaries: the Phase 2 scraper (r/01b_get_salaries_espn.R),
#    copied here with the season changed. It runs only if the raw file is not
#    there yet, so the saved raw file is never overwritten.
# ---------------------------------------------------------------------------
espn_file <- "data/raw/salaries_2026_27_espn.csv"
if (!file.exists(espn_file)) {
  base_url     <- "https://www.espn.com/nba/salaries/_/year/2027"
  season_label <- "2026-2027"
  get_page <- function(url) {
    resp <- httr2::request(url) |>
      httr2::req_user_agent("Mozilla/5.0") |>
      httr2::req_timeout(60) |>
      httr2::req_perform()
    page <- httr2::resp_body_html(resp)
    selected <- rvest::html_text2(rvest::html_elements(page, "option[selected]"))
    if (!season_label %in% selected) stop("ESPN page is not set to ", season_label, ": ", url)
    page
  }
  get_table <- function(page, url) {
    tbl <- rvest::html_element(page, "table.tablehead")
    if (inherits(tbl, "xml_missing")) stop("No salary table found on ", url)
    rvest::html_table(tbl, header = FALSE, convert = FALSE)
  }
  first <- get_page(base_url)
  page_text <- rvest::html_text2(rvest::html_element(first, ".page-numbers"))
  n_pages <- as.integer(sub(".*of\\s+(\\d+).*", "\\1", page_text))
  if (is.na(n_pages)) stop("Could not read the number of pages from ESPN.")
  message("ESPN 2026-27 salaries: ", n_pages, " pages")
  tables <- vector("list", n_pages)
  tables[[1]] <- get_table(first, base_url)
  for (p in seq_len(n_pages)[-1]) {
    Sys.sleep(1) # pause between requests to ESPN
    url <- paste0(base_url, "/page/", p)
    tables[[p]] <- get_table(get_page(url), url)
  }
  all_rows <- do.call(rbind, tables)
  if (!identical(unname(unlist(all_rows[1, ])), c("RK", "NAME", "TEAM", "SALARY"))) {
    stop("ESPN's table does not start with the expected header row.")
  }
  utils::write.table(all_rows, espn_file, sep = ",", row.names = FALSE, col.names = FALSE,
                     qmethod = "double", fileEncoding = "UTF-8")
  message("Saved ", espn_file, " (", nrow(all_rows), " table rows)")
}

# ---------------------------------------------------------------------------
# 2. Clean the 2026-27 salaries and match names the Phase 3 way (same name
#    key, same hand-made fixes for ESPN, same team codes).
# ---------------------------------------------------------------------------
name_key <- function(x) {   # as in r/02_clean_merge.R
  x <- stringi::stri_trans_general(x, "Any-Latin; Latin-ASCII")
  x <- tolower(x)
  x <- gsub("-", " ", x)
  x <- gsub("[[:punct:]]", "", x)
  x <- gsub("\\s+", " ", trimws(x))
  x <- gsub("( (jr|sr|ii|iii|iv))+$", "", x)
  trimws(x)
}
fixes <- read_csv("data/interim/name_fixes.csv", colClasses = "character")
apply_fixes <- function(names, src) {
  keys <- name_key(names)
  for (i in which(fixes$source == src)) keys[names == fixes$source_name[i]] <- name_key(fixes$matched_name[i])
  keys
}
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
espn_raw <- read_csv(espn_file, colClasses = "character")
espn_all <- espn_raw |>
  filter(!(RK == "RK" & NAME == "NAME")) |>
  mutate(name = trimws(sub(",[^,]*$", "", NAME)), salary = as.numeric(gsub("[$,]", "", SALARY)),
         team_2026_27 = unname(espn_to_bref[TEAM]), name_key = apply_fixes(name, "espn"))
stopifnot(!anyNA(espn_all$salary))
non_nba <- espn_all |> filter(is.na(team_2026_27))
espn_nba <- espn_all |> filter(!is.na(team_2026_27))
# Exact copies (same player, team and salary) are dropped. A player listed
# twice for the same team with different salaries keeps the lower figure
# (the user's rule; the larger one can be an old contract still being paid).
espn_dedup <- espn_nba |> distinct(name_key, team_2026_27, salary, .keep_all = TRUE)
double_listed <- espn_dedup |> group_by(name_key) |> filter(n() > 1) |>
  summarise(espn_name = first(name), teams = paste(unique(team_2026_27), collapse = "/"),
            salaries = paste(sort(salary, decreasing = TRUE), collapse = " | "), salary_used = min(salary), .groups = "drop")
if (any(grepl("/", double_listed$teams))) stop("A player is listed under two teams; that needs a rule from the user.")
espn <- espn_dedup |> group_by(name_key) |> slice_min(salary, n = 1, with_ties = FALSE) |> ungroup()

players <- read_csv("data/processed/players_2025_26.csv")
km      <- read_csv("data/processed/kmeans_k6_players.csv")
base <- players |>
  select(player_id, player, name_key, team, teams, mp, vorp, ws, salary_2025_26, contract_group) |>
  inner_join(km |> select(player_id, role = km_name), by = "player_id") |>
  # 2025-26 team: the end-of-season team for players traded during the season.
  mutate(team_2025_26 = ifelse(grepl("^[0-9]+TM$", team), sub(".*, ", "", teams), team)) |>
  left_join(espn |> select(name_key, espn_name = name, team_2026_27, salary_2026_27 = salary), by = "name_key")
stopifnot(nrow(base) == 279, !anyDuplicated(base$player_id))
matched <- base |> filter(!is.na(team_2026_27))

# ---------------------------------------------------------------------------
# 3. Financial fit: the 2026-27 salary in 2025-26 cap terms against the
#    player's role trend lines (refit exactly as in Phase 9, section 4).
# ---------------------------------------------------------------------------
cap25 <- read_csv("data/raw/cap_reference.csv")
cap26 <- read_csv("data/raw/cap_reference_2026_27.csv")
cap_2025_26 <- cap25$value[cap25$item == "salary_cap"]
cap_2026_27 <- cap26$value[cap26$item == "salary_cap"]
max_line    <- 0.24 * cap_2025_26   # Phase 3 max-level cutoff
low_tier    <- 5685000              # Phase 9 low tier (2025-26 taxpayer mid-level exception)
z_cut       <- 1                    # Phase 9 player rule
resid <- read_csv("data/processed/value_residuals.csv")
fits <- bind_rows(lapply(split(resid, resid$role), function(r) {
  x <- r$salary_2025_26 / 1e6
  fv <- lm(r$vorp ~ x); fw <- lm(r$ws ~ x)
  stopifnot(isTRUE(all.equal(unname(round(resid(fv), 4)), r$resid_vorp, tolerance = 1e-6)),
            isTRUE(all.equal(unname(round(resid(fw), 4)), r$resid_ws, tolerance = 1e-6)))
  data.frame(role = r$role[1], a_vorp = coef(fv)[1], b_vorp = coef(fv)[2], sd_vorp = sd(resid(fv)),
             a_ws = coef(fw)[1], b_ws = coef(fw)[2], sd_ws = sd(resid(fw)),
             role_salary_min = min(r$salary_2025_26), role_salary_max = max(r$salary_2025_26))
}))
financial <- function(df) {
  df |>
    left_join(fits, by = "role") |>
    mutate(salary_2026_27_in_2025_26_terms = round(salary_2026_27 * cap_2025_26 / cap_2026_27),
           s_m = salary_2026_27_in_2025_26_terms / 1e6,
           z_vorp = (vorp - (a_vorp + b_vorp * s_m)) / sd_vorp,
           z_ws   = (ws - (a_ws + b_ws * s_m)) / sd_ws,
           outside = salary_2026_27_in_2025_26_terms >= max_line |
                     salary_2026_27_in_2025_26_terms < role_salary_min | salary_2026_27_in_2025_26_terms > role_salary_max,
           financial_label = case_when(
             outside ~ "outside the range",
             z_vorp > z_cut & z_ws > z_cut ~ "underpriced",
             z_vorp < -z_cut & z_ws < -z_cut & salary_2026_27_in_2025_26_terms <= low_tier ~ "not assessed",
             z_vorp < -z_cut & z_ws < -z_cut ~ "overpriced",
             TRUE ~ "fairly priced"),
           financial_test = case_when(financial_label %in% c("underpriced", "fairly priced") ~ "pass",
                                      financial_label == "overpriced" ~ "fail",
                                      TRUE ~ "no result"),
           z_vorp = round(z_vorp, 3), z_ws = round(z_ws, 3)) |>
    select(-a_vorp, -b_vorp, -sd_vorp, -a_ws, -b_ws, -sd_ws, -s_m, -outside)
}

# ---------------------------------------------------------------------------
# 4. Tactical fit: each team's 2025-26 minutes by role among the players it
#    kept, against the league share (all 279 players' 2025-26 minutes).
# ---------------------------------------------------------------------------
role_levels <- read_csv("data/processed/kmeans_k6_cluster_names.csv") |> arrange(cluster) |> pull(name)
league <- base |> group_by(role) |> summarise(league_mp = sum(mp), .groups = "drop") |>
  mutate(league_share = league_mp / sum(league_mp))
kept <- matched |> filter(team_2026_27 == team_2025_26)
team_codes <- sort(unname(espn_to_bref))
kept_shares <- expand.grid(team = team_codes, role = role_levels, stringsAsFactors = FALSE) |>
  left_join(kept |> group_by(team = team_2026_27, role) |> summarise(kept_mp = sum(mp), kept_players = n(), .groups = "drop"),
            by = c("team", "role")) |>
  mutate(kept_mp = coalesce(kept_mp, 0L), kept_players = coalesce(kept_players, 0L)) |>
  # if/else, not ifelse(): ifelse() returns one value for a one-value test,
  # which would give every role the team's first share.
  group_by(team) |> mutate(kept_share = if (sum(kept_mp) > 0) kept_mp / sum(kept_mp) else 0) |> ungroup() |>
  left_join(league |> select(role, league_share), by = "role") |>
  mutate(below_league = kept_share < league_share)
stopifnot(all(tapply(kept_shares$kept_mp, kept_shares$team, sum) > 0))   # every team kept someone
stopifnot(all(abs(tapply(kept_shares$kept_share, kept_shares$team, sum) - 1) < 1e-9),   # shares add to 1 per team
          all(abs(kept_shares$kept_share - kept_shares$kept_mp / ave(kept_shares$kept_mp, kept_shares$team, FUN = sum)) < 1e-12))
write_out(kept_shares |> mutate(kept_share = round(kept_share, 4), league_share = round(league_share, 4)) |>
            arrange(team, match(role, role_levels)),
          file.path(tables_dir, "offseason_2026_kept_role_shares.csv"))
lc_kept <- kept_shares |> filter(role == "Lead creators") |> select(team, lead_creators_kept = kept_players)

# ---------------------------------------------------------------------------
# 5. Moves and re-signings.
# ---------------------------------------------------------------------------
changed <- matched |> filter(team_2026_27 != team_2025_26)
moves <- changed |>
  filter(salary_2026_27 >= 4000000) |>
  financial() |>
  left_join(kept_shares |> select(team, role, new_team_kept_share = kept_share, league_share),
            by = c("team_2026_27" = "team", "role")) |>
  left_join(lc_kept, by = c("team_2026_27" = "team")) |>
  mutate(tactical_test = case_when(role == "Lead creators" & lead_creators_kept >= 2 ~ "fail",
                                   new_team_kept_share < league_share ~ "pass",
                                   TRUE ~ "fail"),
         verdict = case_when(financial_test == "no result" ~ "not rated",
                             financial_test == "pass" & tactical_test == "pass" ~ "good",
                             financial_test == "fail" & tactical_test == "fail" ~ "poor",
                             TRUE ~ "mixed"),
         new_team_kept_share = round(new_team_kept_share, 4), league_share = round(league_share, 4)) |>
  transmute(player, role, team_2025_26, team_2026_27, salary_2025_26, salary_2026_27, salary_2026_27_in_2025_26_terms,
            vorp_2025_26 = vorp, ws_2025_26 = ws, z_vorp, z_ws, financial_label, financial_test,
            new_team_kept_share, league_share, lead_creators_kept, tactical_test, verdict) |>
  arrange(team_2026_27, player)
write_out(moves, file.path(tables_dir, "offseason_2026_moves.csv"))

resignings <- matched |>
  filter(team_2026_27 == team_2025_26, !is.na(salary_2025_26), salary_2026_27 > 1.25 * salary_2025_26) |>
  financial() |>
  transmute(player, role, team = team_2026_27, salary_2025_26, salary_2026_27,
            salary_rise_pct = round(100 * (salary_2026_27 / salary_2025_26 - 1), 1),
            under_4m = salary_2026_27 < 4000000, salary_2026_27_in_2025_26_terms,
            vorp_2025_26 = vorp, ws_2025_26 = ws, z_vorp, z_ws, financial_label, financial_test) |>
  arrange(team, player)
write_out(resignings, file.path(tables_dir, "offseason_2026_resignings.csv"))

# ---------------------------------------------------------------------------
# 6. Team summary, matching record and counts.
# Outputs
#   output/tables/offseason_2026_moves.csv              one row per move ($4M+)
#   output/tables/offseason_2026_resignings.csv         same-team players with a 25%+ raise
#   output/tables/offseason_2026_team_summary.csv       good / mixed / poor / not rated by new team
#   output/tables/offseason_2026_kept_role_shares.csv   kept 2025-26 minutes by role, per team
#   output/tables/offseason_2026_matching.csv           counts, unmatched players, double-listed players
# ---------------------------------------------------------------------------
team_summary <- data.frame(team = team_codes) |>
  left_join(moves |> count(team = team_2026_27, verdict) |> tidyr::pivot_wider(names_from = verdict, values_from = n),
            by = "team")
for (v in c("good", "mixed", "poor", "not rated")) if (!v %in% names(team_summary)) team_summary[[v]] <- NA
team_summary <- team_summary |>
  mutate(across(c(good, mixed, poor, `not rated`), ~ coalesce(as.integer(.x), 0L)),
         moves = good + mixed + poor + `not rated`) |>
  select(team, moves, good, mixed, poor, not_rated = `not rated`) |>
  arrange(desc(good), desc(moves), team)
write_out(team_summary, file.path(tables_dir, "offseason_2026_team_summary.csv"))

unmatched <- base |> filter(is.na(team_2026_27))
matching <- bind_rows(
  data.frame(item = c("players in the 2025-26 data", "matched in ESPN 2026-27", "not found in ESPN 2026-27",
                      "on the same team", "on a different team (moves)", "moves excluded (2026-27 salary under $4,000,000)",
                      "moves kept", "re-signings (same team, salary up more than 25%)",
                      "ESPN rows (players)", "ESPN exact duplicate rows dropped", "ESPN players listed twice with different salaries",
                      "ESPN players on non-NBA teams", "2026-27 salary cap (data/raw/cap_reference_2026_27.csv)"),
             detail = c(nrow(base), nrow(matched), nrow(unmatched), nrow(kept), nrow(changed),
                        sum(changed$salary_2026_27 < 4000000), nrow(moves), nrow(resignings),
                        nrow(espn_all), nrow(espn_nba) - nrow(espn_dedup), nrow(double_listed), nrow(non_nba),
                        format(cap_2026_27, big.mark = ","))),
  data.frame(item = paste0("not found: ", unmatched$player),
             detail = sprintf("2025-26 team %s, contract group %s", unmatched$team_2025_26, unmatched$contract_group)),
  data.frame(item = paste0("listed twice: ", double_listed$espn_name),
             detail = sprintf("%s; salaries %s; lower used (%s)%s", double_listed$teams,
                              gsub(" \\| ", " and ", sapply(strsplit(double_listed$salaries, " \\| "), function(s) paste(format(as.numeric(s), big.mark = ","), collapse = " | "))),
                              format(double_listed$salary_used, big.mark = ","),
                              ifelse(double_listed$name_key %in% base$name_key, "; among the 279", "")))
)
write_out(matching, file.path(tables_dir, "offseason_2026_matching.csv"))

message("Exploratory: summer 2026 moves (2025-26 performance used to assess 2026-27 decisions)")
print(matching, row.names = FALSE)
print(table(moves$verdict))

# ---------------------------------------------------------------------------
# 7. Figure: the moves as a visual table, grouped by verdict. Role colors and
#    the blue-gray-red scale for signed values are the Phase 10 ones
#    (docs/decisions.md). Test results are shown by shape and word, not
#    color, so they can't be mistaken for role colors.
# Output: output/figures/offseason_2026_moves_table.png
# ---------------------------------------------------------------------------
suppressPackageStartupMessages(library(ggplot2))
role_cols <- c("Secondary guards" = "#56B4E9", "Versatile forwards" = "#009E73", "Lead creators" = "#D55E00",
               "Rim bigs" = "#CC79A7", "Floor spacers" = "#E69F00", "Low-usage wings" = "#0072B2")
ink <- "#191919"; ink_2 <- "#555555"; rule_col <- "#D9D9D9"; band_col <- "#F5F6F7"
money_m <- function(x) sprintf("$%.1fM", x / 1e6)
verdict_groups <- data.frame(
  verdict = c("good", "mixed", "poor", "not rated"),
  title = c("Good: both tests pass", "Mixed: one test passes, one fails", "Poor: both tests fail",
            "Not rated: the financial test has no result (salary outside the role's range, or not assessed)"))
rows <- list(); y <- -0.7
for (g in seq_len(nrow(verdict_groups))) {
  dg <- moves |> filter(verdict == verdict_groups$verdict[g]) |> arrange(team_2026_27, player)
  y <- y + 1.3
  rows[[length(rows) + 1]] <- data.frame(kind = "group", y = y, text = sprintf("%s  (%d)", verdict_groups$title[g], nrow(dg)))
  if (nrow(dg) == 0) {
    y <- y + 1
    rows[[length(rows) + 1]] <- data.frame(kind = "none", y = y, text = "No moves")
  } else {
    dg$y <- y + seq_len(nrow(dg)); dg$band <- seq_len(nrow(dg)) %% 2 == 0; y <- max(dg$y)
    rows[[length(rows) + 1]] <- dg |> mutate(kind = "move")
  }
}
tab <- bind_rows(rows) |> mutate(y = -y)
mv  <- tab |> filter(kind == "move") |>
  mutate(move = paste0(team_2025_26, " → ", team_2026_27),
         fin_shape = case_when(financial_test == "pass" ~ "pass", financial_test == "fail" ~ "fail", TRUE ~ "none"),
         tac_text = paste0(sprintf("%.1f%% vs %.1f%%", 100 * new_team_kept_share, 100 * league_share),
                           ifelse(role == "Lead creators" & lead_creators_kept >= 2,
                                  sprintf("  ·  %d Lead creators kept", lead_creators_kept), "")))
zl <- ceiling(2 * max(abs(c(mv$z_vorp, mv$z_ws)))) / 2
zcells <- bind_rows(mv |> transmute(y, x = 8.3, z = z_vorp), mv |> transmute(y, x = 9.15, z = z_ws))
z_pal  <- scales::div_gradient_pal("#2166AC", "#EBEBEB", "#B2182B", "Lab")
zcells$fill_hex <- z_pal(scales::rescale_mid(zcells$z, to = c(0, 1), from = c(-zl, zl), mid = 0))
# Value text: dark ink or white, whichever contrasts more with the cell (relative luminance).
lum <- function(hex) { v <- grDevices::col2rgb(hex) / 255; v <- ifelse(v <= 0.03928, v / 12.92, ((v + 0.055) / 1.055)^2.4)
  0.2126 * v[1, ] + 0.7152 * v[2, ] + 0.0722 * v[3, ] }
zcells$text_col <- ifelse((lum(zcells$fill_hex) + 0.05) / (lum(ink) + 0.05) >= 1.05 / (lum(zcells$fill_hex) + 0.05), ink, "white")
cols_x <- c(player = 0, move = 2.45, role = 3.75, new = 6.35, conv = 7.65, zv = 8.3, zw = 9.15, fin = 9.75, tac = 11.6)
heads <- data.frame(x = cols_x[c("player", "move", "role", "new", "conv", "zv", "zw", "fin", "tac")],
                    hj = c(0, 0, 0, 1, 1, 0.5, 0.5, 0, 0),
                    label = c("Player", "Move", "Role (2025-26)", "2026-27\nsalary", "In 2025-26\ncap terms",
                              "VORP\nstd.", "Win Shares\nstd.", "Financial test", "Tactical test:\nnew team's kept share vs league"))
y_min <- min(tab$y)
p_tab <- ggplot() +
  geom_rect(data = mv |> filter(band), aes(xmin = -0.1, xmax = 15.3, ymin = y - 0.5, ymax = y + 0.5), fill = band_col) +
  geom_segment(data = tab |> filter(kind == "group", y < max(y)), aes(x = -0.1, xend = 15.3, y = y + 0.55, yend = y + 0.55),
               colour = rule_col, linewidth = 0.4) +
  geom_text(data = tab |> filter(kind == "group"), aes(x = 0, y = y, label = text), hjust = 0, fontface = "bold", size = 3.9, colour = ink) +
  geom_text(data = tab |> filter(kind == "none"), aes(x = 0.15, y = y, label = text), hjust = 0, size = 3.4, colour = ink_2, fontface = "italic") +
  geom_text(data = heads, aes(x = x, y = 0.55, label = label, hjust = hj), vjust = 0, size = 3.2, colour = ink_2, lineheight = 0.9) +
  geom_segment(aes(x = -0.1, xend = 15.3, y = 0.3, yend = 0.3), colour = ink, linewidth = 0.5) +
  geom_text(data = mv, aes(x = cols_x["player"], y = y, label = player), hjust = 0, size = 3.4, colour = ink) +
  geom_text(data = mv, aes(x = cols_x["move"], y = y, label = move), hjust = 0, size = 3.4, colour = ink) +
  geom_point(data = mv, aes(x = cols_x["role"] + 0.07, y = y), fill = unname(role_cols[mv$role]), shape = 22, size = 3.2, colour = "white", stroke = 0.3) +
  geom_text(data = mv, aes(x = cols_x["role"] + 0.25, y = y, label = role), hjust = 0, size = 3.4, colour = ink) +
  geom_text(data = mv, aes(x = cols_x["new"], y = y, label = money_m(salary_2026_27)), hjust = 1, size = 3.4, colour = ink) +
  geom_text(data = mv, aes(x = cols_x["conv"], y = y, label = money_m(salary_2026_27_in_2025_26_terms)), hjust = 1, size = 3.4, colour = ink_2) +
  # Std. cells: the Phase 10 blue-gray-red scale, value printed in each cell.
  geom_tile(data = zcells, aes(x = x, y = y), fill = zcells$fill_hex, width = 0.78, height = 0.84, colour = "white", linewidth = 0.6) +
  geom_text(data = zcells, aes(x = x, y = y, label = sprintf("%+.2f", z)), size = 3.2,
            colour = zcells$text_col) +
  geom_point(data = mv, aes(x = cols_x["fin"] + 0.07, y = y, shape = fin_shape), size = 2.6, stroke = 0.9, colour = ink) +
  geom_text(data = mv, aes(x = cols_x["fin"] + 0.25, y = y, label = financial_label), hjust = 0, size = 3.4, colour = ink) +
  geom_point(data = mv, aes(x = cols_x["tac"] + 0.07, y = y, shape = tactical_test), size = 2.6, stroke = 0.9, colour = ink) +
  geom_text(data = mv, aes(x = cols_x["tac"] + 0.25, y = y, label = tac_text), hjust = 0, size = 3.4, colour = ink) +
  scale_shape_manual(values = c(pass = 16, fail = 1, none = 45), guide = "none") +
  coord_cartesian(xlim = c(-0.1, 15.3), ylim = c(y_min - 0.7, 1.7), expand = FALSE, clip = "off") +
  labs(title = "Summer 2026 moves, judged with the 2025-26 model",
       subtitle = sprintf(paste0("Exploratory: 2025-26 performance is used to assess 2026-27 decisions. %d moves of $4M or more ",
                                 "(%d of the %d players were found in ESPN's 2026-27 salaries; %d changed teams; %d moves under $4M left out)."),
                          nrow(moves), nrow(matched), nrow(base), nrow(changed), sum(changed$salary_2026_27 < 4000000)),
       caption = paste0("● pass   ○ fail   – no result.   Std. = distance from the role's 2025-26 salary trend line, in standard deviations ",
                        "(blue below the line, red above), using the 2026-27 salary in 2025-26 cap terms.\n",
                        "Financial test: underpriced or fairly priced passes, overpriced fails. Tactical test: passes if the new team's share of 2025-26 minutes in the ",
                        "player's role, among the players it kept, is below the league share;\na Lead creator fails if the team kept two or more Lead creators. ",
                        "Rows within each group are sorted by new team.")) +
  theme_void(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold", size = 15, margin = margin(b = 4)),
        plot.subtitle = element_text(colour = ink_2, size = 10.5, margin = margin(b = 16)),
        plot.caption = element_text(colour = ink_2, size = 9, hjust = 0, lineheight = 1.15, margin = margin(t = 12)),
        plot.margin = margin(18, 22, 14, 18), plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path("output/figures", "offseason_2026_moves_table.png"), p_tab,
       width = 15.6, height = 2.4 + 0.27 * (abs(y_min) + 3), dpi = 200, device = ragg::agg_png, bg = "white", limitsize = FALSE)
message("Saved output/figures/offseason_2026_moves_table.png")
