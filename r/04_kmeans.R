# 04_kmeans.R
# Phase 5: k-means
#
# Part 1 (diagnostics): runs k-means on the weighted 279-player matrix from
# Phase 4 for k = 2 to 10 and records, for each k: total within-cluster sum
# of squares, average silhouette, smallest cluster size, and bootstrap
# stability (each cluster's mean Jaccard from fpc::clusterboot). Saves a
# diagnostics figure and, for k = 4 to 8, a profile of each solution.
#
# Part 2 (final solution): fits the user's chosen k = 6 with the same
# settings, saves each player's cluster and distances to the six centers,
# assigns the 500-999-minute players to their nearest center (tentative),
# runs the steal % weight 1.0 sensitivity test, and fits a decision tree
# (depth 4; depth 3 kept for comparison, both cross-validated) that predicts
# the cluster from the role variables in original units.
#
# Clusters are numbered 1 to 6 and not named; the user names them. Value
# variables (salary, VORP, Win Shares, BPM) are not used anywhere here.
#
# Inputs
#   data/processed/weighted_matrix_2025_26.csv   279 x 17 weighted matrix
#   data/processed/players_2025_26.csv           minutes, positions, raw play-type frequencies
#   output/tables/variable_settings_phase4.csv   block weights (to undo them for profiles)
# Outputs
#   data/processed/kmeans_labels_k2_10.csv       cluster label of every player for each k
#   output/tables/kmeans_diagnostics.csv         one row per k
#   output/tables/kmeans_profile_k4.csv ... k8   one row per cluster
#   output/figures/kmeans_diagnostics.png        three panels against k
#   data/processed/kmeans_k6_players.csv         final cluster + distance to each center
#   data/processed/kmeans_k6_centers.csv         the six centers (weighted units)
#   data/processed/kmeans_k6_players_500_999.csv nearest-center assignment, tentative
#   output/tables/kmeans_k6_*.csv                low-minute counts, steal % test, tree
#   output/figures/kmeans_k6_decision_tree.png   the decision tree

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

seed     <- 2026          # the project seed (docs/decisions.md)
k_range  <- 2:10
n_starts <- 100           # random starts per k
n_boot   <- 100           # bootstrap resamples per k
profile_k <- 4:8

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

weighted <- read_csv("data/processed/weighted_matrix_2025_26.csv")
players  <- read_csv("data/processed/players_2025_26.csv")
settings <- read_csv("output/tables/variable_settings_phase4.csv")
vars <- settings$variable

if (!identical(weighted$player_id, players$player_id)) {
  players <- players[match(weighted$player_id, players$player_id), ]
}
stopifnot(identical(weighted$player_id, players$player_id), nrow(weighted) == 279)
W <- as.matrix(weighted[, vars])
D <- dist(W)   # Euclidean distances on the weighted matrix, for the silhouette

# The k-means run used both for the solution and inside clusterboot.
kmeans_cbi <- function(data, k, nstart) {
  km <- stats::kmeans(data, centers = k, nstart = nstart)
  list(result = km, nc = k, clusterlist = lapply(seq_len(k), function(i) km$cluster == i),
       partition = km$cluster, clustermethod = "kmeans")
}

message("Phase 5: k-means diagnostics")
labels <- data.frame(player_id = players$player_id, player = players$player)
diagnostics <- list()
jaccards <- list()
for (k in k_range) {
  set.seed(seed)
  km <- stats::kmeans(W, centers = k, nstart = n_starts)
  sil <- cluster::silhouette(km$cluster, D)
  cb <- fpc::clusterboot(W, B = n_boot, bootmethod = "boot", clustermethod = kmeans_cbi,
                         k = k, nstart = n_starts, seed = seed, count = FALSE)
  if (!identical(as.integer(cb$partition), as.integer(km$cluster))) {
    stop("clusterboot's base clustering differs from the k-means solution for k = ", k)
  }
  sizes <- as.integer(table(factor(km$cluster, levels = seq_len(k))))
  jaccards[[as.character(k)]] <- cb$bootmean
  labels[[paste0("k", k)]] <- km$cluster
  diagnostics[[length(diagnostics) + 1]] <- data.frame(
    k = k,
    tot_withinss = round(km$tot.withinss, 3),
    avg_silhouette = round(mean(sil[, "sil_width"]), 4),
    smallest_cluster = min(sizes),
    lowest_jaccard = round(min(cb$bootmean), 3),
    cluster_sizes = paste(sizes, collapse = ", "),
    cluster_jaccards = paste(sprintf("%.3f", cb$bootmean), collapse = ", ")
  )
  message(sprintf("  k = %2d  WSS %.1f  silhouette %.3f  smallest %d  lowest Jaccard %.3f",
                  k, km$tot.withinss, mean(sil[, "sil_width"]), min(sizes), min(cb$bootmean)))
}
diagnostics <- bind_rows(diagnostics)
write_out(diagnostics, file.path(tables_dir, "kmeans_diagnostics.csv"))
write_out(labels, "data/processed/kmeans_labels_k2_10.csv")

