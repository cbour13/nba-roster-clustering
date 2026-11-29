# Decisions Log

A dated record of every analytical choice in this project (e.g. k, minPts, cutoffs, weights) and the reason for it. Entries are added in date order, newest at the bottom. If a decision is revised, add a new entry that references the earlier one rather than editing it.

<!--
Entry template:

## YYYY-MM-DD — <short title>

- **Decision:** <what was chosen, with the exact value>
- **Phase / script:** <which script it applies to>
- **Why:** <the reasoning>
- **Alternatives considered:** <other options and why they were not chosen>
- **Supersedes:** <link to earlier entry, if any>
-->

## Entries

## 2026-11-27 — Play-type possessions as season totals

- **Decision:** Pull NBA.com play-type data with `per_mode = "Totals"`, so the possessions column holds full-season counts.
- **Phase / script:** Phase 2, `r/01_get_data.R`
- **Why:** Per-game values can be recovered exactly by dividing by games played, while NBA.com's per-game values are rounded.
- **Alternatives considered:** Per game (hoopR's default, `per_mode = "PerGame"`).
- **Supersedes:** None.

## 2026-11-27 — 2025-26 salaries from ESPN; salary.csv as cross-check only

- **Decision:** Take every player's 2025-26 salary from ESPN's NBA salary pages set to 2025-26 (`https://www.espn.com/nba/salaries/_/year/2026`), saved as `data/raw/salaries_2025_26_espn.csv`. `salary.csv` (gabriel1200/site_Data) is kept only as a cross-check.
- **Phase / script:** Phase 2, `r/01b_get_salaries_espn.R`
- **Why:** `salary.csv` was last updated on 2025-06-17, before 2025 free agency, so it misses later signings and trades, and it writes missing salaries as `0.0`. ESPN covers the finished 2025-26 season from one source.
- **Alternatives considered:** Keeping `salary.csv` as the main source and filling gaps from ESPN or HoopsHype (the original plan).
- **Supersedes:** The original plan to use `salary.csv` with gaps filled from ESPN or HoopsHype.

## 2026-11-27 — Separate script for the ESPN salary scrape

- **Decision:** Put the ESPN scrape in its own script, `r/01b_get_salaries_espn.R`, and leave `r/01_get_data.R` unchanged. This is an exception to CLAUDE.md rule 3 (one script per phase): Phase 2 has two scripts.
- **Phase / script:** Phase 2, `r/01b_get_salaries_espn.R`
- **Why:** The Phase 2 prompt asked for the script to be added to `r/`. No further reason given.
- **Alternatives considered:** Adding the scrape as a second section of `r/01_get_data.R`, which would keep one script per phase.
- **Supersedes:** None.

## 2026-11-27 — Keep ESPN's repeated header rows in the raw file

- **Decision:** Save every row of ESPN's salary table, including the header row (`RK, NAME, TEAM, SALARY`) that ESPN repeats inside the table. Removing them is left to Phase 3.
- **Phase / script:** Phase 2, `r/01b_get_salaries_espn.R`
- **Why:** The raw file is saved as scraped, with no cleaning in Phase 2.
- **Alternatives considered:** Dropping the repeated header rows so that every row after the first is a player.
- **Supersedes:** None.

## 2026-11-27 — Play-type tables copied by hand from nba.com/stats

- **Decision:** The five play-type files in `data/raw/` (`playtype_pnr_handler.csv`, `playtype_isolation.csv`, `playtype_spot_up.csv`, `playtype_roll_man.csv`, `playtype_cut.csv`) were copied by hand from nba.com/stats, set to 2025-26, regular season, totals, offensive. They were not pulled by `r/01_get_data.R`.
- **Phase / script:** Phase 2. No script produced these files; `r/01_get_data.R` is unchanged.
- **Why:** hoopR timed out twice in Claude's session and failed again when the user ran `r/01_get_data.R`.
- **Alternatives considered:** Pulling the tables with hoopR through `r/01_get_data.R`, which failed.
- **Supersedes:** The plan to pull these files with `r/01_get_data.R`. The season-totals entry above still applies.

## 2026-11-28 — Use the spot-up and cut files as they are

- **Decision:** Use `playtype_spot_up.csv` and `playtype_cut.csv` as they are, even though they may be incomplete. `playtype_spot_up.csv` has exactly 400 rows, and in both files traded players are listed with only one team, while the other three play-type files list them once per team.
- **Phase / script:** Phase 2 data, used from Phase 3 on.
- **Why:** No reason given.
- **Alternatives considered:** Copying the two tables again from nba.com/stats and comparing them with the current files.
- **Supersedes:** None.

## 2026-11-28 — Use the spot-up and cut files as they are (reason recorded)

- **Decision:** Unchanged from the entry above: use `playtype_spot_up.csv` and `playtype_cut.csv` as they are.
- **Phase / script:** Phase 2 data, used from Phase 3 on.
- **Why:** Rechecking would mean copying the tables by hand again. Any players who are missing have few spot-up or cut possessions, so treating them as 0% is a small error.
- **Alternatives considered:** Copying the two tables again from nba.com/stats and comparing them with the current files.
- **Supersedes:** "2026-11-28 — Use the spot-up and cut files as they are", which had no reason recorded.

## 2026-11-28 — Basketball-Reference: one row per player for 2025-26

- **Decision:** Keep `season = 2026` and `lg = NBA`. For traded players, keep only the combined row (`2TM`, `3TM`, `4TM`) and store the teams they played for, in file order, in a `teams` column (for example `ATL, WAS`). Join Advanced, Player Shooting, Player Totals, Player Season Info and Player Play By Play on `player_id`. Keep the 12 Basketball-Reference role variables (`usg_percent`, `ast_percent`, `x3p_ar`, `f_tr`, `orb_percent`, `drb_percent`, `blk_percent`, `stl_percent`, `percent_fga_from_x0_3_range`, `percent_fga_from_x3_10_range`, `percent_fga_from_x16_3p_range`, `percent_dunks_of_fga`), plus `mp`, `age`, `experience`, `vorp`, `ws`, `bpm`, `ts_percent`, `x3p`, `x3pa` and the five position percentages.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Set in the Phase 3 prompt. The plan calls for one row per player for 2025-26.
- **Alternatives considered:** Keeping one row per team for traded players.
- **Supersedes:** None.

## 2026-11-28 — All-Star flag counts every 2026 selection

- **Decision:** `all_star` is TRUE for every player in the 2026 All-Star Selections file, including the 3 marked as replaced (Stephen Curry, Giannis Antetokounmpo, Shai Gilgeous-Alexander). That makes 28 All-Stars.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** They were selected. Being replaced because of injury doesn't change that.
- **Alternatives considered:** Counting only the 25 who were not replaced.
- **Supersedes:** None.

## 2026-11-28 — Draft round from Draft Pick History.csv

- **Decision:** Take draft year and round from `Draft Pick History.csv` (same repo and commit as the other Basketball-Reference files), joined on `player_id`. In that file, `season` is the draft year. Each player's latest NBA draft record is kept as `draft_year` and `draft_round`; undrafted players are left blank.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Needed for the rookie-scale rule. Set in the Phase 3 prompt.
- **Alternatives considered:** Approximating rookie scale by years of experience (the plan's fallback when draft round isn't available).
- **Supersedes:** None.

## 2026-11-28 — Name key for joining sources

- **Decision:** For every source: lowercase; accents removed; punctuation removed; suffixes Jr, Sr, II, III and IV removed. Three details were added by Claude to apply this rule: non-Latin letters are turned into plain Latin letters too (Basketball-Reference writes Egor Dёmin with a Cyrillic "ё"); hyphens become spaces, while other punctuation is dropped; suffixes are removed only at the end of a name.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** The play-type files have no player ID, so NBA.com and salary data can only be joined by name. Set in the Phase 3 prompt.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — Play types: combine traded players, missing = 0

- **Decision:** Clean the column names with `janitor::clean_names()`. For a traded player, sum `Poss` across his team rows and set frequency = summed `Poss` ÷ summed team totals, where a team's total possessions = `Poss` ÷ (`Freq%` / 100). Join on the name key. A player missing from a play-type file gets frequency 0. The five frequencies are stored as shares from 0 to 1: `freq_pnr_handler`, `freq_iso`, `freq_spot_up`, `freq_roll_man`, `freq_cut`. A traded player listed for only one team in a file gets that team's frequency.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Set in the Phase 3 prompt. Per the plan, a missing player didn't meet NBA.com's minimum for that play type, so 0% is used.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — ESPN salary cleaning

- **Decision:** Drop ESPN's 47 repeated header rows and the 1 non-NBA row (Maxwell Lewis, London Lions). Split `NAME` into name and position at the last comma, turn `SALARY` into a number by removing `$` and commas, and join on the name key. Whenever ESPN and `salary.csv` disagree, ESPN's number is used, and no salary is fixed by hand.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Set in the Phase 3 prompt. ESPN is the salary source.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — Hand-made name fixes

- **Decision:** Apply the 9 fixes in `data/interim/name_fixes.csv` (copy in `output/tables/name_fixes_applied.csv`): "Ronald Holland II" → "Ron Holland" in the NBA.com play types and in ESPN; and, for the salary cross-check, `salary.csv` → ESPN: Nicolas → Nic Claxton, Cameron → Cam Christie, Vincent → Vince Williams Jr., Herb → Herbert Jones, "Silva Tristan Da Silva" → Tristan da Silva, Kenyon Martin Jr. → KJ Martin, Sviatoslav → Svi Mykhailiuk.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Proposed by Claude after the name-key join; the Phase 3 prompt asked for proposed fixes to be applied and shown.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — Salary cross-check rule

- **Decision:** For players in both ESPN and `salary.csv` (after dropping `salary.csv`'s Dead Cap rows and 0.0 values), list every player whose two 2025-26 salaries differ by more than 1%. Claude measures the difference as a share of ESPN's salary, since ESPN is the number used.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Set in the Phase 3 prompt.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — contract_group

- **Decision:** Checked in this order: `two_way_or_partial` if salary is below $1,272,870; `rookie_scale` if a first-round pick in the 2022 to 2025 drafts (matched on `player_id`); `max_level` if salary is at or above 24% of the cap in `cap_reference.csv` ($37,115,280); `veteran_non_max` for everyone else with a salary; `unknown` if there's no salary. Because rookie scale is checked before salary, a first-round pick with no ESPN salary is `rookie_scale`, not `unknown`.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Set in the Phase 3 prompt. Per the plan, rookie-scale and max salaries are set by CBA rules, not chosen freely by a GM, so only veteran non-max contracts count in the value audit.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-28 — 1,000-minute filter and the "paid but barely played" table

- **Decision:** The final sample is players with `mp >= 1000`. The side table lists the 25 highest-paid players under 1,000 minutes, including players ESPN paid who didn't play in 2025-26 at all (0 minutes, `did_not_play = TRUE`).
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** The plan's sample is 2025-26 players with 1,000+ minutes, and the side table covers overpaying the main analysis can't see. The user chose to include players who didn't play, so the highest-paid players who missed the whole season (for example Tyrese Haliburton) aren't left out.
- **Alternatives considered:** Only players with a 2025-26 Basketball-Reference row in the side table.
- **Supersedes:** None.

## 2026-11-28 — contract_group: add released_and_resigned, checked first

- **Decision:** Add a contract group, `released_and_resigned`, checked before all the others: a player gets it when his ESPN salary is less than half of his 2025-26 salary in `salary.csv`. (`salary.csv` is matched on the name key with the name fixes applied, after dropping its Dead Cap rows and 0.0 values.) The rest of the order is unchanged: `two_way_or_partial` (below $1,272,870), `rookie_scale` (first-round pick, 2022 to 2025 drafts), `max_level` (24% of the cap or more, $37,115,280), `veteran_non_max`, `unknown`. ESPN's salary values are kept as they are. The same rule applies to the players in the "paid but barely played" table who didn't play.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** ESPN lists only the latest deal for players who were released and re-signed, so they would look like bargains in the value audit.
- **Alternatives considered:** None.
- **Supersedes:** "2026-11-28 — contract_group".

## 2026-11-28 — released_and_resigned kept as is after review

- **Decision:** Keep the `released_and_resigned` rule unchanged. Besides released players, it also catches players whose option was declined and who re-signed for less: for example, Moritz Wagner's $11M option was declined and he re-signed for $5M. Mike Conley's flag is correct: he was traded twice, waived, and re-signed with Minnesota in February 2026.
- **Phase / script:** Phase 3, `r/02_clean_merge.R`
- **Why:** Phase 3 review by the user. Either way, ESPN shows only the cheaper new deal, which would make these players look like bargains in the audit.
- **Alternatives considered:** Narrowing the rule to players who were released.
- **Supersedes:** None. It adds a note to "2026-11-28 — contract_group: add released_and_resigned, checked first".

## 2026-11-29 — Skewness rule: Yeo-Johnson when absolute skewness is above 1

- **Decision:** Compute the skewness of each of the 17 role variables in the 279-player table (moment coefficient, m3 / m2^1.5). Apply a Yeo-Johnson transform to every variable whose absolute skewness is above 1, with lambda fitted by maximum likelihood on the 279 players (`bestNormalize::yeojohnson`, search range −5 to 5). Ten variables are transformed: assist %, isolation, roll-man and cut frequency, 16 ft-3P share, 0-3 ft share, dunk share, offensive rebound %, block % and steal %. Defensive rebound % (0.98) is just under the cutoff and isn't transformed. The usual alternative skewness formulas pick the same ten.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Set in the Phase 4 prompt. Per the plan, one rule is applied the same way to every variable.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Shares put on a 0-100 scale before the transform

- **Decision:** Variables stored as 0-1 shares (the five play-type frequencies, 3PA rate and the four shot-location shares) are multiplied by 100 before the Yeo-Johnson transform, so every variable is transformed in 0-100 units. This only affects the six transformed shares, because z-scores don't depend on units. The tables in `data/processed` keep their 0-1 shares.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Yeo-Johnson depends on a variable's units. Fitted on 0-1 values, five of the six skewed shares hit the lambda = −5 limit, and dunk share (1.11) and roll-man frequency (1.01) stayed above the cutoff after the transform. On 0-100, all six fit with lambda between −0.1 and 0.21 and skewness near 0. The user chose 0-100 when asked.
- **Alternatives considered:** Transforming the values as stored (0-1).
- **Supersedes:** None.

## 2026-11-29 — Z-scores fitted on the 279 players

- **Decision:** After any transform, turn each of the 17 variables into a z-score using its mean and standard deviation (n − 1) among the 279 players with 1,000+ minutes.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Set in the Phase 4 prompt (fit everything on the 279 players only).
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Block weights

- **Decision:** Multiply each z-score by its block weight, 1/√m for a block of m variables: creation (usage %, assist %) 1/√2 ≈ 0.707; play type (five frequencies) 1/√5 ≈ 0.447; shot profile (3PA rate, 3-10 ft share, 16 ft-3P share) 1/√3 ≈ 0.577; interior (0-3 ft share, dunk share, FT rate, offensive and defensive rebound %, block %) 1/√6 ≈ 0.408. Each of these blocks then has total variance 1.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Per the plan, each group should count equally in the distances k-means and HDBSCAN use. A block of m standardized variables weighted by w contributes m·w² of the variance, so w = 1/√m gives each block 1. Without it, the six interior variables would dominate.
- **Alternatives considered:** Equal weight for every variable.
- **Supersedes:** None.

## 2026-11-29 — Steal % weight 0.5

- **Decision:** Weight steal % by 0.5, so it has variance 0.25.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** It then carries 1/17 of the total variance (0.25 of 4.25), the same share it would have if all 17 variables were weighted equally. The user will test 1.0 in Phase 5.
- **Alternatives considered:** 1.0, which treats steal % as a full block (to be tested in Phase 5).
- **Supersedes:** None.

## 2026-11-29 — Correlation check

- **Decision:** Compute Pearson correlations among the 17 variables after the transforms (weighting doesn't change them), save a heatmap and the full matrix, and list every pair above 0.8 in absolute value. No pair is above 0.8; the strongest is 0.76.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Set in the Phase 4 prompt. Per the plan, a pair above 0.8 is nearly measuring the same thing.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — PCA on the weighted matrix

- **Decision:** Run PCA (`prcomp`) on the weighted matrix as it is, without centering again or rescaling; the columns already have mean 0. Save PC1 to PC3 scores, the variance each component explains, and all loadings. The components are not named; the user names them from the loadings.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** Set in the Phase 4 prompt. Rescaling would undo the block weights.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Players with 500-999 minutes: same settings, nothing refitted

- **Decision:** Apply the fitted Yeo-Johnson lambdas, the 279-player z-score means and SDs, the block weights and the PCA loadings to players with 500 to 999 minutes, and save them as a separate matrix (`data/processed/weighted_matrix_500_999.csv`). Nothing is refitted on them.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** The 500-minute floor is the cutoff ESPN's Hollinger statistics use.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Regressed 3P% with 242 padded attempts

- **Decision:** League 3P% = total 3-point makes ÷ total attempts across all 582 players. Regressed 3P% = (x3p + 242 × league 3P%) ÷ (x3pa + 242) for every player, saved as a share from 0 to 1 in `data/processed/regressed_3p.csv`.
- **Phase / script:** Phase 4, `r/03_prepare_variables.R`
- **Why:** 242 is Kostya Medvedovsky's padding constant for 3P%.
- **Alternatives considered:** 320 padded attempts (the constant in the build plan, from 3P% reaching 0.7 reliability at about 750 attempts).
- **Supersedes:** None.

## 2026-11-29 — Names for the principal components

- **Decision:** Name the first three components as follows, and use these names as chart axis titles from now on:
  - **PC1: on-ball creation** (low = off-ball finisher, high = on-ball creator)
  - **PC2: perimeter spacing** (low = inside-the-arc scorer, high = spot-up shooter)
  - **PC3: steal activity** (lower = more steals, so flip the sign in charts so that higher means more steals)
- **Phase / script:** Phase 4, `r/03_prepare_variables.R` (loadings in `output/tables/pca_loadings.csv`); used in charts from Phase 5 on.
- **Why:** Named by the user from the loadings. PC1's highest loadings are assist %, usage %, 16 ft-3P share and P&R ball handler frequency; its lowest are cut frequency, offensive rebound %, dunk share and roll-man frequency. PC2's highest are 3PA rate and spot-up frequency; its lowest are 3-10 ft share, usage % and assist %. PC3 is led by steal % (−0.62).
- **Alternatives considered:** None.
- **Supersedes:** None.
