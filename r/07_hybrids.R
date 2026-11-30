# 07_hybrids.R
# Phase 8: hybrid players
#
# Flags hybrids (players between two k-means roles) and extremes (players
# far from every role) among the 279 players, using the saved k-means
# (k = 6) distances to all six centers, then cross-checks them against the
# HDBSCAN groups and outlier scores. Method logged in docs/decisions.md
# before any run:
#   d1 = distance to own center, d2 = distance to the next-closest center,
#   hybrid_ratio = d1 / d2; hybrid if the ratio is above 0.75 (simplified
#   silhouette below 0.25), with sensitivity checks at 0.70 and 0.80;
#   extreme if d1 is above Q3 + 1.5 x IQR of d1 across all 279 players.
# Exploratory and tentative: k-means with k = 2 and 3 on the hybrids alone
# (only if there are at least 30 hybrids). Results only; the user writes the
# interpretation.
#
# Value variables (salary, VORP, Win Shares, BPM) are not used.
#
# Inputs
#   data/processed/kmeans_k6_players.csv        role and distance to each center
#   data/processed/kmeans_k6_cluster_names.csv  role names
#   data/processed/hdbscan_final_players.csv    HDBSCAN group and outlier score (GLOSH)
#   data/processed/hdbscan_labels.csv           diagnostics labels (weighted input, minPts = 5)
#   data/processed/weighted_matrix_2025_26.csv  for the exploratory k-means on hybrids
#   output/tables/variable_settings_phase4.csv  block weights (to undo them for profiles)
# Outputs
#   data/processed/hybrids_2025_26.csv          every player's d1, d2, ratio, roles and flags
#   data/processed/hybrids_kmeans_tentative.csv exploratory labels for the hybrids
#   output/tables/hybrids_*.csv                 summaries and cross-checks
#   output/figures/hybrids_ratio_histogram.png  hybrid_ratio with the three cutoffs

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

seed            <- 2026            # the project seed (docs/decisions.md)
hybrid_cutoff   <- 0.75
cutoffs         <- c(0.70, 0.75, 0.80)
min_hybrids_exp <- 30              # run the exploratory step only with at least this many hybrids
n_starts        <- 100             # same k-means settings as Phase 5

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

km       <- read_csv("data/processed/kmeans_k6_players.csv")
km_names <- read_csv("data/processed/kmeans_k6_cluster_names.csv")
hdb      <- read_csv("data/processed/hdbscan_final_players.csv")
hdb_diag <- read_csv("data/processed/hdbscan_labels.csv")
weighted <- read_csv("data/processed/weighted_matrix_2025_26.csv")
settings <- read_csv("output/tables/variable_settings_phase4.csv")
stopifnot(nrow(km) == 279)

role_levels <- km_names$name[order(km_names$cluster)]
role_name <- function(i) km_names$name[match(i, km_names$cluster)]

message("Phase 8: hybrid players")

# ---------------------------------------------------------------------------
# d1, d2, ratio, second role, hybrid and extreme flags for every player.
# ---------------------------------------------------------------------------
D <- as.matrix(km[paste0("dist_c", seq_len(nrow(km_names)))])
if (!all(apply(D, 1, which.min) == km$km_cluster)) stop("A player's own center is not his nearest center")
d1 <- D[cbind(seq_len(nrow(D)), km$km_cluster)]
D_other <- D
D_other[cbind(seq_len(nrow(D)), km$km_cluster)] <- Inf
second  <- apply(D_other, 1, which.min)
d2      <- D_other[cbind(seq_len(nrow(D)), second)]
ratio   <- d1 / d2

q <- unname(quantile(d1, c(0.25, 0.75)))
extreme_cutoff <- q[2] + 1.5 * (q[2] - q[1])

hy <- data.frame(player_id = km$player_id, player = km$player, team = km$team, mp = km$mp,
                 own_role = role_name(km$km_cluster), second_role = role_name(second),
                 d1 = round(d1, 4), d2 = round(d2, 4), hybrid_ratio = round(ratio, 4),
                 is_hybrid = ratio > hybrid_cutoff,
                 is_hybrid_070 = ratio > 0.70, is_hybrid_080 = ratio > 0.80,
                 is_extreme = d1 > extreme_cutoff) |>
  mutate(hybrid_label = ifelse(is_hybrid, paste(own_role, second_role, sep = " / "), NA))
write_out(hy, "data/processed/hybrids_2025_26.csv")
message(sprintf("  extreme cutoff (Q3 + 1.5 IQR of d1): %.4f; extremes: %d", extreme_cutoff, sum(hy$is_extreme)))