# ---------------------------------------------------------------------------
# Diagnostics figure: three panels against k. Reference lines on the Jaccard
# panel mark the plan's stability readings (0.75 stable, below 0.6 not
# trustworthy). No k is marked: the user chooses k.
# ---------------------------------------------------------------------------
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"; blue <- "#257de0"
panel_levels <- c("Total within-cluster sum of squares", "Average silhouette", "Lowest cluster Jaccard (bootstrap)")
fig_data <- diagnostics |>
  transmute(k, `Total within-cluster sum of squares` = tot_withinss, `Average silhouette` = avg_silhouette,
            `Lowest cluster Jaccard (bootstrap)` = lowest_jaccard) |>
  pivot_longer(-k, names_to = "panel", values_to = "value") |>
  mutate(panel = factor(panel, levels = panel_levels))
ref_lines <- data.frame(panel = factor(panel_levels[3], levels = panel_levels), y = c(0.75, 0.6),
                        label = c("0.75 stable", "0.60 not trustworthy below"))
p <- ggplot(fig_data, aes(k, value)) +
  geom_hline(data = ref_lines, aes(yintercept = y), colour = ink_2, linetype = "dashed", linewidth = 0.4) +
  geom_text(data = ref_lines, aes(x = 10, y = y, label = label), colour = ink_2, size = 3,
            hjust = 1, vjust = -0.5) +
  geom_line(colour = blue, linewidth = 0.8) +
  geom_point(colour = blue, size = 2.4) +
  facet_wrap(~ panel, scales = "free_y", ncol = 3) +
  scale_x_continuous(breaks = k_range) +
  labs(title = "K-means diagnostics for k = 2 to 10",
       subtitle = sprintf("279 players, 17 weighted role variables. %d random starts per k, seed %d; Jaccard from %d bootstrap resamples.",
                          n_starts, seed, n_boot),
       x = "Number of clusters (k)", y = NULL) +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        strip.text = element_text(colour = ink, hjust = 0, face = "bold"),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        panel.grid.major = element_line(colour = grid_col, linewidth = 0.3), panel.grid.minor = element_blank(),
        plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "kmeans_diagnostics.png"), p, width = 12, height = 4.5, dpi = 150)

# ---------------------------------------------------------------------------
# Profiles for k = 4 to 8: one row per cluster.
# ---------------------------------------------------------------------------
weights <- setNames(settings$weight, settings$variable)
Z <- sweep(W, 2, weights[vars], "/")            # z-scores before the block weights
playtypes <- c("freq_pnr_handler", "freq_iso", "freq_spot_up", "freq_roll_man", "freq_cut")
positions <- c("pg_percent", "sg_percent", "sf_percent", "pf_percent", "c_percent")

