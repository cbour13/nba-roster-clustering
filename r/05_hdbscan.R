# 05_hdbscan.R
# Phase 6: HDBSCAN
#
# Part 1 (diagnostics): runs dbscan::hdbscan on the same 279 players for
# minPts = 5, 8, 10, 12, 15, 20, 25 and 30, on two inputs: (a) the
# 17-variable weighted matrix and (b) the first three principal component
# scores from Phase 4 (16 runs). For each run it records the clusters, noise,
# HDBSCAN stability scores and membership probabilities; for each run with at
# least two clusters it measures resampling stability with fpc::clusterboot
# and saves a profile. Settings are chosen by the user, with the rule logged
# in docs/decisions.md before any run.
#
# Part 2 (final run): the user's choice, PCA input with minPts = 5. Saves each
# player's group, membership probability and outlier score (GLOSH), the
# named groups (Pure rim bigs, Main pool, Outliers), a profile of the groups,
# a robustness check against the weighted input at minPts = 5, and the
# condensed cluster tree.
#
# It doesn't compare with the k-means clusters (Phase 7). Value variables
# (salary, VORP, Win Shares, BPM) are not used anywhere here.
#
# Inputs
#   data/processed/weighted_matrix_2025_26.csv   279 x 17 weighted matrix
#   data/processed/pca_scores_2025_26.csv        PC1-PC3 scores (Phase 4)
#   data/processed/players_2025_26.csv           minutes and positions
#   output/tables/variable_settings_phase4.csv   block weights (to undo them for profiles)
# Outputs
#   data/processed/hdbscan_labels.csv            each player's label in all 16 runs (0 = noise)
#   output/tables/hdbscan_diagnostics.csv        one row per run
#   output/tables/hdbscan_profile_<input>_minpts<m>.csv   runs with 2+ clusters
#   output/figures/hdbscan_diagnostics.png       clusters and noise share against minPts
#   data/processed/hdbscan_group_names.csv       lookup: cluster number -> group name
#   data/processed/hdbscan_final_players.csv     group, membership probability, GLOSH
#   output/tables/hdbscan_final_*.csv            group lists, profile, robustness check
#   output/figures/hdbscan_condensed_tree.png    the condensed cluster tree

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

seed        <- 2026                       # the project seed (docs/decisions.md)
min_pts_set <- c(5, 8, 10, 12, 15, 20, 25, 30)
n_boot      <- 100                        # resamples per run
subsample   <- 0.8                        # each resample: 80% of players, without replacement

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

weighted <- read_csv("data/processed/weighted_matrix_2025_26.csv")
pcs      <- read_csv("data/processed/pca_scores_2025_26.csv")
players  <- read_csv("data/processed/players_2025_26.csv")
settings <- read_csv("output/tables/variable_settings_phase4.csv")
vars <- settings$variable

players <- players[match(weighted$player_id, players$player_id), ]
pcs     <- pcs[match(weighted$player_id, pcs$player_id), ]
stopifnot(identical(weighted$player_id, players$player_id), identical(weighted$player_id, pcs$player_id),
          nrow(weighted) == 279)

inputs <- list(
  weighted = as.matrix(weighted[, vars]),            # (a) 17-variable weighted matrix
  pca3     = as.matrix(pcs[, c("pc1", "pc2", "pc3")])  # (b) first three principal components
)
input_labels <- c(weighted = "Weighted matrix (17 variables)", pca3 = "First three principal components")

# HDBSCAN for clusterboot: noise is returned as the last component and
# treated as noise (noisemethod = TRUE), so it never counts as a cluster.
hdbscan_cbi <- function(data, minPts) {
  h <- dbscan::hdbscan(data, minPts = minPts)
  cl <- h$cluster
  nccl <- max(cl)
  list(result = h, nc = nccl + 1, nccl = nccl,
       clusterlist = c(lapply(seq_len(nccl), function(i) cl == i), list(cl == 0)),
       partition = ifelse(cl == 0, nccl + 1, cl), clustermethod = "hdbscan")
}

