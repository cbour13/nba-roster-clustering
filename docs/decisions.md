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

## 2026-11-29 — Project random seed: 2026

- **Decision:** The project seed is 2026. Every script that uses randomness calls `set.seed(2026)` (CLAUDE.md rule 4); `r/04_kmeans.R` is the first.
- **Phase / script:** All phases from Phase 5 on.
- **Why:** Chosen by the user when asked. Any fixed integer works equally well; it's needed so results can be reproduced exactly.
- **Alternatives considered:** 42.
- **Supersedes:** None.

## 2026-11-29 — K-means diagnostics settings

- **Decision:** Run k-means (`stats::kmeans`, default Hartigan-Wong algorithm and settings) on the weighted 279-player matrix for k = 2 to 10, with 100 random starts each and `set.seed(2026)` before each k. For each k, record the total within-cluster sum of squares, the average silhouette (`cluster::silhouette` on Euclidean distances in the weighted matrix, the distance k-means uses), the smallest cluster size, and bootstrap stability: `fpc::clusterboot` with 100 resamples (`bootmethod = "boot"`, seed 2026), running the same 100-start k-means on each resample and recording each cluster's mean Jaccard. Profiles are saved for k = 4 to 8. Salary, VORP, Win Shares and BPM are not used. The per-k seed and the silhouette distance are how Claude applied the prompt.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** Set in the Phase 5 prompt. The user chooses k from these diagnostics. Per the plan, a mean Jaccard of 0.75 or more is stable and below 0.6 is not trustworthy.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — K-means: k = 6

- **Decision:** Use k = 6 for the k-means solution. Clusters are numbered 1 to 6 until the user names them.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** It passes the user's rules: no cluster below 0.6 Jaccard (lowest 0.672), and the smallest cluster has 33 players. It also separates lead creators from secondary guards, and pure shooters from low-usage wings, which k = 4 lumps together. Caveats: only three of the six clusters reach 0.75 Jaccard (0.884, 0.801, 0.766), and the average silhouette peaks at k = 3. Limitation: defense is measured only by steal %, block % and defensive rebound %, so defensive roles are weakly separated.
- **Alternatives considered:** k = 4 (all clusters above 0.6 Jaccard, but it combines the groups above); k = 3 (highest silhouette).
- **Supersedes:** None.

## 2026-11-29 — Final k = 6 fit, distances and centers

- **Decision:** Fit the final k = 6 solution with the same settings as the diagnostics (`set.seed(2026)`, 100 random starts), so the labels match the k = 6 column of `kmeans_labels_k2_10.csv`. Save each player's cluster and his Euclidean distance to all six centers on the weighted matrix (`data/processed/kmeans_k6_players.csv`), and the centers (`data/processed/kmeans_k6_centers.csv`).
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** Set in the Phase 5 prompt. Phase 8 uses the distances to find hybrids.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Players with 500-999 minutes: nearest k = 6 center, tentative

- **Decision:** Assign each of the 100 players with 500 to 999 minutes to his nearest k = 6 center (Euclidean distance on the weighted matrix built with the Phase 4 settings), flagged as tentative, in a separate file (`data/processed/kmeans_k6_players_500_999.csv`). They don't change the clusters or centers.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** Set in the Phase 5 prompt. They were not used to fit anything.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Steal % weight sensitivity test

- **Decision:** Rerun k = 6 with steal % at weight 1.0 and everything else the same, and compare it with the main solution (steal % at 0.5) by the adjusted Rand index (`mclust::adjustedRandIndex`) and a cross-table. To see which clusters changed most, Claude pairs each main cluster with one steal-1.0 cluster so that the most players stay together (best of all 720 one-to-one pairings). Result: adjusted Rand index 0.611, 52 of 279 players move. The main solution keeps steal % at 0.5.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** The user planned this test when setting steal % to 0.5 in Phase 4.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Decision tree for reading the k = 6 clusters

- **Decision:** Fit a classification tree (`rpart`, depth 3 at most, other settings at their defaults, `set.seed(2026)` for its internal cross-validation) that predicts the k = 6 cluster from the 17 role variables in their original units (shares 0-1, percentages as stored). Report its accuracy on the same 279 players. It is a guide to the splits that define each cluster, not a prediction model.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** Set in the Phase 5 prompt; the plan presents the tree as "how to read the clusters".
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Decision tree: depth 4, with cross-validated accuracy

- **Decision:** The main decision tree has a maximum depth of 4, with every other setting unchanged (`rpart` defaults, `set.seed(2026)`). It is the main tree figure. The depth-3 tree is kept for comparison (`output/tables/kmeans_k6_tree_comparison.csv`, `kmeans_k6_tree_rules_depth3.csv`). Both depths also get 10-fold cross-validated accuracy: Claude assigns the 279 players to 10 random folds with `set.seed(2026)`, uses the same folds for both depths, and predicts each fold with a tree fitted on the other nine. Result: depth 3 has 7 leaves, 79.9% accuracy on the fitted players and 71.0% cross-validated; depth 4 has 9 leaves, 84.2% and 76.7%. The tree is still a reading guide only and doesn't change the cluster labels.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** The user chose depth 4 because depth 3 classified only 57% of cluster 3.
- **Alternatives considered:** Depth 3.
- **Supersedes:** The depth setting in "2026-11-29 — Decision tree for reading the k = 6 clusters" (depth 3).

## 2026-11-29 — Names for the six k-means clusters

- **Decision:** 1 = Secondary guards, 2 = Versatile forwards, 3 = Lead creators, 4 = Rim bigs, 5 = Floor spacers, 6 = Low-usage wings. The names are labels only and don't change any assignment. The lookup table is `data/processed/kmeans_k6_cluster_names.csv`, and the names are used in the Phase 5 tables and the tree figure.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** Named by the user from the cluster profiles, the highest-minute players and the decision tree.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Steal % stays at 0.5; the 1.0 test is a limitation

