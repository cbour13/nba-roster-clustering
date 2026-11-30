# 06_compare.R
# Phase 7: compare k-means and HDBSCAN
#
# Compares the final k-means roles (k = 6, Phase 5) with the final HDBSCAN
# groups (Pure rim bigs, Main pool, Outliers; Phase 6) for the same 279
# players: a cross-table, agreement measures (adjusted Rand index and
# normalized mutual information) with and without the Outliers, the Outliers
# within each role, the k-means Rim bigs who are not Pure rim bigs, and the
# rank correlation between HDBSCAN outlier score and distance to the k-means
# center. Results only; the user writes the interpretation.
#
# Value variables (salary, VORP, Win Shares, BPM) are not used. No
# randomness is used, so no seed is set.
#
# Inputs
#   data/processed/kmeans_k6_players.csv        k-means role and distance to each center
#   data/processed/kmeans_k6_cluster_names.csv  role names
#   data/processed/hdbscan_final_players.csv    HDBSCAN group, membership probability, GLOSH
#   data/processed/hdbscan_group_names.csv      group names
#   data/processed/hdbscan_labels.csv           diagnostics labels (weighted input, minPts = 5)
# Outputs
#   output/tables/compare_*.csv                 tables listed below
#   output/figures/compare_roles_by_hdbscan_group.png

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

km        <- read_csv("data/processed/kmeans_k6_players.csv")
km_names  <- read_csv("data/processed/kmeans_k6_cluster_names.csv")
hdb       <- read_csv("data/processed/hdbscan_final_players.csv")
hdb_names <- read_csv("data/processed/hdbscan_group_names.csv")
hdb_diag  <- read_csv("data/processed/hdbscan_labels.csv")

d <- km |>
  select(player_id, player, team, mp, km_cluster, km_name, starts_with("dist_c")) |>
  inner_join(hdb |> select(player_id, hdb_cluster, hdb_name, hdb_prob, glosh), by = "player_id") |>
  inner_join(hdb_diag |> select(player_id, weighted_minpts5), by = "player_id")
stopifnot(nrow(d) == 279, !anyNA(d$km_cluster), !anyNA(d$hdb_cluster))

role_levels  <- km_names$name[order(km_names$cluster)]
group_levels <- c("Pure rim bigs", "Main pool", "Outliers")
stopifnot(setequal(group_levels, hdb_names$hdb_name))
d <- d |> mutate(km_name = factor(km_name, levels = role_levels), hdb_name = factor(hdb_name, levels = group_levels))

# Distance to the player's own k-means center.
dist_cols <- paste0("dist_c", seq_len(nrow(km_names)))
d$dist_own_center <- as.matrix(d[dist_cols])[cbind(seq_len(nrow(d)), d$km_cluster)]

message("Phase 7: compare k-means and HDBSCAN")

# ---------------------------------------------------------------------------
# 1. Cross-table: k-means roles (rows) by HDBSCAN groups, counts and row %.
# ---------------------------------------------------------------------------
xt <- table(d$km_name, d$hdb_name)
xt_all <- rbind(xt, `All players` = colSums(xt))
crosstab <- data.frame(role = rownames(xt_all), players = rowSums(xt_all), unclass(xt_all), check.names = FALSE)
names(crosstab)[3:5] <- paste0(group_levels, " (n)")
row_pct <- round(100 * unclass(xt_all) / rowSums(xt_all), 1)
colnames(row_pct) <- paste0(group_levels, " (row %)")
crosstab <- cbind(crosstab, row_pct)
write_out(crosstab, file.path(tables_dir, "compare_crosstab.csv"))

# ---------------------------------------------------------------------------
# 2. Agreement: adjusted Rand index and normalized mutual information, for all
#    279 players (Outliers as their own group) and without the Outliers.
#    NMI is reported with aricode's default normalization ("max") and two
#    other common ones ("sqrt" and "sum", the arithmetic mean).
# ---------------------------------------------------------------------------
agreement_row <- function(label, a, b) {
  data.frame(comparison = label, players = length(a),
             adjusted_rand_index = round(aricode::ARI(a, b), 4),
             nmi_max = round(aricode::NMI(a, b, variant = "max"), 4),
             nmi_sqrt = round(aricode::NMI(a, b, variant = "sqrt"), 4),
             nmi_arithmetic = round(aricode::NMI(a, b, variant = "sum"), 4))
}
no_out <- d$hdb_name != "Outliers"
agreement <- bind_rows(
  agreement_row("all 279 players, Outliers as their own group", d$km_cluster, d$hdb_cluster),
  agreement_row("without the Outliers", d$km_cluster[no_out], d$hdb_cluster[no_out])
)
write_out(agreement, file.path(tables_dir, "compare_agreement.csv"))

# ---------------------------------------------------------------------------
# 3. Outliers within each k-means role: share of the role, average outlier
#    score (all the role's players, and its Outliers only), and the share
#    that is noise in both HDBSCAN runs (PCA and weighted input, minPts = 5).
# ---------------------------------------------------------------------------
outliers_by_role <- d |>
  mutate(noise_both = hdb_cluster == 0 & weighted_minpts5 == 0) |>
  group_by(role = km_name) |>
  summarise(players = n(),
            outliers = sum(hdb_name == "Outliers"),
            outlier_share = round(mean(hdb_name == "Outliers"), 3),
            avg_outlier_score_all_players = round(mean(glosh), 3),
            avg_outlier_score_outliers = round(mean(glosh[hdb_name == "Outliers"]), 3),
            noise_in_both_runs = sum(noise_both),
            noise_in_both_runs_share = round(mean(noise_both), 3),
            .groups = "drop") |>
  mutate(role = as.character(role))