# Labels with clusters renumbered by first appearance (noise stays 0), so two
# runs with the same clusters under different numbers can be recognised.
canonical <- function(cl) {
  ids <- unique(cl[cl > 0])
  ifelse(cl == 0, 0L, match(cl, ids))
}

message("Phase 6: HDBSCAN diagnostics")
labels <- data.frame(player_id = players$player_id, player = players$player)
diagnostics <- list()
runs <- list()
for (inp in names(inputs)) {
  for (m in min_pts_set) {
    run <- sprintf("%s_minpts%d", inp, m)
    h <- dbscan::hdbscan(inputs[[inp]], minPts = m)
    cl <- h$cluster
    n_cl <- max(cl)
    sizes <- tabulate(cl[cl > 0], nbins = n_cl)
    jacc <- rep(NA_real_, n_cl)
    if (n_cl >= 2) {
      cb <- fpc::clusterboot(inputs[[inp]], B = n_boot, bootmethod = "subset",
                             subtuning = floor(subsample * nrow(inputs[[inp]])),
                             clustermethod = hdbscan_cbi, noisemethod = TRUE, minPts = m,
                             seed = seed, count = FALSE)
      if (!identical(as.integer(cb$result$result$cluster), as.integer(cl))) {
        stop("clusterboot's base clustering differs from the HDBSCAN run ", run)
      }
      jacc <- cb$subsetmean[seq_len(n_cl)]   # the last component is noise
    }
    labels[[run]] <- cl
    runs[[run]] <- list(input = inp, min_pts = m, cluster = cl, jaccard = jacc, hdb = h)
    lowest <- if (n_cl >= 2) min(jacc) else NA
    diagnostics[[run]] <- data.frame(
      run = run, input = inp, min_pts = m, n_clusters = n_cl,
      cluster_sizes = if (n_cl > 0) paste(sizes, collapse = ", ") else "",
      noise_players = sum(cl == 0), noise_share = round(mean(cl == 0), 3),
      cluster_stability_scores = if (n_cl > 0) paste(sprintf("%.2f", h$cluster_scores), collapse = ", ") else "",
      avg_membership_prob_clustered = if (n_cl > 0) round(mean(h$membership_prob[cl > 0]), 3) else NA,
      avg_membership_prob_all = round(mean(h$membership_prob), 3),
      cluster_jaccards = if (n_cl >= 2) paste(sprintf("%.3f", jacc), collapse = ", ") else "",
      lowest_jaccard = round(lowest, 3),
      passes_user_rule = n_cl >= 2 && mean(cl == 0) < 0.5 && !is.na(lowest) && lowest >= 0.6
    )
    message(sprintf("  %-16s clusters %d  sizes [%s]  noise %3d (%.0f%%)  lowest Jaccard %s",
                    run, n_cl, paste(sizes, collapse = ", "), sum(cl == 0), 100 * mean(cl == 0),
                    ifelse(is.na(lowest), "-", sprintf("%.3f", lowest))))
  }
}
diagnostics <- bind_rows(diagnostics)

# Runs that give exactly the same clusters as an earlier run.
canon <- lapply(runs, function(r) canonical(r$cluster))
diagnostics$same_clusters_as <- vapply(seq_along(canon), function(i) {
  if (runs[[i]]$cluster |> max() == 0) return("")
  earlier <- which(vapply(canon[seq_len(i - 1)], function(x) identical(x, canon[[i]]), logical(1)))
  if (length(earlier)) names(canon)[earlier[1]] else ""
}, character(1))

write_out(diagnostics, file.path(tables_dir, "hdbscan_diagnostics.csv"))
write_out(labels, "data/processed/hdbscan_labels.csv")