- **Decision:** Keep steal % at weight 0.5 in the main solution. Record the steal % 1.0 test as a limitation: with steal % at 1.0, the adjusted Rand index against the main solution is 0.61 and 52 of 279 players move cluster. The steal % 1.0 labels are saved in `data/processed/kmeans_k6_steal_1.0_labels.csv` for Phase 9.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** User's decision after the sensitivity test. It confirms "2026-11-29 — Steal % weight 0.5" (Phase 4).
- **Alternatives considered:** Steal % at 1.0.
- **Supersedes:** None.

## 2026-11-29 — Versatile forwards and Low-usage wings are the hardest to describe with rules

- **Decision:** Note that clusters 2 (Versatile forwards) and 6 (Low-usage wings) are the hardest to describe with simple rules: they have the lowest cross-validated tree accuracy at depth 4 (66% and 70%). In the tree rules table, the 12-player leaf that predicts Versatile forwards (3PA rate ≥ 0.43, 0-3 ft share < 0.17, 3-10 ft share ≥ 0.16; 5 of 12 correct) is flagged as mixed. Claude flags a leaf as mixed when its predicted cluster is under half of its players; only that leaf qualifies.
- **Phase / script:** Phase 5, `r/04_kmeans.R`
- **Why:** User's note from the Phase 5 review.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Future work: better defensive data

- **Decision:** List better defensive data as future work. Defense is measured only by steal %, block % and defensive rebound %, so defensive roles are weakly separated in the clusters.
- **Phase / script:** Phase 5 review; for the limitations section of the report.
- **Why:** User's note from the Phase 5 review.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — HDBSCAN: rule for choosing the settings (set before any run)

- **Decision:** A setting (input and minPts) is acceptable only if it gives at least two clusters, labels fewer than half of the 279 players as noise, and has no cluster with a resampling Jaccard below 0.6. If several settings pass, the user chooses the one with the most useful groups for a GM, as for k. If none pass, that is reported as a finding.
- **Phase / script:** Phase 6, `r/05_hdbscan.R`
- **Why:** The user set the rule before seeing any HDBSCAN results, so the choice can't be tuned to the outcome. It mirrors the k-means rule (no cluster below 0.6 Jaccard).
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — HDBSCAN diagnostics settings

- **Decision:** Run `dbscan::hdbscan` (Euclidean distance; in R, minPts is also the smallest cluster size) for minPts = 5, 8, 10, 12, 15, 20, 25 and 30 on two inputs: (a) the 17-variable weighted matrix and (b) the PC1-PC3 scores from Phase 4. That is 16 runs. For each run, record the clusters and their sizes, the number and share of noise players, each cluster's HDBSCAN stability score, and the average membership probability. Claude records the average both over clustered players and over all players, since noise players have probability 0. For runs with at least two clusters, measure stability with `fpc::clusterboot`: 100 resamples, each an 80% subsample without replacement (223 players, `bootmethod = "subset"`), seed 2026, with noise returned as its own component and treated as noise (`noisemethod = TRUE`). Each cluster's mean Jaccard is recorded; the noise component's is not. A run "passes" when it meets the rule logged above. Runs giving the same clusters as an earlier run are marked.
- **Phase / script:** Phase 6, `r/05_hdbscan.R`
- **Why:** Set in the Phase 6 prompt. The user chooses the settings from these diagnostics.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — HDBSCAN: PCA input, minPts = 5

- **Decision:** Use HDBSCAN on the first three principal component scores (PC1-PC3 from Phase 4) with minPts = 5.
- **Phase / script:** Phase 6, `r/05_hdbscan.R`
- **Why:** It passes the user's rule. It is the most stable of the three passing runs (Jaccards 0.85 and 0.86). The PCA input passes at two settings (minPts 5 and 8), while the weighted input passes at one (minPts 5). Caveats: the clusters only appear at small minPts (none from minPts 15 on with the PCA input); membership probabilities are low (0.30 on average for clustered players); and the three components hold 72% of the variation.
- **Alternatives considered:** PCA input with minPts = 8 (Jaccards 0.75 and 0.86); weighted input with minPts = 5 (Jaccards 0.79 and 0.90).
- **Supersedes:** None.

## 2026-11-29 — Names for the HDBSCAN groups

- **Decision:** In the final HDBSCAN run (PCA input, minPts = 5), the small cluster (cluster 1, 14 players) is "Pure rim bigs", the large cluster (cluster 2, 201 players) is "Main pool", and noise (cluster 0, 64 players) is "Outliers". The names are labels only. The lookup table is `data/processed/hdbscan_group_names.csv`, and the names are used in the Phase 6 final outputs; the Part 1 diagnostics outputs keep their numbers.
- **Phase / script:** Phase 6, `r/05_hdbscan.R`
- **Why:** Named by the user from the profiles.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Final HDBSCAN outputs and robustness check

- **Decision:** Fit the final run with the same settings as the diagnostics (labels match the `pca3_minpts5` column of `hdbscan_labels.csv`). Save every player's group, membership probability and outlier score (GLOSH) to `data/processed/hdbscan_final_players.csv`. List the Pure rim bigs (sorted by minutes) and the Outliers (sorted by outlier score, highest first), with minutes and position; Claude reports position as the five play-by-play position percentages plus `main_position`, the one he played most. Profile the three groups (size, average z-scores before the block weights, average position percentages). Robustness check: compare the final labels with the weighted-matrix run at minPts = 5 by a cross-table and the adjusted Rand index, computed by Claude two ways: over all 279 players with noise as its own group (0.445), and over the 183 players clustered in both runs (0.948). Save the condensed cluster tree figure.
- **Phase / script:** Phase 6, `r/05_hdbscan.R`
- **Why:** Set in the Phase 6 prompt.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Comparing k-means and HDBSCAN

