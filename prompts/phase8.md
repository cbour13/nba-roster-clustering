Context
Phases 1 to 7 are committed. Phase 8 flags hybrid players and extremes among the 279 players, using the saved k-means distances to all six centers, then cross-checks them against the HDBSCAN groups.

Ask
Write and run r/07_hybrids.R:
1. Before running anything, log my method in docs/decisions.md:
   - d1 = distance to a player's own center, d2 = distance to the next-closest center, ratio = d1 / d2.
   - Hybrid if the ratio is above 0.75, which equals a simplified silhouette below 0.25. Sensitivity checks at 0.70 and 0.80.
   - Extreme if d1 is above the third quartile plus 1.5 times the interquartile range, measured across all 279 players.
   - HDBSCAN found only two clusters, so I use its outlier score to measure how unusual a player is, not to say which clusters he sits between.
2. For every player, save to data/processed: d1, d2, hybrid_ratio, own role, second role, is_hybrid (at 0.75), is_extreme, and a hybrid label such as "Lead creators / Secondary guards".
3. Summarize: the share of hybrids at 0.70, 0.75 and 0.80, overall and by role; the count of each role pair among hybrids at 0.75; extremes by role; and a 2 x 2 table of hybrid against extreme.
4. Cross-check with HDBSCAN: a cross-table of hybrid / extreme / both / neither against the three HDBSCAN groups, the same using only players who are noise in both HDBSCAN runs, the average outlier score for each category, and the Spearman correlation between hybrid_ratio and outlier score.
5. Exploratory, only if there are at least 30 hybrids: run k-means with k = 2 and k = 3 on the hybrids alone and describe each group. Mark it as tentative.
6. Save one figure: a histogram of hybrid_ratio with the three cutoffs marked.
7. Commit as "Phase 8: hybrid players" and push.

Constraints
- Describe the results only. I write the interpretation.
- Don't use salary, VORP, Win Shares or BPM.
- Don't change earlier scripts, labels or tables.

Verify
- The extreme cutoff value and how many players pass it
- Hybrid share at the three cutoffs, overall and by role
- The five most common role pairs among hybrids
- The 2 x 2 table, and the HDBSCAN cross-tables with average outlier scores
- The correlation from step 4
- The ten players with the highest ratios and the ten with the largest d1
- For step 5: each group's size, three highest and lowest z-score variables, and five highest-minute players
- git log --oneline -3, and a clean git status