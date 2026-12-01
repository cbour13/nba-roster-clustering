Context
Phases 1 to 9 are committed. Phase 10 makes the final charts for the report and slides from saved outputs. No analysis changes.

Ask
Write and run r/09_visuals.R. Save everything to output/figures/final as PNG at 300 dpi, on a light background.
1. Colors: one color per k-means role from the Okabe-Ito colorblind-safe palette, the same in every chart. Gray is for HDBSCAN Outliers only. Pick one extra color for the HDBSCAN Main pool. Log the role-to-color table in docs/decisions.md.
2. Choosing k: three panels side by side (within-cluster sum of squares, average silhouette, lowest cluster Jaccard) for k = 2 to 10, with k = 6 marked. Title: "Six is the largest k with no unstable cluster".
3. Role profiles: a heatmap of each role's average z-scores on the 17 variables, blue below average, red above, gray at zero. Title: "Each role is defined by how its players create, shoot and finish".
4. 2D cluster maps, two panels side by side, PC1 against PC2, one dot per player:
   - left colored by k-means role, right by HDBSCAN group
   - a shaded convex hull around each group, trimmed to the 90% of its players closest to its center
   - hybrids (ratio above 0.75) as hollow circles, and the 13 unique players as triangles
   - axis titles "On-ball creation (PC1)" and "Perimeter spacing (PC2)"
   - non-overlapping labels for: Jokić, Giannis, Wembanyama, Durant, Maxey, Brunson, Derrick White, Bane, LaMelo Ball, Gobert, Queta, Clingan, Mikal Bridges, Camara, Anunoby, DiVincenzo, Knueppel, Isaiah Joe, Amen Thompson, Adebayo, Şengün
   - Title: "K-means draws six roles; HDBSCAN finds one mass, a rim-big core and outliers"
5. Rotating 3D GIF for slides: PC1 to PC3 with rgl, colored by k-means role, PC3 flipped and titled "Steal activity (PC3)" so higher means more steals. One full 360-degree turn in about 10 seconds, a seamless loop, labels for five or six players only. Caption: the three axes explain 72.1% of the variance. If rgl can't render on this machine, build the frames another way and tell me how.
6. Method comparison: a heatmap of the six roles against the three HDBSCAN groups, with counts and row percentages in the cells. Title: "Five of six roles sit inside HDBSCAN's Main pool".
7. Value:
   - role price indexes as paired bars (VORP and Win Shares) with 95% intervals and a line at 1. Title: "No role was clearly over- or underpaid in 2025-26"
   - the same chart for the three salary tiers. Title: "Production was cheapest on small veteran contracts", subtitle marking it exploratory
   - small-multiple scatters of salary against production for each role, with the trend line
8. Decision tree: the depth-4 tree in the final role colors. Title: "Four questions sort most players into a role".
9. Check every chart in grayscale. Where groups can't be told apart without color, add shapes or direct labels.

Constraints
- One y-axis per chart. Label groups directly where there is room, and keep a legend otherwise.
- Don't change earlier scripts, tables or their figures.
- You may install packages into renv and snapshot. Don't commit.

Verify
- The list of files made, with pixel sizes
- The role-to-color table
- Which players are labeled on each map
- The grayscale check: which charts needed shapes or labels
- The GIF's duration, frame count and file size
- Anything from this list you couldn't make, and why