- **Decision:** Compare the six k-means roles with the three HDBSCAN groups for the 279 players: a cross-table with counts and row percentages; agreement by the adjusted Rand index and normalized mutual information, once for all 279 players with Outliers as their own group and once without the Outliers (215 players); for each role, the share of Outliers and the average outlier score (GLOSH), plus the share of players who are noise in both HDBSCAN runs (PCA and weighted input, minPts = 5); the k-means Rim bigs who are not Pure rim bigs; and the Spearman correlation between each player's outlier score and his distance to his own k-means center. Details Claude added: NMI is reported with `aricode`'s default normalization ("max") and two other common ones ("sqrt", and "sum", the arithmetic mean), since the prompt didn't name one; the average outlier score is given both for all of a role's players and for its Outliers only.
- **Phase / script:** Phase 7, `r/06_compare.R`
- **Why:** Set in the Phase 7 prompt. Results are described only; the user writes the interpretation.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Hybrid players and extremes: method (set before any run)

- **Decision:** From the saved k-means (k = 6) distances to all six centers: d1 = distance to a player's own center, d2 = distance to the next-closest center, and hybrid_ratio = d1 / d2. A player is a hybrid if the ratio is above 0.75, which equals a simplified silhouette (1 − d1/d2) below 0.25. Sensitivity checks use cutoffs of 0.70 and 0.80. A player is an extreme if d1 is above the third quartile plus 1.5 times the interquartile range of d1, measured across all 279 players. HDBSCAN found only two clusters, so its outlier score (GLOSH) is used to measure how unusual a player is, not to say which clusters he sits between.
- **Phase / script:** Phase 8, `r/07_hybrids.R`
- **Why:** The user's method, set before running anything. A simplified silhouette below 0.25 is the usual reading for "no real structure". The boxplot rule flags players far from every type. With only two HDBSCAN clusters, there is no useful "between which clusters" view from HDBSCAN.
- **Alternatives considered:** Cutoffs of 0.70 and 0.80 (as sensitivity checks); the plan's approximate HDBSCAN between-cluster distances (not used, since HDBSCAN has only two clusters).
- **Supersedes:** None.

## 2026-11-29 — Hybrid players: implementation details and exploratory step

- **Decision:** Implementation of the hybrid method logged above. "Above" means strictly greater than the cutoff. Quartiles use R's default (`quantile`, type 7). The extreme cutoff comes out at d1 > 2.0617, which 13 players pass. The hybrid label reads "own role / second role", and it is filled in only for hybrids at 0.75. Role pairs are counted both in that order and in either order. The HDBSCAN cross-check sorts players into four categories: hybrid only, extreme only, both, neither. There are 125 hybrids, so the exploratory step runs. It is k-means with k = 2 and k = 3 on the hybrids alone, using the same weighted matrix and Phase 5 settings (100 random starts, `set.seed(2026)` before each k). Each group is described by its z-scores before the block weights (relative to all 279 players), its five highest-minute players and its most common hybrid labels. All of it is marked tentative.
- **Phase / script:** Phase 8, `r/07_hybrids.R`
- **Why:** Set in the Phase 8 prompt; the details are how Claude applied it. Results are described only; the user writes the interpretation.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Value audit rules (set before any run)

- **Decision:**
  - **Main population:** veteran non-max contracts (`contract_group = veteran_non_max`) among the 279 players. Players with no salary are left out.
  - **Price index for a group:** (its total salary ÷ its total production) divided by the same ratio for the whole main population. Above 1 means the group cost more per unit of production.
  - **Two metrics:** the index is computed with VORP and with Win Shares, each with a 95% bootstrap interval (2,000 resamples of players, seed 2026).
  - **Over- or underpaid:** a group is called overpaid or underpaid only if both indexes are on the same side of 1 and neither interval includes 1. Otherwise the result is "no clear difference", or "metric-dependent" if the two indexes disagree.
  - **Hybrid test groups:** clear role; hybrid only (ratio above 0.75, not extreme); unique (extreme).
- **Phase / script:** Phase 9, `r/08_value.R`
- **Why:** The user's rules, set before running anything. Per the plan, rookie-scale and max salaries are set by CBA rules, not chosen freely by a GM, so only veteran non-max contracts count as GM decisions. Requiring VORP and Win Shares to agree guards against one metric's bias (Win Shares favor efficiency and rebounding, VORP favors high-usage box-score production).
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-29 — Value audit: implementation details

- **Decision:** How Claude applied the value audit rules logged above:
  - **Bootstrap:** each of the 2,000 resamples draws players with replacement from the whole population being tested (not within groups), with `set.seed(2026)` before each analysis. Intervals are the 2.5th and 97.5th percentiles. A resample where a group's total production is zero or negative gives no index and is left out of that interval (none occurred).
  - **"Disagree":** taken to mean the two point estimates fall on opposite sides of 1; that result is reported as metric-dependent whatever the intervals.
  - **Trend lines:** ordinary least squares of production on salary (in $ millions) within each role, separately for VORP and Win Shares, on the main population only.
  - **Clearest underpaid and overpaid players:** a player must have both residuals on the same side of 0. Each residual is divided by its role's residual standard deviation, and players are ranked by the weaker of the two scaled residuals, so a player must stand out on both metrics.
  - **Hybrid test groups:** unique means extreme, at every cutoff. Hybrid only means ratio above the cutoff and not extreme. Clear role is everyone else. The 10-player minimum for an index applies to the hybrid and HDBSCAN tests.
  - **Robustness (a):** adds the 51 veteran non-max players with 500 to 999 minutes, using their tentative k = 6 roles.
  - **Robustness (b):** relabels the main population with the steal % 1.0 clusters, matched to the main roles.
  - **Context table:** salary per unit is given only where the group has a salary and positive total production.
  - **Side table:** taken from the Phase 3 table `output/tables/top25_paid_under_1000_min.csv`, which includes players who didn't play.