for (k in profile_k) {
  cl <- labels[[paste0("k", k)]]
  z_means <- aggregate(as.data.frame(Z), by = list(cluster = cl), FUN = mean)
  names(z_means)[-1] <- paste0("z_", names(z_means)[-1])
  pos_means <- aggregate(players[positions], by = list(cluster = cl), FUN = mean)
  names(pos_means)[-1] <- paste0("pos_", sub("_percent", "", names(pos_means)[-1]))
  zero_share <- aggregate(players[playtypes], by = list(cluster = cl), FUN = function(x) mean(x == 0))
  names(zero_share)[-1] <- paste0("zero_share_", sub("freq_", "", names(zero_share)[-1]))
  top8 <- players |>
    mutate(cluster = cl) |>
    group_by(cluster) |>
    arrange(desc(mp), .by_group = TRUE) |>
    summarise(top8_by_minutes = paste(head(player, 8), collapse = "; "), .groups = "drop")
  profile <- data.frame(k = k, cluster = seq_len(k),
                        n_players = as.integer(table(factor(cl, levels = seq_len(k)))),
                        mean_jaccard = round(jaccards[[as.character(k)]], 3)) |>
    left_join(z_means, by = "cluster") |>
    left_join(pos_means, by = "cluster") |>
    left_join(zero_share, by = "cluster") |>
    left_join(top8, by = "cluster") |>
    mutate(across(starts_with("z_"), ~ round(.x, 2)), across(starts_with("pos_"), ~ round(.x, 1)),
           across(starts_with("zero_share_"), ~ round(.x, 2)))
  write_out(profile, file.path(tables_dir, sprintf("kmeans_profile_k%d.csv", k)))
}

message("\nDiagnostics done.")
print(diagnostics, row.names = FALSE)

# ===========================================================================
# Part 2: the final solution, k = 6 (chosen by the user; docs/decisions.md)
# ===========================================================================
final_k <- 6
message("\nFinal solution: k = ", final_k)

# Same settings as the diagnostics, so the labels match kmeans_labels_k2_10.csv.
set.seed(seed)
km_final <- stats::kmeans(W, centers = final_k, nstart = n_starts)
if (!identical(as.integer(km_final$cluster), as.integer(labels[[paste0("k", final_k)]]))) {
  stop("The final k = 6 labels don't match the k = 6 column from the diagnostics")
}
message("  labels match the k = 6 column of kmeans_labels_k2_10.csv")

# Cluster names, chosen by the user (docs/decisions.md). They are labels only
# and don't change any assignment.
cluster_names <- c("Secondary guards", "Versatile forwards", "Lead creators",
                   "Rim bigs", "Floor spacers", "Low-usage wings")
name_of <- function(i) cluster_names[as.integer(i)]
write_out(data.frame(cluster = seq_len(final_k), name = cluster_names), "data/processed/kmeans_k6_cluster_names.csv")
# Add the names to the k = 6 profile written in Part 1.
profile_k6 <- read_csv(file.path(tables_dir, "kmeans_profile_k6.csv")) |>
  mutate(cluster_name = name_of(cluster), .after = cluster)
write_out(profile_k6, file.path(tables_dir, "kmeans_profile_k6.csv"))

# Each player's Euclidean distance to all six centers on the weighted matrix.
centers <- km_final$centers
center_dist <- function(M) {
  d <- sapply(seq_len(final_k), function(j) sqrt(rowSums(sweep(M, 2, centers[j, ], "-")^2)))
  d <- matrix(d, ncol = final_k, dimnames = list(NULL, paste0("dist_c", seq_len(final_k))))
  d
}
dist_final <- center_dist(W)
if (!all(apply(dist_final, 1, which.min) == km_final$cluster)) {
  stop("A player is closer to another center than to his own")
}
write_out(data.frame(player_id = players$player_id, player = players$player, team = players$team, mp = players$mp,
                     km_cluster = km_final$cluster, km_name = name_of(km_final$cluster), round(dist_final, 4)),
          "data/processed/kmeans_k6_players.csv")
write_out(data.frame(cluster = seq_len(final_k), round(centers, 4), check.names = FALSE),
          "data/processed/kmeans_k6_centers.csv")

# Players with 500-999 minutes: nearest center, flagged as tentative.
mid <- read_csv("data/processed/weighted_matrix_500_999.csv")
dist_mid <- center_dist(as.matrix(mid[, vars]))
mid_cluster <- apply(dist_mid, 1, which.min)
write_out(data.frame(player_id = mid$player_id, player = mid$player, mp = mid$mp, km_cluster = mid_cluster,
                     km_name = name_of(mid_cluster), tentative = TRUE, round(dist_mid, 4)),
          "data/processed/kmeans_k6_players_500_999.csv")
