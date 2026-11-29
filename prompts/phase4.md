Context
Phase 3 is committed. data/processed/players_2025_26.csv has the 279 players with 1,000+ minutes, and data/interim/players_all_2025_26.csv has all 582. Phase 4 turns the 17 role variables into the weighted matrix that both clustering methods will use.

Ask
Write and run r/03_prepare_variables.R:
1. Compute skewness for each of the 17 role variables in the 279-player table, and save one figure with a histogram of each.
2. Apply a Yeo-Johnson transform to every variable whose absolute skewness is above 1. Then turn all 17 into z-scores.
3. Multiply each z-score by its block weight:
   - Creation (usg_percent, ast_percent): 1/sqrt(2)
   - Play type (the five frequencies): 1/sqrt(5)
   - Shot profile (x3p_ar, 3-10 ft share, 16 ft-3P share): 1/sqrt(3)
   - Interior (0-3 ft share, dunk share, f_tr, orb_percent, drb_percent, blk_percent): 1/sqrt(6)
   - Steal %: 0.5
4. Save a correlation heatmap of the 17 variables and list every pair above 0.8.
5. Run PCA on the weighted matrix without rescaling it. Save the scores for PC1 to PC3, the variance each explains, and the loadings.
6. Apply the same fitted transforms, z-score settings and PCA to players with 500 to 999 minutes, and save them as a separate matrix. Don't refit anything on them.
7. Regressed 3P%: compute league 3P% from all 582 players' makes and attempts, then (x3p + 242 × league 3P%) / (x3pa + 242) for every player. Save it to data/processed/regressed_3p.csv.
8. Save the transform, scaling and weight settings for each variable to output/tables, and log each rule in docs/decisions.md with these reasons:
   - Steal % at 0.5: it then carries 1/17 of the total variance, the same share it would have if all 17 variables were weighted equally. I'll test 1.0 in Phase 5.
   - 500-minute floor: the cutoff ESPN's Hollinger statistics use.
   - 242 padded attempts: Kostya Medvedovsky's padding constant for 3P%.

Constraints
- No clustering. That's Phase 5.
- Fit everything on the 279 players only.
- Don't name the principal components. Show me the loadings and I'll name them.
- Don't change r/02_clean_merge.R or the Phase 3 tables. Don't commit.

Verify
- Skewness before and after for each variable, and which ones were transformed
- In the weighted matrix: 279 rows, no missing values, every column's mean is 0, and each block's variances add to 1 (0.25 for steal %)
- Correlation pairs above 0.8
- Variance explained by PC1, PC2 and PC3, alone and together, plus the five largest loadings on each
- League 3P%, and regressed 3P% next to raw 3P% for three players with very different attempt counts
- Row count and any missing values in the 500-to-999-minute matrix




Context
Phase 4 is reviewed, and I've named the components.

Ask
1. Log these names in docs/decisions.md and use them as chart axis titles from now on:
   - PC1: on-ball creation (low = off-ball finisher, high = on-ball creator)
   - PC2: perimeter spacing (low = inside-the-arc scorer, high = spot-up shooter)
   - PC3: steal activity (lower = more steals; flip the sign in charts)
2. Commit everything as "Phase 4: prepare clustering variables" and push.

Constraints
No changes to scripts or data.

Verify
- All 17 loadings on PC1 and PC2, sorted from lowest to highest
- git log and git status after the push