- **Phase / script:** Phase 9, `r/08_value.R`
- **Why:** Needed to carry out the Phase 9 prompt. Results are described only; the user writes the interpretation.
- **Alternatives considered:** For "disagree": calling a group metric-dependent only when at least one interval excludes 1. For the clearest players: ranking by the sum of the scaled residuals.
- **Supersedes:** None.

## 2026-11-29 — Clarified price-index rule (decided after seeing results)

- **Decision:** A result is "metric-dependent" only when the two indexes (VORP and Win Shares) are on opposite sides of 1 and at least one of the two intervals excludes 1. Everything else that fails the over- or underpaid rule is "no clear difference". All Phase 9 result tables are relabeled with this rule; no numbers change.
- **Phase / script:** Phase 9, `r/08_value.R`
- **Why:** The user's clarified reading of the rule, decided after seeing the first results. Under Claude's first reading (opposite sides of 1, whatever the intervals), groups with both indexes near 1 and wide intervals were labeled metric-dependent.
- **Alternatives considered:** Claude's first reading: metric-dependent whenever the point estimates are on opposite sides of 1.
- **Supersedes:** The "disagree" reading in "2026-11-29 — Value audit: implementation details", and the "metric-dependent if they disagree" wording in "2026-11-29 — Value audit rules (set before any run)".

## 2026-11-29 — Exploratory check: price index by salary tier (decided after seeing results)

- **Decision:** Add an exploratory price index by salary tier for the main population (veteran non-max): Low = up to $5,685,000 (the 2025-26 taxpayer mid-level exception); Middle = above $5,685,000, up to $14,104,000 (the non-taxpayer mid-level exception); High = above $14,104,000. For each tier: players, total salary, total VORP and Win Shares, both price indexes with 95% bootstrap intervals, and the result under the user's rule. Repeated with the 500-999-minute veteran non-max players added, with counts of players by role and tier. Marked exploratory.
- **Phase / script:** Phase 9, `r/08_value.R`
- **Why:** Added by the user after seeing results, because the clearest overpaid players were mostly mid-size veteran deals and the clearest underpaid players mostly small deals.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-30 — Final chart colors (role-to-color table)

- **Decision:** One Okabe-Ito color per k-means role, the same in every final chart:

  | Role | Color | Hex |
  |---|---|---|
  | Secondary guards | sky blue | `#56B4E9` |
  | Versatile forwards | bluish green | `#009E73` |
  | Lead creators | vermillion | `#D55E00` |
  | Rim bigs | reddish purple | `#CC79A7` |
  | Floor spacers | orange | `#E69F00` |
  | Low-usage wings | blue | `#0072B2` |

  HDBSCAN groups: Pure rim bigs use the Rim bigs color (`#CC79A7`), since all 14 are k-means Rim bigs; Main pool, the one extra color, is Okabe-Ito black (`#000000`); Outliers are gray (`#9E9E9E`), and gray is used for nothing else. Okabe-Ito yellow (`#F0E442`) is not used because it is hard to see on a light background.
- **Phase / script:** Phase 10, `r/09_visuals.R`
- **Why:** The user asked for the Okabe-Ito colorblind-safe palette, one color per role, gray for HDBSCAN Outliers only, and one extra color for the Main pool, which Claude picked.
- **Alternatives considered:** Yellow for the Main pool (too faint on white).
- **Supersedes:** The placeholder colors used in the Phase 5 to 9 figures (those figures are unchanged).

## 2026-11-30 — Final chart design details

- **Decision:** How Claude built the Phase 10 charts. All of them come from saved outputs, and no analysis changes.
  - **2D maps:** each hull covers the 90% of a group's players closest to its center, measured in the PC1-PC2 map. HDBSCAN Outliers get no hull, since they are noise. Hybrids (ratio above 0.75) are drawn as hollow markers and the 13 unique players as triangles (hollow if also hybrid). Group names and player names are placed by one label-repel layer (seed 2026), so they don't overlap.
  - **Role profile heatmap:** colors run from blue (`#2166AC`) below average through gray (`#EBEBEB`) at zero to red (`#B2182B`) above, with each signed value printed in its cell.
  - **Price-index charts:** filled bars are VORP and outlined bars are Win Shares, with 95% intervals, a line at 1, and the result under the user's rule printed at the right. The salary-tier chart shows the main population (166 players) and is marked exploratory.
  - **Decision tree:** refitted with the same data, settings and seed as Phase 5, and checked to give the same rules.
  - **3D GIF:** rgl can't render on this machine (no OpenGL snapshot support without XQuartz), so the frames are built in R instead. Each frame rotates the PC1-PC3 scores about the vertical axis, PC3 is flipped so higher means more steals, and the view is tilted 20° from above. Points are drawn far to near, with nearer points slightly larger, and gifski joins 100 frames at 10 frames per second into a 10-second seamless loop. Roles are also shown by marker shape. Six players are labeled, one per role: Derrick White, Amen Thompson, Jokić, Gobert, DiVincenzo, Mikal Bridges.
  - **Grayscale:** every chart was checked in grayscale. Where colors alone couldn't be told apart, labels, shapes or printed values carry the groups.
- **Phase / script:** Phase 10, `r/09_visuals.R`
- **Why:** Needed to carry out the Phase 10 prompt. The titles are the user's, except the salary-against-production chart, which has a descriptive title.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-11-30 — Chart 04 remade with rgl (new file; the earlier GIF is kept)

