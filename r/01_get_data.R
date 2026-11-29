# 01_get_data.R
# Phase 2: get data
#
# Pulls 2025-26 regular-season, player-level, offensive play-type data from
# NBA.com with hoopR, and saves one CSV per play type to data/raw/.
#
# Columns kept: player ID, name, team, games, possessions (season totals),
# frequency and points per possession. Nothing else is cleaned, filtered
# or merged here; that is Phase 3.
#
# The other raw files (Basketball-Reference CSVs, salary.csv and
# cap_reference.csv) are not created by this script. Where they come from
# is recorded in docs/data_sources.md.

play_types <- c(
  pr_ball_handler = "PRBallHandler",
  isolation       = "Isolation",
  spot_up         = "Spotup",
  pr_roll_man     = "PRRollman",
  cut             = "Cut"
)

keep_cols <- c(
  "PLAYER_ID",         # player ID
  "PLAYER_NAME",       # name
  "TEAM_ABBREVIATION", # team
  "GP",                # games
  "POSS",              # possessions (season total)
  "POSS_PCT",          # frequency: share of the player's possessions
  "PPP"                # points per possession
)

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

for (name in names(play_types)) {
  message("Pulling ", play_types[[name]], " ...")

  res <- hoopR::nba_synergyplaytypes(
    league_id      = "00",
    per_mode       = "Totals",
    play_type      = play_types[[name]],
    player_or_team = "P",
    season         = "2025-26",
    season_type    = "Regular Season",
    type_grouping  = "Offensive"
  )

  if (!is.list(res) || length(res) == 0 || is.null(res[[1]]) || nrow(res[[1]]) == 0) {
    stop("No data returned for play type ", play_types[[name]], ".")
  }
  df <- res[[1]]

  missing <- setdiff(keep_cols, names(df))
  if (length(missing) > 0) {
    stop("Play type ", play_types[[name]], " is missing columns: ",
         paste(missing, collapse = ", "))
  }

  out <- file.path("data/raw", paste0("playtype_", name, ".csv"))
  utils::write.csv(df[, keep_cols], out, row.names = FALSE)
  message("  saved ", out, " (", nrow(df), " rows)")

  Sys.sleep(2) # pause between requests to NBA.com
}