# ---------------------------------------------------------------------------
# Figure: number of clusters and noise share against minPts, one line per
# input. Dashed lines mark the user's rule: at least two clusters, fewer
# than half the players as noise.
# ---------------------------------------------------------------------------
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"
series_cols <- c("Weighted matrix (17 variables)" = "#257de0", "First three principal components" = "#f47230")
panel_levels <- c("Number of clusters", "Share of players labeled noise")
fig_data <- diagnostics |>
  transmute(input = factor(input_labels[input], levels = names(series_cols)), min_pts,
            `Number of clusters` = n_clusters, `Share of players labeled noise` = noise_share) |>
  pivot_longer(c(`Number of clusters`, `Share of players labeled noise`), names_to = "panel", values_to = "value") |>
  mutate(panel = factor(panel, levels = panel_levels))
ref_lines <- data.frame(panel = factor(panel_levels, levels = panel_levels), y = c(2, 0.5),
                        label = c("at least 2 clusters", "half the players"))
dodge <- position_dodge(width = 0.8)
p <- ggplot(fig_data, aes(min_pts, value, colour = input, shape = input, linetype = input)) +
  geom_hline(data = ref_lines, aes(yintercept = y), colour = ink_2, linetype = "dashed", linewidth = 0.4,
             inherit.aes = FALSE) +
  geom_text(data = ref_lines, aes(x = 30, y = y, label = label), colour = ink_2, size = 3, hjust = 1, vjust = -0.6,
            inherit.aes = FALSE) +
  geom_line(linewidth = 0.8, position = dodge) +
  geom_point(size = 2.6, position = dodge) +
  facet_wrap(~ panel, scales = "free_y", ncol = 2) +
  scale_colour_manual(values = series_cols, name = NULL) +
  scale_shape_manual(values = c(16, 17), name = NULL) +
  scale_linetype_manual(values = c("solid", "22"), name = NULL) +
  scale_x_continuous(breaks = min_pts_set) +
  scale_y_continuous(breaks = function(l) if (diff(l) > 1.2) seq(0, ceiling(l[2])) else pretty(l)) +  # whole-number cluster counts
  labs(title = "HDBSCAN diagnostics for minPts = 5 to 30, on two inputs",
       subtitle = "279 players. A run with 0 clusters labels every player as noise. Points are offset slightly so overlapping lines stay visible.",
       x = "minPts", y = NULL) +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        strip.text = element_text(colour = ink, hjust = 0, face = "bold"),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        legend.position = "top", legend.justification = "left", legend.text = element_text(colour = ink),
        panel.grid.major = element_line(colour = grid_col, linewidth = 0.3), panel.grid.minor = element_blank(),
        plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "hdbscan_diagnostics.png"), p, width = 11, height = 5, dpi = 150)

# ---------------------------------------------------------------------------
# Profiles for runs with at least two clusters: one row per cluster, plus a
# noise row (cluster 0) listing the fifteen highest-minute noise players.
# ---------------------------------------------------------------------------
weights <- setNames(settings$weight, settings$variable)
Z <- sweep(inputs$weighted, 2, weights[vars], "/")      # z-scores before the block weights
positions <- c("pg_percent", "sg_percent", "sf_percent", "pf_percent", "c_percent")

for (run in names(runs)) {
  r <- runs[[run]]
  n_cl <- max(r$cluster)
  if (n_cl < 2) next
  cl <- r$cluster
  groups <- c(seq_len(n_cl), 0)
  z_means <- t(sapply(groups, function(g) colMeans(Z[cl == g, , drop = FALSE])))
  colnames(z_means) <- paste0("z_", vars)
  pos_means <- t(sapply(groups, function(g) colMeans(players[cl == g, positions, drop = FALSE])))
  colnames(pos_means) <- paste0("pos_", sub("_percent", "", positions))
  top_players <- vapply(groups, function(g) {
    idx <- which(cl == g)
    idx <- idx[order(-players$mp[idx])]
    paste(head(players$player[idx], if (g == 0) 15 else 8), collapse = "; ")
  }, character(1))
  profile <- data.frame(
    run = run, cluster = groups, group = ifelse(groups == 0, "noise", "cluster"),
    n_players = vapply(groups, function(g) sum(cl == g), integer(1)),
    mean_jaccard = c(round(r$jaccard, 3), NA),
    hdbscan_stability = c(round(r$hdb$cluster_scores, 3), NA),
    avg_membership_prob = round(vapply(groups, function(g) mean(r$hdb$membership_prob[cl == g]), numeric(1)), 3),
    round(z_means, 2), round(pos_means, 1),
    highest_minute_players = top_players,   # 8 per cluster, 15 for the noise row
    check.names = FALSE
  )
  write_out(profile, file.path(tables_dir, sprintf("hdbscan_profile_%s.csv", run)))
}