- **Decision:** Add `output/figures/final/04b_roles_3d_rotation_rgl.gif`, the rotating 3D chart drawn with rgl, and keep `04_roles_3d_rotation.gif` unchanged. Same colors, marker shapes, six labels (Derrick White, Amen Thompson, Jokić, Gobert, DiVincenzo, Mikal Bridges), flipped PC3 and caption as the earlier GIF, and the same 10-second seamless loop (100 frames at 10 frames per second, 3.6° per frame, viewed from 20° above). rgl draws the 3D scene in an X11 window and takes a snapshot of each frame. The title, legend and caption are drawn once in R and stacked around every frame with magick. gifski joins the frames.
- **Setup this needed:** The first rgl install (Posit Package Manager binary) had no OpenGL, so rgl 1.3.36 was reinstalled from CRAN, whose macOS build includes OpenGL. The user installed XQuartz, and Claude started it (`open -a XQuartz`) so rgl could open a window. `r/09_visuals.R` skips this chart with a message if rgl can't open a window.
- **Phase / script:** Phase 10, `r/09_visuals.R`
- **Why:** Requested by the user once XQuartz was installed.
- **Alternatives considered:** None.
- **Supersedes:** The statement in "2026-11-30 — Final chart design details" that rgl can't render on this machine. That held for the first install and is no longer true.

## 2026-12-01 — Presentation deck (Phase 11)

- **Decision:** Build `slides/roster_strategy.qmd` as a Quarto revealjs deck, rendered to one self-contained file, `slides/roster_strategy.html`. It is light, uses the Phase 10 role colors and loads nothing from the web.
  - **Sections:** eight, in the order the user set, each opened by a section slide, plus an appendix.
  - **Numbers:** every number on a slide or in the speaker notes is read from `output/tables`, `data/processed` or `data/raw` by code. The mid-level exception amounts are parsed from the salary-tier labels in `value_salary_tier_index.csv`. Thresholds that appear in no table (the 0.6 and 0.75 Jaccard levels, the seed, the number of resamples) are described in words instead of typed in.
  - **Interactive charts and table:**
    - The cluster map (plotly) has buttons that switch between k-means roles and HDBSCAN groups, with hover details.
    - The 3D plot (plotly) has PC3 flipped and can be dragged to rotate.
    - The player lookup (DT) is searchable.
  - **TODO slots:** the user's slots carry only "TODO (mine)" and a one-line reminder: the executive summary, the takeaway under each results chart, three strategy slides with four slots each, and the conclusion.
  - **Static 3D still:** the appendix still of the 3D view is the first frame of the rgl GIF, saved as `output/figures/final/04c_roles_3d_still.png`.
  - **No MathJax:** the deck sets `html-math-method: plain`, so it makes no web request when it opens.
- **Phase / script:** Phase 11, `slides/roster_strategy.qmd`
- **Why:** Set in the demo prompt. Implementation details by Claude.
- **Alternatives considered:** None.
- **Supersedes:** None.

## 2026-12-01 — Presentation as a one-page website

- **Decision:** Add a web-page version of the presentation, `report/roster_strategy.qmd`, rendered to one self-contained file, `report/roster_strategy.html`. It is a single scrolling page split into the same eight sections plus the appendix, with a section menu on the left. Content, charts, interactive plotly charts, player lookup, TODO slots and table-driven numbers are the same as the deck. Slide-only features are dropped. The speaker notes become collapsible "Numbers and cautions" boxes, and the separate section slides become section headings. The page uses a simple light theme with system fonts and loads nothing from the web. The slide deck in `slides/` is kept.
- **Phase / script:** Phase 11, `report/roster_strategy.qmd`
- **Why:** The user asked for the presentation as more of a website split into sections, with a similar but simpler format.
- **Alternatives considered:** A multi-page Quarto website (one page per section). Not chosen because it would no longer be one file that works offline.
- **Supersedes:** None (the slide deck stays).

## 2026-12-01 — Presentation as a structured demo app (the only version)

- **Decision:** The presentation is a single deliverable, `report/roster_strategy.qmd`, rendered to one self-contained file, `report/roster_strategy.html`. The slide deck (`slides/`) and the one-page scrolling version are removed. The page is laid out like a dashboard app:
  - **Sidebar:** a white navigation sidebar fixed on the left at every screen width. It lists the eight sections in order, with the Visualizations & Results views (Player roles, Cluster maps, Methods compared, Hybrid players, Value audit, Player lookup) under section 5, and the Appendix.
  - **One view at a time:** each item in the sidebar opens its own view, with Previous / Next links at the bottom.
  - **Main area:** a light gray background. Each view has a header (section label, title, one-line purpose) and white cards. Number tiles on the overview are read from the tables.
  - **Same content as before:** table-driven numbers, the interactive plotly cluster map (with the k-means/HDBSCAN toggle) and 3D plot, the searchable player lookup, collapsible "Numbers and cautions" notes, and the 22 TODO (mine) slots.
  - **Charts are drawn before switching:** views start visible so the interactive charts and table render at full width, and the page switches to one view at a time once it has loaded.
  - **Offline:** no web fonts, no MathJax, no external links.
- **Phase / script:** Phase 11, `report/roster_strategy.qmd`
- **Why:** The user asked for only one version, with a sidebar on the left at all times, that feels like a structured demo rather than slides, using a Plotly app as the reference. The reference app is behind a login, so its exact styling couldn't be seen; the layout follows the usual Dash app pattern.
- **Alternatives considered:** Keeping the slide deck alongside; a single scrolling page.
- **Supersedes:** "2026-12-01 — Presentation deck (Phase 11)" and "2026-12-01 — Presentation as a one-page website".

## 2026-12-02 — Player pricing screen (added after professor feedback, after seeing results)

