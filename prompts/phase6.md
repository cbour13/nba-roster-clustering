Context
Phases 1 to 5 are committed. Phase 6 is HDBSCAN on the same 279 players. This prompt covers diagnostics only, because I choose the settings.

Ask
Write and run r/05_hdbscan.R:
1. Before running anything, log my rule for choosing the settings in docs/decisions.md: at least two clusters, fewer than half the players as noise, and no cluster with a resampling Jaccard below 0.6. If several settings pass, I choose the one with the most useful groups for a GM, as I did for k. If none pass, I report that as a finding.
2. Run dbscan::hdbscan for minPts = 5, 8, 10, 12, 15, 20, 25 and 30, on two inputs: (a) the 17-variable weighted matrix, and (b) the first three principal component scores from Phase 4. That is 16 runs.
3. For each run, record the number of clusters, each cluster's size, the number and share of noise players, each cluster's stability score, and the average membership probability.
4. For each run with at least two clusters, measure stability with fpc::clusterboot: 100 resamples, each an 80% subsample without replacement, with noise treated as noise. Record each cluster's mean Jaccard.
5. Save one figure with two panels against minPts, one line per input: number of clusters, and noise share.
6. For each run with at least two clusters, save a profile to output/tables: each cluster's average on the 17 role variables as z-scores before the block weights, its eight highest-minute players, its average position percentages, and the fifteen highest-minute noise players.
7. Stop there.

Constraints
- Don't choose the settings and don't name the clusters.
- Don't compare with the k-means clusters in this step.
- Don't use salary, VORP, Win Shares or BPM.
- Don't change earlier scripts or tables. Don't commit.

Verify
- The diagnostics table for all 16 runs
- For each run with at least two clusters: each cluster's size, Jaccard, three highest and three lowest z-score variables, and five highest-minute players, plus the five highest-minute noise players. If two runs give the same clusters, say so instead of repeating them.
- Which runs pass my rule
- Confirmation that rerunning the script gives identical labels





Context
Phase 6 diagnostics are done in r/05_hdbscan.R and not committed. I chose the PCA input with minPts = 5.

Ask
Extend r/05_hdbscan.R:
1. Log my decision in docs/decisions.md: PCA input (first three components), minPts = 5. Reasons: it passes my rule, it is the most stable of the three passing runs (Jaccards 0.85 and 0.86), and the PCA input passes at two settings while the weighted input passes at one. Caveats: the clusters only appear at small minPts, membership probabilities are low (0.30 on average for clustered players), and three components hold 72% of the variation.
2. Fit the final run with the same settings as the diagnostics, so the labels match hdbscan_labels.csv.
3. Name the groups: small cluster = Pure rim bigs, large cluster = Main pool, noise = Outliers. Save a lookup table and use the names in the Phase 6 outputs.
4. Save to data/processed, for every player: group, membership probability and outlier score (GLOSH).
5. Save to output/tables: the full list of Pure rim bigs, and the full list of Outliers sorted by outlier score, each with minutes and position.
6. Profile the three groups: size, average z-scores on the 17 role variables before the block weights, and average position percentages.
7. Robustness check: compare the final labels with the weighted-matrix run at minPts = 5, using the adjusted Rand index and a cross-table.
8. Save a figure of the condensed cluster tree.
9. Commit everything as "Phase 6: HDBSCAN" and push.

Constraints
- Don't compare with the k-means clusters. That is Phase 7.
- Don't use salary, VORP, Win Shares or BPM.
- Don't change the diagnostics or earlier scripts.

Verify
- Confirmation that the final labels match the diagnostics run
- The three group sizes, and each group's three highest and three lowest z-score variables
- The 14 Pure rim bigs, and the 20 Outliers with the highest outlier scores
- The adjusted Rand index and cross-table for the robustness check
- git log --oneline -3, and a clean git status