message("\nDiagnostics done.")
print(diagnostics |> select(run, n_clusters, cluster_sizes, noise_players, noise_share, lowest_jaccard,
                            passes_user_rule, same_clusters_as), row.names = FALSE)

# ===========================================================================
# Part 2: the final run, PCA input with minPts = 5 (chosen by the user;
# docs/decisions.md)
# ===========================================================================
final_input   <- "pca3"
final_min_pts <- 5
final_run     <- sprintf("%s_minpts%d", final_input, final_min_pts)
message("\nFinal run: ", final_run)

# Same settings as the diagnostics. gen_simplified_tree only adds the
# condensed tree for the figure; it doesn't change the clustering.
hdb <- dbscan::hdbscan(inputs[[final_input]], minPts = final_min_pts, gen_simplified_tree = TRUE)
if (!identical(as.integer(hdb$cluster), as.integer(labels[[final_run]]))) {
  stop("The final labels don't match the ", final_run, " column of hdbscan_labels.csv")
}
message("  labels match the ", final_run, " column of hdbscan_labels.csv")

# Group names, chosen by the user: the small cluster, the large cluster, noise.
final_sizes <- tabulate(hdb$cluster[hdb$cluster > 0])
if (length(final_sizes) != 2) stop("Expected two clusters in the final run")
group_names <- data.frame(hdb_cluster = c(which.min(final_sizes), which.max(final_sizes), 0L),
                          hdb_name = c("Pure rim bigs", "Main pool", "Outliers"))
write_out(group_names, "data/processed/hdbscan_group_names.csv")
name_of_group <- function(cl) group_names$hdb_name[match(cl, group_names$hdb_cluster)]

# Each player's group, membership probability and outlier score (GLOSH).
final_players <- data.frame(player_id = players$player_id, player = players$player, team = players$team,
                            mp = players$mp, hdb_cluster = hdb$cluster, hdb_name = name_of_group(hdb$cluster),
                            hdb_prob = round(hdb$membership_prob, 4), glosh = round(hdb$outlier_scores, 4))
write_out(final_players, "data/processed/hdbscan_final_players.csv")

# Full lists of the Pure rim bigs (by minutes) and the Outliers (by outlier
# score), with minutes and position. main_position is the position he played
# most often (largest play-by-play position percentage).
pos_labels <- c(pg_percent = "PG", sg_percent = "SG", sf_percent = "SF", pf_percent = "PF", c_percent = "C")
player_list <- data.frame(player = players$player, team = players$team, mp = players$mp,
                          main_position = unname(pos_labels[apply(players[positions], 1, which.max)]),
                          round(players[positions], 1),
                          membership_prob = round(hdb$membership_prob, 4), outlier_score_glosh = round(hdb$outlier_scores, 4),
                          check.names = FALSE)
names(player_list)[names(player_list) %in% positions] <- paste0("pos_", sub("_percent", "", positions))
rim_list <- player_list[hdb$cluster == group_names$hdb_cluster[1], ] |> arrange(desc(mp))
outlier_list <- player_list[hdb$cluster == 0, ] |> arrange(desc(outlier_score_glosh))
write_out(rim_list, file.path(tables_dir, "hdbscan_final_pure_rim_bigs.csv"))
write_out(outlier_list, file.path(tables_dir, "hdbscan_final_outliers.csv"))