all_row <- d |>
  mutate(noise_both = hdb_cluster == 0 & weighted_minpts5 == 0) |>
  summarise(role = "All players", players = n(), outliers = sum(hdb_name == "Outliers"),
            outlier_share = round(mean(hdb_name == "Outliers"), 3),
            avg_outlier_score_all_players = round(mean(glosh), 3),
            avg_outlier_score_outliers = round(mean(glosh[hdb_name == "Outliers"]), 3),
            noise_in_both_runs = sum(noise_both), noise_in_both_runs_share = round(mean(noise_both), 3))
outliers_by_role <- bind_rows(outliers_by_role, all_row)
write_out(outliers_by_role, file.path(tables_dir, "compare_outliers_by_role.csv"))

# ---------------------------------------------------------------------------
# 4. k-means Rim bigs who are not Pure rim bigs.
# ---------------------------------------------------------------------------
rim_not_pure <- d |>
  filter(km_name == "Rim bigs", hdb_name != "Pure rim bigs") |>
  transmute(player, team, mp, km_name = as.character(km_name), hdb_name = as.character(hdb_name),
            outlier_score_glosh = round(glosh, 4), membership_prob = round(hdb_prob, 4),
            dist_own_center = round(dist_own_center, 4)) |>
  arrange(hdb_name, desc(mp))
write_out(rim_not_pure, file.path(tables_dir, "compare_rim_bigs_not_pure_rim_bigs.csv"))

# ---------------------------------------------------------------------------
# 5. Do the methods agree on who is unusual? Spearman correlation between the
#    HDBSCAN outlier score and the distance to the player's own k-means center.
# ---------------------------------------------------------------------------
sp <- suppressWarnings(cor.test(d$glosh, d$dist_own_center, method = "spearman", exact = FALSE))
unusual <- data.frame(measure = "Spearman correlation: HDBSCAN outlier score (GLOSH) vs distance to own k-means center",
                      players = nrow(d), spearman_rho = round(unname(sp$estimate), 4), p_value = signif(sp$p.value, 3))
write_out(unusual, file.path(tables_dir, "compare_outlier_score_vs_kmeans_distance.csv"))

# ---------------------------------------------------------------------------
# 6. Figure: one stacked bar per k-means role, split across the HDBSCAN groups.
# ---------------------------------------------------------------------------
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"
group_cols <- c("Pure rim bigs" = "#f47230", "Main pool" = "#257de0", "Outliers" = "#c2c2c2")   # gray = noise
label_ink  <- c("Pure rim bigs" = "#ffffff", "Main pool" = "#ffffff", "Outliers" = ink)
role_n <- setNames(as.integer(rowSums(xt)), rownames(xt))
fig <- as.data.frame(xt) |>
  setNames(c("role", "group", "n")) |>
  group_by(role) |>
  mutate(share = n / sum(n)) |>
  ungroup() |>
  mutate(role_label = factor(sprintf("%s (n = %d)", role, role_n[as.character(role)]),
                             levels = rev(sprintf("%s (n = %d)", role_levels, role_n[role_levels]))),
         group = factor(group, levels = rev(group_levels)))
p <- ggplot(fig, aes(share, role_label, fill = group)) +
  geom_col(width = 0.65, colour = "white", linewidth = 0.6) +
  geom_text(aes(label = ifelse(n >= 3, n, ""), colour = group), position = position_stack(vjust = 0.5),
            size = 3.4, show.legend = FALSE) +
  scale_fill_manual(values = group_cols, breaks = group_levels, name = NULL) +
  scale_colour_manual(values = label_ink, guide = "none") +
  scale_x_continuous(labels = function(x) paste0(round(100 * x), "%"), expand = c(0, 0)) +
  labs(title = "HDBSCAN groups within each k-means role",
       subtitle = "279 players with 1,000+ minutes, 2025-26. Numbers inside the bars are player counts (shown when 3 or more).",
       x = "Share of the role's players", y = NULL) +
  theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        axis.text.y = element_text(colour = ink), axis.text.x = element_text(colour = ink_2),
        axis.title.x = element_text(colour = ink_2), legend.position = "top", legend.justification = "left",
        legend.text = element_text(colour = ink), panel.grid.major.y = element_blank(),
        panel.grid.major.x = element_line(colour = grid_col, linewidth = 0.3), panel.grid.minor = element_blank(),
        plot.margin = margin(10, 25, 10, 10),
        plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "compare_roles_by_hdbscan_group.png"), p, width = 10, height = 5, dpi = 150)

message("\nDone.")
print(crosstab, row.names = FALSE)
print(agreement, row.names = FALSE)
print(outliers_by_role, row.names = FALSE)
print(rim_not_pure, row.names = FALSE)
print(unusual, row.names = FALSE)