mid_counts <- data.frame(cluster = seq_len(final_k), cluster_name = cluster_names,
                         players_1000_plus = tabulate(km_final$cluster, nbins = final_k),
                         players_500_999_tentative = tabulate(mid_cluster, nbins = final_k))
write_out(mid_counts, file.path(tables_dir, "kmeans_k6_low_minute_counts.csv"))

# ---------------------------------------------------------------------------
# Sensitivity test: steal % at weight 1.0, everything else the same.
# ---------------------------------------------------------------------------
W_steal <- W
W_steal[, "stl_percent"] <- W_steal[, "stl_percent"] / weights[["stl_percent"]] * 1.0
set.seed(seed)
km_steal <- stats::kmeans(W_steal, centers = final_k, nstart = n_starts)
ari <- mclust::adjustedRandIndex(km_final$cluster, km_steal$cluster)
xtab <- table(factor(km_final$cluster, levels = seq_len(final_k)), factor(km_steal$cluster, levels = seq_len(final_k)))
xtab_out <- data.frame(main_cluster = seq_len(final_k), main_cluster_name = cluster_names,
                       unclass(xtab)[, , drop = FALSE], check.names = FALSE)
names(xtab_out)[-(1:2)] <- paste0("steal_1.0_cluster_", seq_len(final_k))
write_out(xtab_out, file.path(tables_dir, "kmeans_k6_steal_sensitivity_crosstab.csv"))

# Pair each main cluster with one steal-1.0 cluster so that the most players
# stay together (best of all 720 one-to-one pairings), then see what moved.
permutations <- function(v) {
  if (length(v) <= 1) return(list(v))
  do.call(c, lapply(seq_along(v), function(i) lapply(permutations(v[-i]), function(p) c(v[i], p))))
}
perms <- permutations(seq_len(final_k))
kept <- vapply(perms, function(p) sum(xtab[cbind(seq_len(final_k), p)]), numeric(1))
match_to <- perms[[which.max(kept)]]
steal_by_cluster <- data.frame(main_cluster = seq_len(final_k), main_cluster_name = cluster_names,
                               size = as.integer(rowSums(xtab)),
                               matched_steal_1.0_cluster = match_to,
                               players_kept = as.integer(xtab[cbind(seq_len(final_k), match_to)])) |>
  mutate(players_moved = size - players_kept, share_kept = round(players_kept / size, 3)) |>
  arrange(share_kept)
write_out(steal_by_cluster, file.path(tables_dir, "kmeans_k6_steal_sensitivity_by_cluster.csv"))
moved <- data.frame(player = players$player, mp = players$mp, main_cluster = km_final$cluster,
                    steal_1.0_cluster = km_steal$cluster) |>
  filter(steal_1.0_cluster != match_to[main_cluster]) |>
  mutate(steal_1.0_cluster_matches_main = match(steal_1.0_cluster, match_to),
         main_cluster_name = name_of(main_cluster), .after = main_cluster) |>
  mutate(steal_1.0_cluster_matches_main_name = name_of(steal_1.0_cluster_matches_main)) |>
  arrange(main_cluster, desc(mp))
write_out(moved, file.path(tables_dir, "kmeans_k6_steal_sensitivity_moved_players.csv"))
# Every player's label in the steal % 1.0 solution (Phase 9 uses them).
write_out(data.frame(player_id = players$player_id, player = players$player,
                     km_cluster = km_final$cluster, km_name = name_of(km_final$cluster),
                     steal_1.0_cluster = km_steal$cluster,
                     steal_1.0_matches_main_cluster = match(km_steal$cluster, match_to),
                     steal_1.0_matches_main_name = name_of(match(km_steal$cluster, match_to))),
          "data/processed/kmeans_k6_steal_1.0_labels.csv")
write_out(data.frame(test = "steal % weight 1.0 vs 0.5", adjusted_rand_index = round(ari, 4),
                     players_moved = nrow(moved)),
          file.path(tables_dir, "kmeans_k6_steal_sensitivity_ari.csv"))

