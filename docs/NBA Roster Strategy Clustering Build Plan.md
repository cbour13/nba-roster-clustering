# NBA Roster Strategy Clustering: Build Plan

Nov 24, 2026 · @lord

Group 2025-26 NBA players into types by how they are used on the court, then audit what teams paid each type against what it produced, and turn that into recommendations for how a GM should build a roster under the apron-era salary cap. Everything is built in R in RStudio, with Claude Code as an assistant, from free public data. The plan covers every class requirement: k-means and HDBSCAN, a comparison of the two, clusters interpreted in business terms, and specific strategies for at least two clusters.

## How it fits together

&#91;embedded content: project pipeline · 3 sources, 1 player table, 2 methods, 1 value audit\]

Stats, play types and salaries merge into one player table. Only the role variables feed k-means and HDBSCAN; the value variables join afterward for the audit, which drives the charts and the GM strategies. Everything is free: R, the Kaggle data, NBA.com and the public salary sources.

## The question and the data

The question: how should an NBA general manager structure a roster that fits today's style of play while getting the most value out of a limited salary cap? You answer it by auditing 2025-26: which types of players did teams overpay, which did they underpay, and what should a GM do differently?

**Two kinds of variables, kept apart.** Players are clustered only on **how they are used** (role variables). **How good they are and what they cost** (value variables) stay out of the clustering and are used afterward. If quality went into the clustering, the clusters would become "good players" and "bad players", and any finding that a cluster is underpaid would be true by construction.

| Group | Role variables (clustering) | Source | Block weight |
| --- | --- | --- | --- |
| Creation | Usage rate, assist % | Kaggle Advanced | 1/√2 ≈ 0.71 |
| Play type | Frequency of pick-and-roll ball handler, isolation, spot-up, pick-and-roll roll man, cut | NBA.com | 1/√5 ≈ 0.45 |
| Shot profile | 3-point attempt rate; 3-10 ft share; 16 ft to 3-point line share | Kaggle Advanced, Shooting | 1/√3 ≈ 0.58 |
| Interior | Rim (0-3 ft) share, dunk share, free-throw rate, offensive rebound %, defensive rebound %, block % | Kaggle Shooting, Advanced | 1/√6 ≈ 0.41 |
| Perimeter defense | Steal % | Kaggle Advanced | 1.0, or 0.5 (decision for you) |

Value variables (profiling only): 2025-26 salary, VORP, Win Shares, BPM, true shooting %, regressed 3P %, age, years of experience, All-Star selection, and position % for describing clusters.

**Why the block weights.** Each group counts equally in the distances k-means and HDBSCAN use. A group of m standardized variables, each multiplied by w, contributes m · w² of the total variance. Setting that to 1 gives:

```latex
w = \frac{1}{\sqrt{m}}
```

Without this, the six interior variables would dominate, and the clustering would mostly split bigs from everyone else.

**How you measure value.** The price of a player type is what teams paid it per unit of production, compared with the league as a whole. A value of 1.0 means the league rate, above 1 means overpaid, and below 1 means underpaid:

```latex
\text{Price index}_c = \frac{\sum \text{salary}_c \,/\, \sum \text{production}_c}{\sum \text{salary}_{\text{all}} \,/\, \sum \text{production}_{\text{all}}}
```

Compute it twice, once with VORP and once with Win Shares. Win Shares favor efficiency and rebounding, and VORP favors high-usage box-score production. Call a cluster over- or underpaid only if both metrics agree. Judge veteran, non-max contracts only: rookie-scale and max salaries are set by CBA rules, not chosen freely by a GM.

**Regressed 3P%** (for judging shooters within a cluster) pulls each player's 3-point percentage toward the league average. It adds about 320 league-average attempts, the constant implied by 3P% reaching 0.7 reliability at about 750 attempts:

```latex
\text{Regressed 3P\%} = \frac{\text{3PM} + 320 \times \text{league 3P\%}}{\text{3PA} + 320}
```