- **Decision:** Label each veteran non-max player (the 166-player main population) as underpriced, fairly priced, overpriced or not assessed:
  - **Standardized residuals:** divide the player's VORP and Win Shares residuals (the Phase 9 trend lines within each role, production on salary) by the standard deviation of residuals in his role.
  - **Underpriced:** both above +1. **Overpriced:** both below -1. Otherwise **fairly priced**.
  - **Low salary tier:** players in the low tier (salary up to $5,685,000, the 2025-26 taxpayer mid-level exception, the same cutoff as the Phase 9 tier check) are never labeled overpriced; a low-tier player who meets the overpriced condition is shown as **"not assessed"**. Low-tier players can still be labeled underpriced or fairly priced.
  - **A descriptive screen, not a significance test.** Statistical claims are made only for groups.
  - **Label stability:** resample players within each role 2,000 times with seed 2026, refit both trend lines on each resample, and record how often each player keeps his label. A label is **stable** at 90% or more.
  - **Implementation details chosen by Claude Code, for the user to confirm:** each resample keeps the role's size and draws with replacement; in every resample all of the role's original players are labeled again, using the refit lines and the standard deviation of the resample's own residuals (sample SD, n − 1, as in the original); stability is the share of the 2,000 resamples that give the original label.
- **Phase / script:** Phase 9, `r/08_value.R` (new section 11; nothing earlier in the script or its outputs changed). Outputs: `output/tables/value_player_labels.csv`, `value_player_label_counts.csv`, `value_player_rule_settings.csv`, `value_professor_checks.csv`. Shown in `report/roster_strategy.qmd`.
- **Why:** The professor's feedback asks for a clear definition of underpriced and overpriced players, proof that each player appears once, and salary and cap figures from the same season. No further reason given for the low-tier exception.
- **Alternatives considered:** None given.
- **Supersedes:** None. Adds a player-level screen alongside the group results in "2026-11-29 — Clarified price-index rule (decided after seeing results)".

## 2026-12-02 — Presentation changes after professor feedback

- **Decision:** In `report/roster_strategy.qmd`:
  - **Data Description:** one line stating one row per player (traded players combined), and one stating that all salary and cap figures are 2025-26.
  - **Methodology:** one card defining the player rule, including that it is a screen.
  - **Results:** a new view, "Player pricing", with counts by role (underpriced, fairly priced, overpriced, not assessed) and the players with stable labels.
  - **Hybrid players:** reduced to one results card; the hybrid share by role and the hybrid price test move to the appendix.
- **Phase / script:** Phase 11, `report/roster_strategy.qmd`
- **Why:** The professor's feedback (see the entry above).
- **Alternatives considered:** None given.
- **Supersedes:** None.

## 2026-12-04 — Player pricing screen: implementation details confirmed

- **Decision:** The user confirmed the three details listed as "for the user to confirm" in "2026-12-02 — Player pricing screen (added after professor feedback, after seeing results)":
  1. **Low tier:** a low-tier player (salary up to $5,685,000) who would meet the overpriced condition is shown as "not assessed"; low-tier players can still be labeled underpriced or fairly priced.
  2. **Resampling:** each stability resample keeps the role's size and draws players with replacement; in every resample all of the role's original players are labeled again.
  3. **Spread:** in each resample, the standard deviation comes from that resample's own residuals (sample SD, n − 1).
- **Phase / script:** Phase 9, `r/08_value.R` (section 11). No code or output changes: the 2026-12-02 run already used these details.
- **Why:** No further reason given.
- **Alternatives considered:** For the low tier, labeling every low-tier player "not assessed" (57 players). No alternatives were raised for the other two.
- **Supersedes:** None. Confirms the 2026-12-02 entry.

## 2026-12-04 — Team table for choosing a case study; traded players go to their most-minutes team (decided after seeing the Phase 9 player labels)

- **Decision:** Build one table with a row per team (30 teams) from the 279 players and the Phase 9 player labels, with each team's rank on every measure:
  1. Players in the data, and the number of Lead creators.
  2. Number of stable underpriced players, and number of stable overpriced players (labels from "2026-12-02 — Player pricing screen").
  3. Total 2025-26 salary of the team's stable overpriced players.
  4. Share of the team's Win Shares (summed over its players among the 279) that came from low-tier veteran non-max deals (salary up to $5,685,000), rookie-scale deals and two-way deals.
  - **The user's rule for traded players:** each traded player counts for the team where he played the most minutes in 2025-26 (per-team minutes from Basketball-Reference, season 2026). His whole-season numbers go to that team.
  - **Details chosen by Claude Code, for the user to confirm:** (a) "two-way deals" are the contract group `two_way_or_partial` (paid below the minimum salary: 7 players, which may include partial-season deals as well as two-way contracts); (b) ranks run from 1 = highest value on every measure, and tied teams share the best rank.
- **Phase / script:** Phase 9, `r/08_value.R` (new section 12; nothing earlier changed). Outputs: `output/tables/value_team_measures.csv`, `output/tables/value_team_traded_assignment.csv`.
- **Why:** To choose a team for a case study using the same four measures for all 30 teams. No further reason given for the traded-player rule.
- **Alternatives considered:** None given.
- **Supersedes:** None.

## 2026-12-04 — Exploratory: summer 2026 moves judged with the 2025-26 model