# ---------------------------------------------------------------------------
# Summaries: hybrid share at the three cutoffs and extremes, overall and by
# role; role pairs among hybrids at 0.75; hybrid vs extreme.
# ---------------------------------------------------------------------------
summarise_roles <- function(df) {
  df |> summarise(players = n(),
                  hybrids_070 = sum(is_hybrid_070), hybrid_share_070 = round(mean(is_hybrid_070), 3),
                  hybrids_075 = sum(is_hybrid), hybrid_share_075 = round(mean(is_hybrid), 3),
                  hybrids_080 = sum(is_hybrid_080), hybrid_share_080 = round(mean(is_hybrid_080), 3),
                  extremes = sum(is_extreme), extreme_share = round(mean(is_extreme), 3))
}
by_role <- bind_rows(
  hy |> mutate(own_role = factor(own_role, levels = role_levels)) |> group_by(role = own_role) |>
    summarise_roles() |> mutate(role = as.character(role)),
  hy |> summarise_roles() |> mutate(role = "All players", .before = 1)
)
write_out(by_role, file.path(tables_dir, "hybrids_by_role.csv"))

pairs <- hy |>
  filter(is_hybrid) |>
  count(own_role, second_role, name = "hybrids") |>
  mutate(pair_either_order = ifelse(own_role < second_role, paste(own_role, second_role, sep = " + "),
                                    paste(second_role, own_role, sep = " + "))) |>
  group_by(pair_either_order) |>
  mutate(hybrids_either_order = sum(hybrids)) |>
  ungroup() |>
  arrange(desc(hybrids), own_role)
write_out(pairs, file.path(tables_dir, "hybrids_role_pairs.csv"))

two_by_two <- hy |>
  mutate(hybrid = ifelse(is_hybrid, "hybrid", "not hybrid"), extreme = ifelse(is_extreme, "extreme", "not extreme")) |>
  count(hybrid, extreme) |>
  pivot_wider(names_from = extreme, values_from = n, values_fill = 0)
write_out(two_by_two, file.path(tables_dir, "hybrids_hybrid_vs_extreme.csv"))

# ---------------------------------------------------------------------------
# Cross-check with HDBSCAN: category (hybrid / extreme / both / neither) by
# HDBSCAN group, noise in both HDBSCAN runs, average outlier score, and the
# Spearman correlation between hybrid_ratio and outlier score.
# ---------------------------------------------------------------------------
category_levels <- c("hybrid only", "extreme only", "both", "neither")
cx <- hy |>
  inner_join(hdb |> select(player_id, hdb_name, glosh), by = "player_id") |>
  inner_join(hdb_diag |> select(player_id, pca3_minpts5, weighted_minpts5), by = "player_id") |>
  mutate(category = factor(case_when(is_hybrid & is_extreme ~ "both", is_hybrid ~ "hybrid only",
                                     is_extreme ~ "extreme only", TRUE ~ "neither"), levels = category_levels),
         hdb_name = factor(hdb_name, levels = c("Pure rim bigs", "Main pool", "Outliers")),
         noise_both = pca3_minpts5 == 0 & weighted_minpts5 == 0)
stopifnot(nrow(cx) == 279)
xt <- table(cx$category, cx$hdb_name)
hdb_cross <- data.frame(category = category_levels, players = as.integer(rowSums(xt)), unclass(xt), check.names = FALSE) |>
  left_join(cx |> group_by(category) |>
              summarise(noise_in_both_runs = sum(noise_both), avg_outlier_score = round(mean(glosh), 3),
                        .groups = "drop") |> mutate(category = as.character(category)), by = "category")
hdb_cross <- bind_rows(hdb_cross, data.frame(category = "All players", players = nrow(cx),
                                             t(as.matrix(colSums(xt))), noise_in_both_runs = sum(cx$noise_both),
                                             avg_outlier_score = round(mean(cx$glosh), 3), check.names = FALSE))
write_out(hdb_cross, file.path(tables_dir, "hybrids_vs_hdbscan.csv"))

sp <- suppressWarnings(cor.test(cx$hybrid_ratio, cx$glosh, method = "spearman", exact = FALSE))
write_out(data.frame(measure = "Spearman correlation: hybrid_ratio vs HDBSCAN outlier score (GLOSH)",
                     players = nrow(cx), spearman_rho = round(unname(sp$estimate), 4), p_value = signif(sp$p.value, 3)),
          file.path(tables_dir, "hybrids_ratio_vs_outlier_score.csv"))

# The ten players with the highest ratios and the ten with the largest d1.
top_lists <- bind_rows(
  cx |> arrange(desc(hybrid_ratio)) |> slice_head(n = 10) |> mutate(list = "highest hybrid_ratio", rank = row_number()),
  cx |> arrange(desc(d1)) |> slice_head(n = 10) |> mutate(list = "largest d1", rank = row_number())
) |>
  transmute(list, rank, player, team, mp, own_role, second_role, d1, d2, hybrid_ratio, is_hybrid, is_extreme,
            hdb_name = as.character(hdb_name), outlier_score_glosh = round(glosh, 4))
write_out(top_lists, file.path(tables_dir, "hybrids_top10_ratio_and_d1.csv"))