**Sample.** 2025-26 regular season, players with 1,000+ minutes. Count the players after filtering and report that number. 2025-26 was played fully under the 2023 CBA aprons. The [2025-26 salary cap](https://www.nba.com/news/nba-salary-cap-set-2025-26-season) was $154.647 million, the first apron $195.945 million and the second apron $207.824 million.

**The data, all free:**

| Dataset | What you use | Where |
| --- | --- | --- |
| [NBA Stats (1947-present)](https://www.kaggle.com/datasets/sumitrodatta/nba-aba-baa-stats), Sumitro Datta (Basketball-Reference data) | Advanced, Player Shooting, Player Totals, Player Season Info, All-Star Selections, Player Play By Play; season 2026 (= 2025-26) | Kaggle download (free account), or the same CSVs in the [GitHub mirror](https://github.com/sumitrodatta/bball-reference-datasets) |
| NBA.com play types (Synergy) | Offensive play-type frequency for 5 play types, players, 2025-26 regular season | [hoopR](https://hoopr.sportsdataverse.org/) Synergy play-type function, or the pages under [nba.com/stats](https://www.nba.com/stats/players/isolation) |
| 2025-26 salaries | The "2025-26" column of `salary.csv` | [gabriel1200/site\_Data](https://github.com/gabriel1200/site_Data) on GitHub |
| Salary gap fill | 2025-26 salaries for players missing from the file above | [ESPN NBA salaries](https://www.espn.com/nba/salaries) or [HoopsHype](https://hoopshype.com/salaries/players/) |
| 2025-26 cap figures | Cap and apron levels; max-contract cutoffs | [NBA.com announcement](https://www.nba.com/news/nba-salary-cap-set-2025-26-season) |

## Phase 1: Setup

Goal: R and RStudio installed, every package installed, and an RStudio Project that Claude Code can work in.

- [x] Install a current version of R, then RStudio Desktop (free). RStudio has a plot viewer, autocomplete and Quarto built in, so there's nothing else to set up for the editor.
- [x] Create an RStudio Project (File → New Project → New Directory), for example `nba-roster-clustering`, and tick "Use renv with this project" so package versions are locked. Inside it, create these subfolders: `data/raw` (downloads, never edited), `data/interim`, `data/processed`, `R` (one numbered script per phase), `output/figures`, `output/tables`, `docs` and `report`. Always open the project through its `.Rproj` file, so file paths work.
- [x] Install the packages, grouped by job:
  - Data: `tidyverse` (reading, cleaning, joining, ggplot2), `janitor` (clean column names), `stringi` (strip accents for name matching), `hoopR` (NBA.com play types), `here` (file paths)
  - Clustering: built-in `stats` (k-means, PCA), `dbscan` (HDBSCAN and GLOSH outlier scores), `cluster` (silhouette), `factoextra` (elbow, silhouette and gap charts), `fpc` (bootstrap stability), `aricode` (ARI and NMI), `bestNormalize` (Yeo-Johnson transform), `rpart` and `rpart.plot` (decision tree)
  - Visuals: `ggrepel` (non-overlapping labels), `patchwork` (charts side by side), `scales`, `rgl` plus `magick` or `gifski` (rotating 3D GIF)
  - Report: Quarto (included with RStudio) or R Markdown, to render the report to Word, PDF or HTML
- [x] Set up Claude Code. Open RStudio's Terminal tab (next to the Console) and start Claude Code from the project folder, so it edits the same scripts you run in RStudio. If you'd rather keep VS Code open just for Claude Code, that works too, because both edit the same files.
- [x] Write a rules file for Claude Code (`CLAUDE.md` in the project folder). Suggested rules: you make every analytical decision; never edit files in `data/raw`; one script per phase, run in order; one fixed random seed used everywhere; every table and figure is saved to `output/`.
- [x] Start `docs/decisions.md`: a dated log of every choice (k, minPts, cutoffs, weights) and why. Your write-up draws on it, and it shows the professor your reasoning.
- [x] Put the project under Git and on GitHub, and commit at the end of every phase:
  - Turn on Git for the project: Tools → Project Options → Git/SVN, and set version control to Git. RStudio restarts and a Git tab appears. If you ticked "Create a git repository" when you made the project, this is already done.
  - On GitHub, create a new repository, for example `nba-roster-clustering`. Leave the README off, but under "Add .gitignore" choose the **R** template, which already ignores R's working files. GitHub then makes a first commit holding that file, so pull it into your project before your first push. If RStudio already made its own `.gitignore`, the two will clash on that first pull: keep the lines from both. Claude Code can do this merge if you ask. The `usethis` package or Claude Code can connect the project to the repository, and `usethis` walks you through making a GitHub access token.
  - Leave out of the repository: the `data/` folders (raw files can be re-downloaded, and `docs/data_sources.md` says from where), plus R's working files (`.Rhistory`, `.RData`, `.Rproj.user`). GitHub's R template and RStudio already list the working files in `.gitignore`, and `renv` keeps its package library out on its own. Add a `data/` line to `.gitignore` yourself, then check the Git tab: no data files should appear there.
  - Keep in the repository: the `R` scripts, `docs` (decisions, findings, data sources), `CLAUDE.md`, `renv.lock`, `report`, and the small files in `output/`, so a reader can see the figures without running anything.
  - Commit at the end of every phase, with a message naming it (for example "Phase 3: clean and merge"), then push. Add a rule to `CLAUDE.md`: Claude Code commits only when you say so.
  - Add a short `README.md`: the business question, how to rerun the project (open the `.Rproj`, restore packages with `renv`, run the scripts in order), and where the data comes from.

## Phase 2: Get the data

Goal: every raw file saved in `data/raw`, exactly as downloaded, with a note of where and when it came from.

- [ ] **Kaggle.** Download the NBA Stats (1947-present) dataset, or the same CSVs from the GitHub mirror. Keep these six files: `Advanced.csv`, `Player Shooting.csv`, `Player Totals.csv`, `Player Season Info.csv`, `All-Star Selections.csv` and `Player Play By Play.csv`.
- [ ] **Play types.** For each of the five play types (pick-and-roll ball handler, isolation, spot-up, pick-and-roll roll man, cut), pull the 2025-26 regular season, player level, offensive side. Use hoopR's Synergy play-type function, or the play-type pages on nba.com/stats. Keep player ID, name, team, games, possessions, frequency and points per possession. Save one CSV per play type.
  - You need internet only for this pull. NBA.com sometimes blocks or times out automated requests, so if hoopR hangs, try a home connection or export the tables from the website.
  - NBA.com only lists a player for a play type if he meets its minimum (10 minutes a game and 10 possessions of that play type). Players who don't qualify are missing, not zero. You'll fill those in during Phase 3.
  - Check whether traded players appear once per team. If they do, you'll combine their rows in Phase 3.
- [ ] **Salaries.** Download `salary.csv` from the gabriel1200/site\_Data repository and keep its "2025-26" column. Don't fill gaps yet: you'll know which players are missing after the Phase 3 merge.
- [ ] **Cap figures.** Record the 2025-26 cap ($154.647M), first apron ($195.945M) and second apron ($207.824M) in a small reference file. Also record the max-contract tiers: 25%, 30% or 35% of the cap, depending on years of service. Phase 3 uses them to flag max contracts.
- [ ] Write `docs/data_sources.md`: each file, its link, the date you downloaded it, and anything you noticed.

## Phase 3: Clean and merge

Goal: one table with one row per player for 2025-26, holding every role and value variable, with each join checked.

- [ ] Filter every Kaggle file to season 2026 (Basketball-Reference labels a season by the year it ends, so 2026 = 2025-26) and to the NBA.
- [ ] Traded players: Basketball-Reference gives one row per team plus a combined row labeled "2TM", "3TM" and so on. Keep only the combined row.
- [ ] Join the Kaggle files on the Basketball-Reference player ID.
- [ ] Build a name key for joining NBA.com and salary data: lowercase, accents removed, punctuation removed, suffixes removed (Jr., Sr., II, III, IV). Join on it, then list everyone who didn't match. Fix the leftovers with a small hand-made lookup table, such as nicknames or different spellings.
- [ ] Play types:
  - If a traded player has one row per team, combine them into one, weighting each team's frequency by its possessions.
  - Set a missing play type to 0% frequency (the player didn't qualify), and record how many zeros each play type has.
- [ ] Salaries: count the players without a 2025-26 salary, fill them from ESPN or HoopsHype, and record the source of every filled value.
- [ ] Contract flags (decisions for you; write each rule in the decision log):
  - Rookie scale: in the first four seasons, from a first-round pick. If draft round isn't available, use "4 or fewer seasons of experience" and say it's an approximation.
  - Max contract: salary at or near the max for the player's years of service.
  - Veteran non-max: everyone else. Only these contracts count as GM decisions in the value audit.
- [ ] Apply the 1,000-minute filter *after* merging. First save a side table of players below the cutoff with a high salary ("paid but barely played"), sorted by salary.
- [ ] Checks: no duplicate players, no missing clustering variables, percentages in sensible ranges, and player counts by team that look plausible.
- [ ] Save the final table to `data/processed`, along with the unmatched-name list and the side table.

## Phase 4: Prepare the clustering variables

Goal: a weighted, standardized matrix of the 17 role variables, ready for both algorithms, plus PCA coordinates for the charts.

- [ ] Plot a histogram of each role variable and note how skewed it is.
- [ ] Apply a Yeo-Johnson transform to the clearly skewed variables. Likely candidates are dunk share, free-throw rate, offensive rebound %, block %, and play types with many zeros (isolation, roll man). Decision for you: set one rule, such as "transform if skewness is above 1", and apply it the same way to every variable.
- [ ] Standardize every variable (z-scores: mean 0, standard deviation 1).
- [ ] Multiply each variable by its block weight (1/√m, from the variables table). Decide whether steal % gets 1.0 or 0.5, and log why.
- [ ] Make a correlation heatmap of the role variables, and note any pair above 0.8: those two are nearly measuring the same thing.
- [ ] Run PCA on the weighted matrix:
  - Record the variance explained by PC1, PC2 and PC3, and how much the first two and first three explain together.
  - Read the loadings and give PC1 and PC2 plain names for chart axes, such as "perimeter to interior".
- [ ] Compute league 3P% from all players' totals (not just the 1,000-minute sample), then regressed 3P% for every player using the formula above.
- [ ] Save the weighted matrix, the PCA coordinates and the scaling settings, so every later phase uses the same inputs.

## Phase 5: K-means

Goal: a chosen number of clusters, backed by diagnostics, with each cluster profiled and named.

- [ ] Run k-means for k = 2 to 10 on the weighted matrix, with many random starts per k (at least 50) and the fixed seed.
- [ ] For each k, record:
  - Within-cluster sum of squares (the elbow)
  - Average silhouette
  - Gap statistic (optional)
  - Smallest cluster size
  - Bootstrap stability: each cluster's average Jaccard from the `fpc` bootstrap. At least 0.75 is stable; below 0.6 is not trustworthy.
- [ ] Choose k (decision for you). Use the diagnostics *and* business usefulness: each cluster should be a type of player a GM actually shops for, and big enough (for example 15+ players) that salary comparisons mean something. NBA data is a continuum, so silhouette values will be low at every k. Log the reasoning.
- [ ] Profile each cluster:
  - A table of average role variables, in z-scores and in natural units
  - The highest-minute players in it
  - Its position mix from the play-by-play position %
- [ ] Name each cluster from its profile, and check that the named examples make basketball sense.
- [ ] Fit a shallow decision tree that predicts cluster from the role variables. Present it as "how to read the clusters" (the splits that define each type), not as a prediction model.
- [ ] Save each player's cluster label and the distance to every cluster center. Phase 8 needs the distances.

## Phase 6: HDBSCAN

Goal: a density-based clustering with documented settings, whose noise points are listed and explained.

R's `dbscan` package has one main setting, **minPts**, which acts as both the smallest cluster size and the density cutoff. (Python's version splits these into two settings.) It returns three useful things: a cluster label for each player (0 = noise), a membership probability (how firmly a player sits in his cluster), and a GLOSH outlier score (how unusual he is).

- [ ] Run a grid of minPts values (for example 3 to 20). For each, record the number of clusters, the share of players labeled noise, and the cluster sizes. Save this as a sensitivity table.
- [ ] Decide the input (decision for you). Run the grid twice: on the full weighted matrix, and on the first few principal components (enough to cover roughly 70-80% of the variance). Density-based methods struggle when there are many variables and few points, so the PCA version often finds clearer structure. Log which one you use and why.
- [ ] Choose the final minPts from a range where the results barely change, not from one lucky value.
- [ ] Profile and name the clusters the same way as in Phase 5.
- [ ] List the noise players with their outlier scores, and mark which are stars (All-Stars, top VORP) and which are unusual role players.
- [ ] If HDBSCAN finds only one or two big clusters plus a lot of noise, don't treat it as a failure. Present it as a finding: the league is a continuum of hybrid players, not a set of fixed positions.

## Phase 7: Compare the two methods

Goal: a clear, evidence-backed account of how k-means and HDBSCAN group the same players differently, and what each one is good for.

- [ ] Cross-tabulate the k-means clusters against the HDBSCAN groups (player counts), and show it as a heatmap.
- [ ] Compute agreement between the two methods: Adjusted Rand Index (ARI) and Normalized Mutual Information (NMI), once for all players and once leaving out HDBSCAN's noise.
- [ ] Compare the silhouettes: k-means across all players, HDBSCAN on its assigned players only. Note that silhouette is built for round, k-means-style clusters, so it tends to understate density-based ones.
- [ ] Check where the stars land: the share of All-Stars and top-VORP players in each k-means cluster and in HDBSCAN's noise.
- [ ] Write a comparison table with one row per point:
  - Number of groups: chosen by you vs. found by the algorithm
  - Coverage: every player vs. some left as noise
  - Cluster shapes and sizes
  - Which segments both methods agree on
  - What each tells a GM
- [ ] Finish with one paragraph on which method to use for which decision. For example: k-means for building a roster by role, and HDBSCAN for spotting which segments are real and which players have no close comparables.

## Phase 8: Hybrid players

Goal: separate hybrids (players between two types) from extremes (players far from every type), so Phase 9 can test whether hybrids are undervalued.

For each player, d₁ is the distance to the nearest k-means center and d₂ the distance to the second-nearest. Their ratio links to the silhouette: a player's simplified silhouette is 1 minus the ratio, and below 0.25 is the usual reading for "no real structure".

```latex
\text{hybrid if } \frac{d_1}{d_2} > 0.75 \quad (\text{simplified silhouette} = 1 - \tfrac{d_1}{d_2} < 0.25)
```

- [ ] Compute d₁, d₂ and their ratio for every player from the saved k-means distances.
- [ ] Flag hybrids at a ratio above 0.75 and label each one with his two nearest types, such as "Creator / Big". Rerun at 0.70 and 0.80 as a sensitivity check, and report whether the conclusions change.
- [ ] Flag extremes with the boxplot rule: d₁ above the 75th percentile plus 1.5 times the interquartile range.
- [ ] Cross-check with HDBSCAN: of the noise players, how many are hybrids, how many are extremes, and how many are neither?
- [ ] HDBSCAN's view of the noise players. R's `dbscan` doesn't give every player a membership score for every cluster, so approximate it: for each noise player, find his average distance to the five nearest members of each HDBSCAN cluster, and see which clusters he sits between. Use membership probability for assigned players and GLOSH scores for how unusual each one is. State in the write-up that this is an approximation.
- [ ] Hybrid types (exploratory): run k-means with a small k (2 or 3) on the hybrids only, to check for recurring hybrid types such as playmaking bigs or point forwards. Report how many hybrids there are, and treat the result as tentative if the group is small.

## Phase 9: Value audit

Goal: where teams overpaid and underpaid in 2025-26, by player type, with each finding checked on two metrics.

- [ ] Restrict the price analysis to veteran non-max contracts. Show rookie-scale and max contracts separately as context: max salaries are capped by the CBA, so stars will look cheap, and that's a rule, not a GM's skill.
- [ ] Compute each cluster's price index twice, once with VORP and once with Win Shares (formula above). Call a cluster over- or underpaid only if both indexes agree. If they disagree, report it as metric-dependent.
- [ ] Within each cluster, plot salary against production (VORP or Win Shares) with a simple trend line. Players well above the line produced more than their pay suggests (underpaid). Players well below it are overpaid. List the clearest few of each per cluster.
- [ ] For clusters built on shooting, judge quality with regressed 3P% rather than raw 3P%.
- [ ] Test the hybrid hypothesis:
  - Compare the price index and the typical distance from the trend line for hybrids vs. single-type players.
  - Make the same comparison for HDBSCAN noise vs. assigned players.
  - Report the result either way. "Hybrids are not undervalued" is also a finding.
- [ ] Add the side table of high-salary players under 1,000 minutes ("paid but barely played"), with salary, minutes and games. This covers the overpaying that the main analysis can't see.
- [ ] Write each finding into `docs/findings.md` with its numbers. Write it as a market pattern ("teams paid this type more than its production"), not as a judgment of one GM: many contracts were signed years earlier.

## Phase 10: Visuals

Goal: a small set of figures that carry the argument, styled consistently across the report and slides.

- [ ] Pick one color per k-means cluster (a colorblind-safe palette) and use it in every chart. Gray is for HDBSCAN noise only.
- [ ] **Choosing k:** three small panels side by side for the elbow, silhouette and bootstrap stability, with the chosen k marked.
- [ ] **Cluster profiles:** a heatmap of each cluster's average z-scores, with blue below average, red above and gray at zero.
- [ ] **2D cluster maps**, in the style of the example you shared:
  - PC1 vs. PC2, one dot per player, colored by cluster
  - A shaded convex hull around each cluster, trimmed to its core (for example the 90% of players closest to the center) so one far-out player doesn't stretch it
  - Non-overlapping labels for a few players per cluster (stars, hybrids you discuss)
  - Axis titles with the plain PC names
  - Hybrids as hollow circles
  - Two versions side by side, one colored by k-means and one by HDBSCAN. This single figure shows how the methods differ.
  - Light background for the report version.
- [ ] **Rotating 3D GIF** for slides:
  - PC1-PC3 in `rgl`, one full 360° turn over about 8-12 seconds, seamless loop, only a handful of labels
  - Caption stating how much variance the three axes explain
  - In a PDF or printed report it freezes on the first frame, so the 2D map is the main figure there.
- [ ] **Method comparison:** the cross-tab heatmap from Phase 7.
- [ ] **Value:** the price index by cluster as paired bars (VORP and Win Shares) against a 1.0 reference line, plus small-multiple scatters of salary vs. production for each cluster.
- [ ] **Decision tree** plot from Phase 5.
- [ ] Give every chart a title that states its takeaway, not just what it shows. Check each one printed in black and white.

## Phase 11: Strategy, write-up and final checks

Goal: a report whose recommendations follow directly from the evidence, and every number in it matches an output file.

- [ ] Write the strategies. Cover at least two clusters (aim for three) plus hybrids. For each:
  - **Pricing:** what to pay this type, and when to walk away from a contract
  - **Roster building:** which types to build around, which slots to fill cheaply, and which types pair well
  - **Marketing** (optional): which types drive fan attention, in one short paragraph at most
- [ ] Tie each strategy to the apron rules: under the first and second aprons, cheap productive role players matter more. Turn each audit finding into a forward rule for a GM, such as "don't give long deals to type X".
- [ ] Write the report in this order:
  1. Business question and why the apron-era cap matters
  2. Data and the role variables (value variables held out on purpose)
  3. K-means results: the player types
  4. HDBSCAN results: clusters, noise, and what the structure says about a positionless league
  5. Comparison of the two methods
  6. Hybrids
  7. Value audit: who was overpaid and underpaid, by type
  8. GM strategies
  9. Limitations: defense only partly measured; one season; one salary year is only part of a multi-year deal; CBA-set contracts; the 1,000-minute filter; name-based merging
- [ ] Don't label any cluster "3-and-D": the box score can't tell strong defenders from weak ones. Name it by what the data does show, such as "spot-up wings".
- [ ] Final checks:
  - Rerun every script from a clean start, in order
  - Check every number in the text against its output table
  - Confirm the decision log covers every choice
  - Look at every figure printed
  - Read the report once as the professor would, against the assignment requirements

## Data dictionary

The fields in the final player table. Kaggle column names are as they appear in the CSVs. Names for play types and computed fields are suggestions: pick your own and keep them consistent.

| Field | Source | Units or allowed values |
| --- | --- | --- |
| `player_id`, `player`, `team` | Kaggle (all files) | Basketball-Reference ID, name, 2025-26 team ("2TM" etc. for traded players) |
| `age`, `experience` | Kaggle Advanced, Season Info | Years; seasons in the league including 2025-26 |
| `mp` | Kaggle Advanced | Minutes played; 1,000 or more to be in the sample |
| `usg_percent`, `ast_percent` | Kaggle Advanced | Percent |
| `x3p_ar`, `f_tr` | Kaggle Advanced | 3PA per FGA; FTA per FGA |
| `orb_percent`, `drb_percent`, `blk_percent`, `stl_percent` | Kaggle Advanced | Percent |
| `percent_fga_from_x0_3_range`, `percent_fga_from_x3_10_range`, `percent_fga_from_x16_3p_range` | Kaggle Player Shooting | Share of FGA, 0 to 1 |
| `percent_dunks_of_fga` | Kaggle Player Shooting | Share of FGA, 0 to 1 |
| `freq_pnr_handler`, `freq_iso`, `freq_spot_up`, `freq_roll_man`, `freq_cut` | NBA.com play types | Share of the player's possessions; 0 if he didn't qualify |
| 3-point makes and attempts | Kaggle Player Totals | Season totals |
| `regressed_3p` | Computed | Percent, pulled toward the league average |
| `vorp`, `ws`, `bpm`, `ts_percent` | Kaggle Advanced | Value metrics, profiling only |
| `all_star` | Kaggle All-Star Selections | True or false |
| `salary_2025_26`, `salary_source` | GitHub file, ESPN or HoopsHype | Dollars; where each value came from |
| `contract_group` | Computed | rookie scale, max, or veteran non-max |
| `km_cluster`, `km_name` | Phase 5 | K-means cluster number and name |
| `hdb_cluster`, `hdb_prob`, `glosh` | Phase 6 | HDBSCAN label (0 = noise), membership probability, outlier score |
| `d1`, `d2`, `hybrid_ratio`, `is_hybrid`, `is_extreme` | Phase 8 | Distances to the nearest two k-means centers, their ratio, and flags |
| `pc1`, `pc2`, `pc3` | Phase 4 | PCA coordinates for charts |

## Risks and fallbacks

The riskiest part is getting and merging the NBA.com play-type data. Everything after Phase 3 runs offline on your laptop.

| Risk | Fallback |
| --- | --- |
| NBA.com blocks or times out the hoopR request | Try a home connection, or export the five tables from the nba.com/stats play-type pages by hand. If neither works, drop play types and use Basketball-Reference's % of 3-pointers assisted and corner-3 share instead. |
| Many names don't match across sources | Fix them with the hand-made lookup table. If a few players still can't be matched, drop them and report how many. |
| Salary gaps can't all be filled | Use the players you have, report coverage, and note whether the missing players lean toward one type (for example rookies). |
| HDBSCAN calls almost everyone noise | Run it on the first few principal components and use a smaller minPts. If the structure is still weak, report it as a finding about a positionless league. |
| K-means clusters are unstable | Report the bootstrap stability, choose a smaller k, and treat boundary players as hybrids. |
| VORP and Win Shares disagree on a cluster's price | Report the cluster as metric-dependent. Don't call it over- or underpaid. |
| The rotating GIF takes too long | Use two static 2D maps (PC1 vs. PC2 and PC1 vs. PC3) instead. |

If you fall behind, cut in this order:

1. The rotating 3D GIF
2. Clustering the hybrids themselves (Phase 8, last step)
3. The decision tree
4. The HDBSCAN-on-PCA comparison (keep one input)

Never cut the separation of role and value variables, the k-means vs. HDBSCAN comparison, strategies for at least two clusters, or the limitations section. Those are the assignment's requirements and the project's core argument.

## Sources

**Data**

- [NBA Stats (1947-present), Kaggle](https://www.kaggle.com/datasets/sumitrodatta/nba-aba-baa-stats) and its [GitHub mirror](https://github.com/sumitrodatta/bball-reference-datasets) (Basketball-Reference player tables)
- [NBA.com play-type pages](https://www.nba.com/stats/players/isolation) (Synergy play types; 10 minutes a game and 10 possessions per play type to qualify)
- [gabriel1200/site\_Data](https://github.com/gabriel1200/site_Data) (salary files scraped from Spotrac)
- [ESPN NBA salaries](https://www.espn.com/nba/salaries) and [HoopsHype player salaries](https://hoopshype.com/salaries/players/) (filling salary gaps)
- [NBA.com: 2025-26 salary cap announcement](https://www.nba.com/news/nba-salary-cap-set-2025-26-season) (cap, tax and apron levels)

**R packages**

- [hoopR: Synergy play types function](https://search.r-project.org/CRAN/refmans/hoopR/html/nba_synergyplaytypes.html) (offensive or defensive play types from the NBA Stats API)
- [dbscan: HDBSCAN reference](https://search.r-project.org/CRAN/refmans/dbscan/html/hdbscan.html) and [HDBSCAN vignette](https://cran.r-project.org/web/packages/dbscan/vignettes/hdbscan.html) (minPts, membership probabilities, GLOSH outlier scores)
- [fpc: clusterboot](https://search.r-project.org/CRAN/refmans/fpc/html/clusterboot.html) (bootstrap Jaccard stability; 0.75 stable, below 0.6 not trustworthy)

**Methods**

- [Hennig, on choosing and weighting clustering variables](https://ar5iv.arxiv.org/html/1503.02059) (why to weight by meaning rather than drop correlated variables)
- [Blackport, Nylon Calculus: when 3-point shooting stabilizes](https://fansided.com/2014/08/29/long-take-three-point-shooting-stabilize) (about 750 attempts for 0.7 reliability)
- [BBall Index: offensive archetypes](https://www.bball-index.com/offensive-archetypes/) and [defensive roles](https://www.bball-index.com/defensive-roles/) (how practitioners define roles)
- [Yamada & Fujii (arXiv)](https://arxiv.org/html/2403.13821v1) and [Hua & Gong (Journal of Quantitative Analysis in Sports)](https://www.degruyterbrill.com/document/doi/10.1515/jqas-2022-0120/html) (recent NBA player clustering studies)