- **Decision (exploratory; logged before running):** 2025-26 performance is used to assess 2026-27 decisions. Every player's production, role, trend line and team context are from 2025-26; only his 2026-27 team and salary are new.
  - **A move** is one of the 279 players whose 2026-27 team differs from his 2025-26 team. Same-team players whose salary rose more than 25% are listed separately as **re-signings**.
  - **Excluded:** moves with a 2026-27 salary under $4,000,000, treated as minimum deals. Rookies and two-way players are not in the 279.
  - **Financial fit:** convert the 2026-27 salary to 2025-26 cap terms (× $154,647,000 / $164,961,000), then compute both standardized residuals against his role's 2025-26 trend line using his 2025-26 VORP and Win Shares. Label him with the existing player rule (2026-12-02 entry). Underpriced or fairly priced passes; overpriced fails. A converted salary at or above the max-level line (24% of the 2025-26 cap, the Phase 3 cutoff) or outside his role's fitted salary range is **"outside the range"**.
  - **Tactical fit:** for the new team, its share of 2025-26 minutes in each role using only the players it kept, compared with the league average share. He passes if the team was below average in his role. A Lead creator joining a team that kept two or more Lead creators fails.
  - **Verdict:** good if both pass, poor if both fail, mixed otherwise.
  - **The user's answers to questions raised before the run:**
    1. A player traded during 2025-26 has his **end-of-season team** as his 2025-26 team (a mid-season trade is not a summer move).
    2. When ESPN lists a player twice for the same team with different 2026-27 salaries, the **lower figure** is used. (For DeRozan, Caldwell-Pope and Klay Thompson the larger figure is the old contract's 2026-27 amount in `salary.csv`, still being paid after release.) Exact duplicate rows are dropped.
    3. When the financial test gives no pass or fail ("outside the range", or a low-tier player who would be overpriced and is "not assessed"), the verdict is **"not rated"**, counted separately in the team summary.
    4. The 2026-27 cap goes in a **new raw file**, `data/raw/cap_reference_2026_27.csv`; `cap_reference.csv` is not edited (CLAUDE.md rule 2).
  - **Details chosen by Claude Code, for the user to confirm:** the league average share is the share of all 2025-26 minutes played by the 279 players in each role; a team "kept" a player if he is among the 279, finished 2025-26 with that team and is listed with it in 2026-27; re-signings get the financial test only (the tactical test is about joining a new team), and all are listed with a flag for those under $4,000,000; a player's 2026-27 team is ESPN's team on the scrape date (2026-12-04), so a trade made during 2026-27 also counts as a move.
- **Phase / script:** Exploratory, after Phase 11: `r/10_offseason_2026.R`. New raw files: `data/raw/salaries_2026_27_espn.csv` (ESPN, scraped once by the script), `data/raw/cap_reference_2026_27.csv` (by hand).
- **Why:** A forward-looking, exploratory check of which summer 2026 moves were a good financial and tactical fit, as the professor asked, stating clearly that 2025-26 performance is used to assess 2026-27 decisions. Describes results only; the user writes the interpretation.
- **Alternatives considered:** Most-minutes team for traded players (66 moves at $4M+ instead of 56); the higher or neither of two ESPN salaries; "mixed" for moves with no financial result; adding rows to `cap_reference.csv`.
- **Supersedes:** None.

## 2026-12-04 — Team table: ranking and traded-player rule confirmed

- **Decision:** The user confirmed two details of "2026-12-04 — Team table for choosing a case study; traded players go to their most-minutes team (decided after seeing the Phase 9 player labels)": (1) rank 1 is the highest value on every measure, with tied teams sharing the best rank; (2) traded players count for the team where they played the most minutes in 2025-26.
- **Phase / script:** Phase 9, `r/08_value.R` (section 12). No code or output changes: the existing table already uses both.
- **Why:** No further reason given.
- **Alternatives considered:** None given.
- **Supersedes:** None. Confirms the earlier entry.

## 2026-12-11 — Python notebook for Google Colab: settings where Python has no exact match

- **Decision:** Translate the analysis in `r/03_prepare_variables.R` to `r/09_visuals.R`, and the re-pricing at 2026-27 salaries from `r/10_offseason_2026.R`, into one Python notebook, `notebooks/nba_roster_clustering.ipynb`, for Google Colab. It starts from the cleaned 279-player table (`data/processed/players_2025_26.csv`). The R version stays as it is. Same settings as R wherever possible: k = 6, 100 random starts, seed 2026, minPts 5, 2,000 resamples. Where Python has no exact match, the user chose (all as recommended):
  1. **Yeo-Johnson λ:** the same search as `bestNormalize` (maximum likelihood, λ between −5 and 5, Brent's method, tolerance 0.0001), with scipy's bounded search.
  2. **PCA signs:** fixed by a rule that reproduces R's signs: Usage % loads positive on PC1, 3PA rate positive on PC2, Steal % negative on PC3.
  3. **k-means:** scikit-learn `KMeans` (Lloyd's algorithm; R uses Hartigan-Wong), random players as starting centers as in R, 100 starts, seed 2026.
  4. **Role names:** each Python cluster takes the name of the R role it shares the most players with (one-to-one, best match). This is the only R output the notebook reads (`data/processed/kmeans_k6_players.csv`). HDBSCAN groups are named by the existing size rule.
  5. **HDBSCAN:** the `hdbscan` package with `min_cluster_size = 5` and `min_samples = 4`. That package counts core-distance neighbors without the point itself, so 4 there equals R's minPts = 5 (R: `kNNdist(x, k = minPts − 1)`). HDBSCAN stability scores are computed from the condensed tree, as in R.
  6. **Decision tree:** scikit-learn with R's `rpart` settings (Gini, depth 3 and 4, at least 20 players to split, at least 7 per leaf), then `rpart`'s complexity pruning (cp = 0.01 of the root error) written out.
  7. **Random resampling** (bootstrap Jaccard, price-index intervals, label stability, cross-validation folds): numpy's generator with seed 2026. Same methods and counts as R, different draws.
  8. **Name matching for 2026-27 salaries:** `unidecode` in place of `stringi`'s transliteration.
  9. **Charts:** matplotlib PNGs; the 2D cluster map (with the k-means / HDBSCAN toggle) and the 3D view as interactive plotly charts, in place of the GIFs.
  - **Scope (the user's answers):** everything the R scripts do (k = 2–10 diagnostics, the full HDBSCAN grid, the 500–999-minute players, all value-audit extras), the same players as R for the re-pricing (moves of $4M or more and re-signings with a raise above 25%), and no tactical test. The comparison with R is a separate script; results go to a new folder, `output_python/`, which is kept in the repository. The local test environment `.venv/` is added to `.gitignore`.
- **Phase / script:** After Phase 11. New: `notebooks/nba_roster_clustering.ipynb`, `notebooks/compare_python_r.py`, `output_python/`. Nothing in `r/`, `report/`, `output/` or `data/` changes.
- **Why:** The professor requires the project as a Python notebook that runs on Google Colab. Settings are not changed to make Python match R; differences are reported.
- **Alternatives considered:** scipy's default Yeo-Johnson fit, or R's λ values; numpy's own PCA signs; k-means++ starts or a hand-written Hartigan-Wong; naming the clusters from their profiles; scikit-learn's `HDBSCAN` (no outlier scores or condensed tree); no complexity pruning, or scikit-learn's own pruning; an R-compatible random number generator; `unicodedata` accent stripping; a rotating GIF for the 3D view.
- **Supersedes:** None.

## 2026-12-11 — The Python results are the official version; the page reads them

- **Decision:** The Python notebook (`notebooks/nba_roster_clustering.ipynb`) is the graded version, so its results are the official ones. `report/roster_strategy.qmd` now reads its tables from `output_python/tables` and `output_python/processed` and shows the notebook's figures from `output_python/figures`. The R scripts and R outputs stay untouched as a record.
  - Tables made before the analysis are still read from their original places: the cleaned player table (`data/processed/players_2025_26.csv`) and the Phase 3 tables `row_counts_phase3.csv`, `salary_crosscheck.csv` and `name_fixes_applied.csv` (`output/tables`).
  - `04c_roles_3d_still.png` has no Python version, so the page still shows R's.
  - Numbers typed into the page text and the notebook's copied text were updated to the Python results (numbers only). Sentences whose meaning changes with the Python results were left for the user to rewrite.
  - **Details chosen by Claude Code, for the user to confirm:** "roughly 40 players above 0.9" became "roughly 45" (44 in Python, 41 in R); "A fifth of Rim bigs are hybrids" became "A quarter" (24% in Python, 21% in R); "about 0.72" is unchanged (the average hybrid ratio is 0.726 in both).
- **Phase / script:** After Phase 11. `report/roster_strategy.qmd` and the notebook's text; no analysis setting changed.
- **Why:** The professor grades the Python notebook.
- **Alternatives considered:** None given.
- **Supersedes:** None. The page's earlier source of numbers (the R outputs) is kept as a record.

## 2026-12-26 — Correction: the R results are official; the Python notebook is a cross-check

- **Decision:** The R results are the official version of this analysis. The Python notebook (`notebooks/nba_roster_clustering.ipynb`, run on Google Colab) is a cross-check.
  - `docs/findings.md`, `README.md` and the report (`report/roster_strategy.qmd`, `report/roster_strategy.html`, `docs/index.html`) use the R results. The report reads `output/` and `data/processed/`, not `output_python/`.
  - `notebooks/` and `output_python/` are kept locally and are not in the repository.
  - The published Tableau dashboard was built from the Python results and stays as it is. It gives 6 of 279 players a different role than the report (Alperen Şengün, LaMelo Ball, Terance Mann, Gui Santos, Craig Porter Jr. and Dru Smith) and 5 of 166 a different pricing label. The README says so next to the link.
  - **Why the two versions differ:** the clustering input is the same, but R's k-means (Hartigan-Wong) and scikit-learn's (Lloyd) settle on slightly different clusters. The total within-cluster sum of squares is 540.675 in R and 540.772 in Python (lower is better). The random draws behind the intervals also differ.
- **Phase / script:** After Phase 11. No script or setting changes.
- **Why:** The published report, findings and README already use the R results.
- **Alternatives considered:** Keeping Python as the official version, which would mean rewriting the report, the findings and the README.
- **Supersedes:** "2026-12-11 — The Python results are the official version; the page reads them", and the statement in "2026-12-11 — Python notebook for Google Colab: settings where Python has no exact match" that `output_python/` is kept in the repository.

## 2026-12-26 — Price-index intervals: 200,000 resamples (precision fix, made after seeing results)

- **Decision:** The bootstrap intervals of every price index use 200,000 resamples instead of 2,000. The player label stability stays at 2,000. The seed (2026), the clustering, the decision rule and every other setting are unchanged.
  - **Made after seeing the results.** R and Python disagreed on Rim bigs with the same 26 players and the same index: with 2,000 resamples, the VORP interval ended at 1.003 in R and 0.990 in Python.
  - **Verdicts that changed:** Rim bigs went from no clear difference to **underpaid**, in the main population (VORP interval 0.494 to 0.993) and with the steal % 1.0 role labels, which contain the same 26 Rim bigs. Low-usage wings with the steal % 1.0 role labels went from underpaid to no clear difference (VORP interval 0.420 to 1.009).
  - **Unchanged:** every index, player label and residual. The other intervals moved slightly, with no change in verdict.
  - **How to describe Rim bigs:** narrowly underpaid, and sensitive to which players are counted. Both R robustness checks give underpaid. In the Python cross-check's versions of the same two checks, one more or one fewer player counts as a Rim big, the VORP interval ends just above 1, and the result is no clear difference.
- **Phase / script:** Phase 9, `r/08_value.R` (`n_boot_index`). Charts 06 and 07 were redrawn with the code in `r/09_visuals.R`, where the title of chart 06 changed. The findings, README and report were updated to match.
- **Why:** 2,000 resamples are too few for a result this close to 1. The end of the interval moved by a few hundredths from one seed to the next, enough to flip the verdict.
- **Alternatives considered:** Keeping 2,000 resamples and calling the result borderline.
- **Supersedes:** The 2,000 resamples for the price-index intervals in "2026-11-29 — Value audit rules (set before any run)" and "2026-11-29 — Value audit: implementation details". The 2,000 resamples for player label stability still apply.