# ---------------------------------------------------------------------------
# Exploratory and tentative: k-means with k = 2 and 3 on the hybrids alone,
# on the same weighted matrix, with the Phase 5 settings. Only if there are
# at least 30 hybrids.
# ---------------------------------------------------------------------------
vars <- settings$variable
weights <- setNames(settings$weight, settings$variable)
hyb_ids <- hy$player_id[hy$is_hybrid]
if (length(hyb_ids) >= min_hybrids_exp) {
  W_h <- as.matrix(weighted[match(hyb_ids, weighted$player_id), vars])
  Z_h <- sweep(W_h, 2, weights[vars], "/")      # z-scores before the block weights (relative to all 279)
  hyb <- hy[match(hyb_ids, hy$player_id), ]
  exp_labels <- data.frame(player_id = hyb$player_id, player = hyb$player, hybrid_label = hyb$hybrid_label)
  for (k in 2:3) {
    set.seed(seed)
    km_h <- stats::kmeans(W_h, centers = k, nstart = n_starts)
    exp_labels[[paste0("tentative_k", k)]] <- km_h$cluster
    prof <- bind_rows(lapply(seq_len(k), function(g) {
      idx <- which(km_h$cluster == g)
      z <- colMeans(Z_h[idx, , drop = FALSE])
      o <- order(z)
      labels_tab <- sort(table(hyb$hybrid_label[idx]), decreasing = TRUE)
      data.frame(k = k, group = g, tentative = TRUE, n_players = length(idx),
                 highest_z = paste(sprintf("%s %+.2f", settings$label[match(vars[rev(o)][1:3], vars)], z[rev(o)][1:3]), collapse = "; "),
                 lowest_z = paste(sprintf("%s %+.2f", settings$label[match(vars[o][1:3], vars)], z[o][1:3]), collapse = "; "),
                 top5_by_minutes = paste(head(hyb$player[idx][order(-hyb$mp[idx])], 5), collapse = "; "),
                 most_common_hybrid_labels = paste(sprintf("%s (%d)", names(labels_tab), labels_tab)[seq_len(min(3, length(labels_tab)))], collapse = "; "),
                 t(round(z, 2)), check.names = FALSE)
    }))
    names(prof)[names(prof) %in% vars] <- paste0("z_", names(prof)[names(prof) %in% vars])
    write_out(prof, file.path(tables_dir, sprintf("hybrids_kmeans_k%d_tentative.csv", k)))
  }
  write_out(exp_labels, "data/processed/hybrids_kmeans_tentative.csv")
  message(sprintf("  exploratory k-means run on %d hybrids (tentative)", length(hyb_ids)))
} else {
  message(sprintf("  only %d hybrids: exploratory k-means skipped", length(hyb_ids)))
}

# ---------------------------------------------------------------------------
# Figure: histogram of hybrid_ratio with the three cutoffs marked.
# ---------------------------------------------------------------------------
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"
cut_df <- data.frame(cutoff = cutoffs, n_above = vapply(cutoffs, function(c) sum(ratio > c), integer(1))) |>
  mutate(linetype = ifelse(cutoff == hybrid_cutoff, "main", "sensitivity"))
bin_max <- max(table(cut(hy$hybrid_ratio, breaks = seq(0, 1, 0.025), include.lowest = TRUE)))
p <- ggplot(hy, aes(hybrid_ratio)) +
  geom_histogram(binwidth = 0.025, boundary = 0, fill = "#257de0", colour = "white", linewidth = 0.3) +
  geom_vline(data = cut_df, aes(xintercept = cutoff, linetype = linetype), colour = ink, linewidth = 0.5,
             show.legend = FALSE) +
  geom_label(data = cut_df, aes(x = cutoff, y = bin_max * 1.12, label = sprintf("%.2f", cutoff)), colour = ink,
             fill = "white", linewidth = 0, label.padding = unit(0.12, "lines"),
             size = 3.3, vjust = 0) +
  scale_linetype_manual(values = c(main = "solid", sensitivity = "dashed")) +
  scale_x_continuous(breaks = seq(0, 1, 0.1), limits = c(0, 1)) +
  scale_y_continuous(limits = c(0, bin_max * 1.22), expand = expansion(mult = c(0, 0))) +
  labs(title = "Hybrid ratio (d1 / d2) for the 279 players",
       subtitle = sprintf(paste0("d1 = distance to own k-means center, d2 = distance to the next-closest center. ",
                                 "Solid line: 0.75 cutoff; dashed: 0.70 and 0.80.\nPlayers above each cutoff: %s."),
                          paste(sprintf("%d above %.2f", cut_df$n_above, cut_df$cutoff), collapse = ", ")),
       x = "hybrid_ratio", y = "Players") +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        panel.grid.major = element_line(colour = grid_col, linewidth = 0.3), panel.grid.minor = element_blank(),
        plot.margin = margin(10, 20, 10, 10), plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "hybrids_ratio_histogram.png"), p, width = 10, height = 5, dpi = 150)

message("\nDone.")
print(by_role, row.names = FALSE)
