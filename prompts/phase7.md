Context
Phases 1 to 6 are committed. Phase 7 compares the final k-means roles (k = 6) with the final HDBSCAN groups (Pure rim bigs, Main pool, Outliers) for the same 279 players.

Ask
Write and run r/06_compare.R:
1. Cross-table of the six k-means roles against the three HDBSCAN groups, with counts and row percentages.
2. Agreement between the two methods, using the adjusted Rand index and normalized mutual information: once for all 279 players with Outliers as their own group, and once without the Outliers.
3. For each k-means role: the share of its players who are Outliers, and their average outlier score. Repeat the share using only the players who are noise in both HDBSCAN runs (PCA and weighted, minPts = 5).
4. List the k-means Rim bigs who are not Pure rim bigs, with their HDBSCAN group.
5. Check whether the two methods agree on who is unusual: the Spearman correlation between each player's outlier score and his distance to his own k-means center.
6. Save one figure: a stacked bar for each k-means role showing its split across the three HDBSCAN groups.
7. Save all tables to output/tables, then commit as "Phase 7: compare k-means and HDBSCAN" and push.

Constraints
- Describe the results only. I write the interpretation.
- Don't use salary, VORP, Win Shares or BPM.
- Don't change earlier scripts, labels or tables.

Verify
- The cross-table with counts and row percentages
- Both agreement measures, with and without Outliers
- Outlier share and average outlier score by role, both ways
- The Rim bigs who are not Pure rim bigs
- The correlation from step 5
- git log --oneline -3, and a clean git status