# Profile of the three groups: size, average z-scores (before the block
# weights) on the 17 role variables, and average position percentages.
final_profile <- bind_rows(lapply(seq_len(nrow(group_names)), function(i) {
  in_group <- hdb$cluster == group_names$hdb_cluster[i]
  data.frame(hdb_name = group_names$hdb_name[i], hdb_cluster = group_names$hdb_cluster[i],
             n_players = sum(in_group),
             t(round(colMeans(Z[in_group, , drop = FALSE]), 2)),
             t(round(colMeans(players[in_group, positions, drop = FALSE]), 1)), check.names = FALSE)
}))
names(final_profile)[names(final_profile) %in% vars] <- paste0("z_", names(final_profile)[names(final_profile) %in% vars])
names(final_profile)[names(final_profile) %in% positions] <- paste0("pos_", sub("_percent", "", names(final_profile)[names(final_profile) %in% positions]))
write_out(final_profile, file.path(tables_dir, "hdbscan_final_profile.csv"))

# Robustness check: the final labels against the weighted-matrix run at the
# same minPts. Adjusted Rand index with noise as its own group (all 279
# players), and among players clustered in both runs.
alt_run <- sprintf("weighted_minpts%d", final_min_pts)
alt <- labels[[alt_run]]
alt_sizes <- tabulate(alt[alt > 0])
both_clustered <- hdb$cluster > 0 & alt > 0
robust_ari <- data.frame(
  comparison = c(sprintf("%s vs %s, all 279 players (noise as its own group)", final_run, alt_run),
                 sprintf("%s vs %s, players clustered in both runs", final_run, alt_run)),
  players = c(length(alt), sum(both_clustered)),
  adjusted_rand_index = round(c(mclust::adjustedRandIndex(hdb$cluster, alt),
                                mclust::adjustedRandIndex(hdb$cluster[both_clustered], alt[both_clustered])), 4)
)
write_out(robust_ari, file.path(tables_dir, "hdbscan_final_robustness_ari.csv"))
alt_levels <- c(seq_along(alt_sizes), 0)
alt_names <- c(sprintf("%s cluster %d (%d players)", alt_run, seq_along(alt_sizes), alt_sizes),
               sprintf("%s noise (%d players)", alt_run, sum(alt == 0)))
robust_xtab <- table(factor(name_of_group(hdb$cluster), levels = group_names$hdb_name),
                     factor(alt, levels = alt_levels, labels = alt_names))
write_out(data.frame(final_group = rownames(robust_xtab), unclass(robust_xtab), check.names = FALSE),
          file.path(tables_dir, "hdbscan_final_robustness_crosstab.csv"))

# The condensed cluster tree; the two selected clusters are marked.
png(file.path(figures_dir, "hdbscan_condensed_tree.png"), width = 10, height = 6.5, units = "in", res = 150)
plot(hdb, show_flat = TRUE, gradient = c("#9dc8f7", "#0e3d7e"), ylab = "eps (distance)",
     main = sprintf("HDBSCAN condensed cluster tree: PCA input (PC1-PC3), minPts = %d", final_min_pts))
mtext(sprintf("Boxed clusters: %d = %s (%d players), %d = %s (%d players). The other %d players are %s.",
              group_names$hdb_cluster[1], group_names$hdb_name[1], final_sizes[group_names$hdb_cluster[1]],
              group_names$hdb_cluster[2], group_names$hdb_name[2], final_sizes[group_names$hdb_cluster[2]],
              sum(hdb$cluster == 0), group_names$hdb_name[3]),
      side = 3, line = 0.3, cex = 0.85, col = "#666666")
invisible(dev.off())

message(sprintf("  groups: %s", paste(sprintf("%s %d", final_profile$hdb_name, final_profile$n_players), collapse = ", ")))
message(sprintf("  robustness vs %s: ARI %.3f (all players), %.3f (clustered in both)", alt_run,
                robust_ari$adjusted_rand_index[1], robust_ari$adjusted_rand_index[2]))
message("\nDone.")