# ---------------------------------------------------------------------------
# Decision tree: predicts the cluster from the 17 role variables in their
# original units. A guide to reading the clusters, not a prediction model.
# The main tree has depth 4 at most (the user's choice); the depth-3 tree is
# kept for comparison. Both get 10-fold cross-validated accuracy.
# ---------------------------------------------------------------------------
tree_vars <- c(usage_pct = "usg_percent", assist_pct = "ast_percent", pnr_handler_freq = "freq_pnr_handler",
               iso_freq = "freq_iso", spot_up_freq = "freq_spot_up", roll_man_freq = "freq_roll_man",
               cut_freq = "freq_cut", three_pa_rate = "x3p_ar", share_3_10ft = "percent_fga_from_x3_10_range",
               share_16ft_3p = "percent_fga_from_x16_3p_range", share_0_3ft = "percent_fga_from_x0_3_range",
               dunk_share = "percent_dunks_of_fga", ft_rate = "f_tr", orb_pct = "orb_percent",
               drb_pct = "drb_percent", blk_pct = "blk_percent", stl_pct = "stl_percent")
tree_data <- setNames(players[unname(tree_vars)], names(tree_vars))
tree_data$cluster <- factor(km_final$cluster, levels = seq_len(final_k))
tree_depths <- c(3, 4)
main_depth  <- 4
n_folds     <- 10

# Same settings at every depth: rpart defaults except the maximum depth.
fit_tree <- function(data, depth) {
  set.seed(seed)   # rpart's internal cross-validation uses random folds
  rpart::rpart(cluster ~ ., data = data, method = "class", control = rpart::rpart.control(maxdepth = depth))
}
# 10-fold cross-validation: random folds from the project seed, the same folds
# for both depths; each fold's players are predicted by a tree fitted without them.
set.seed(seed)
folds <- sample(rep(seq_len(n_folds), length.out = nrow(tree_data)))
cv_predict <- function(depth) {
  pred <- factor(rep(NA, nrow(tree_data)), levels = levels(tree_data$cluster))
  for (f in seq_len(n_folds)) {
    fit <- fit_tree(tree_data[folds != f, ], depth)
    pred[folds == f] <- predict(fit, tree_data[folds == f, ], type = "class")
  }
  pred
}
# One row per leaf: its rule, how many players it holds, how many of them it
# classifies correctly, and a "mixed" flag when its predicted cluster is under
# half of its players.
leaf_rules <- function(tree) {
  rr <- rpart.plot::rpart.rules(tree, cover = TRUE, nn = TRUE, roundint = FALSE)
  leaf <- as.integer(rownames(tree$frame)[tree$where])
  out <- data.frame(leaf_node = as.integer(rr[[1]]), predicted_cluster = as.integer(as.character(rr[[2]])),
                    rule = apply(rr[, -c(1, 2, ncol(rr)), drop = FALSE], 1,
                                 function(r) trimws(gsub("\\s+", " ", paste(r, collapse = " ")))),
                    share_of_players = trimws(rr[[ncol(rr)]]))
  out |>
    mutate(predicted_cluster_name = name_of(predicted_cluster), .after = predicted_cluster,
           players = vapply(leaf_node, function(n) sum(leaf == n), integer(1)),
           correctly_classified = vapply(seq_along(leaf_node), function(i)
             sum(leaf == leaf_node[i] & as.integer(as.character(tree_data$cluster)) == predicted_cluster[i]), integer(1)),
           mixed_leaf = correctly_classified / players < 0.5)
}

trees    <- setNames(lapply(tree_depths, function(d) fit_tree(tree_data, d)), paste0("depth_", tree_depths))
fit_pred <- lapply(trees, function(t) predict(t, tree_data, type = "class"))
cv_pred  <- setNames(lapply(tree_depths, cv_predict), names(trees))
by_cluster <- function(pred) tapply(pred == tree_data$cluster, tree_data$cluster, mean)

tree_comparison <- data.frame(
  measure = c("leaves", "accuracy, fitted players", "accuracy, 10-fold cross-validated",
              paste0("cluster ", seq_len(final_k), " (", cluster_names, ") accuracy, fitted players"),
              paste0("cluster ", seq_len(final_k), " (", cluster_names, ") accuracy, 10-fold cross-validated")),
  players = c(NA, nrow(tree_data), nrow(tree_data), rep(tabulate(tree_data$cluster, nbins = final_k), 2))
)
for (nm in names(trees)) {
  tree_comparison[[nm]] <- c(sum(trees[[nm]]$frame$var == "<leaf>"),
                             round(mean(fit_pred[[nm]] == tree_data$cluster), 3),
                             round(mean(cv_pred[[nm]] == tree_data$cluster), 3),
                             round(by_cluster(fit_pred[[nm]]), 3), round(by_cluster(cv_pred[[nm]]), 3))
}
write_out(tree_comparison, file.path(tables_dir, "kmeans_k6_tree_comparison.csv"))

tree <- trees[[paste0("depth_", main_depth)]]
pred <- fit_pred[[paste0("depth_", main_depth)]]
write_out(leaf_rules(tree), file.path(tables_dir, "kmeans_k6_tree_rules.csv"))
write_out(leaf_rules(trees$depth_3), file.path(tables_dir, "kmeans_k6_tree_rules_depth3.csv"))

# Where cluster 3's misclassified players land, at both depths.
cluster3_missed <- bind_rows(lapply(names(trees), function(nm) {
  t <- trees[[nm]]
  leaf <- as.integer(rownames(t$frame)[t$where])
  idx <- which(tree_data$cluster == "3" & fit_pred[[nm]] != "3")
  data.frame(depth = sub("depth_", "", nm), player = players$player[idx], mp = players$mp[idx],
             predicted_cluster = as.integer(as.character(fit_pred[[nm]][idx])), leaf_node = leaf[idx]) |>
    mutate(predicted_cluster_name = name_of(predicted_cluster), .after = predicted_cluster) |>
    left_join(leaf_rules(t) |> select(leaf_node, rule), by = "leaf_node")
})) |> arrange(depth, leaf_node, desc(mp))
write_out(cluster3_missed, file.path(tables_dir, "kmeans_k6_tree_cluster3_misclassified.csv"))

# Cluster colors: the reference categorical palette in fixed order (slot 1 =
# cluster 1, ...), tinted so the black node text stays readable.
cluster_colors <- c("#257de0", "#f47230", "#00b894", "#f2a600", "#ee7fac", "#008a17")
tint <- function(col, amount = 0.55) grDevices::colorRampPalette(c(col, "white"))(100)[round(amount * 100)]
tree_plot <- tree
attr(tree_plot, "ylevels") <- cluster_names   # show names instead of numbers; same tree
png(file.path(figures_dir, "kmeans_k6_decision_tree.png"), width = 16, height = 8, units = "in", res = 150)
rpart.plot::rpart.plot(tree_plot, type = 2, extra = 102, under = TRUE, roundint = FALSE,
                       box.palette = as.list(vapply(cluster_colors, tint, character(1))),
                       shadow.col = 0, branch.col = "#666666", split.col = "#191919", col = "#191919",
                       main = sprintf(paste0("How to read the k = 6 clusters: a depth-%d tree on the role variables ",
                                             "(%.0f%% of the 279 players classified correctly; %.0f%% cross-validated)"),
                                      main_depth, 100 * mean(pred == tree_data$cluster),
                                      100 * mean(cv_pred[[paste0("depth_", main_depth)]] == tree_data$cluster)),
                       cex.main = 0.95)
invisible(dev.off())

message(sprintf("  steal %% at 1.0: adjusted Rand index %.3f, %d players moved", ari, nrow(moved)))
message(sprintf("  500-999-minute players per cluster: %s", paste(mid_counts$players_500_999_tentative, collapse = ", ")))
for (nm in names(trees)) {
  message(sprintf("  decision tree, %s: accuracy %.3f on the 279 players, %.3f cross-validated", sub("_", " ", nm),
                  mean(fit_pred[[nm]] == tree_data$cluster), mean(cv_pred[[nm]] == tree_data$cluster)))
}
message("\nDone.")
