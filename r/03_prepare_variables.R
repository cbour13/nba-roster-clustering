# 03_prepare_variables.R
# Phase 4: prepare the clustering variables
#
# Turns the 17 role variables of the 279 players with 1,000+ minutes into the
# weighted, standardized matrix that both clustering methods will use, runs
# PCA on it, applies the same fitted settings to players with 500-999 minutes,
# and computes regressed 3P%. Everything is fitted on the 279 players only.
# Every rule used here is logged in docs/decisions.md. No clustering here;
# that is Phase 5.
#
# Inputs
#   data/processed/players_2025_26.csv     279 players with 1,000+ minutes
#   data/interim/players_all_2025_26.csv   all 582 players
# Outputs
#   data/processed/weighted_matrix_2025_26.csv    279 x 17 weighted matrix
#   data/processed/pca_scores_2025_26.csv         PC1-PC3 for the 279
#   data/processed/weighted_matrix_500_999.csv    same settings, 500-999 minutes
#   data/processed/regressed_3p.csv               regressed 3P% for all 582
#   output/tables/*.csv and output/figures/*.png  settings, checks and figures
#
# No randomness is used, so no seed is set.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir, "data/processed")) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

players     <- read_csv("data/processed/players_2025_26.csv")
players_all <- read_csv("data/interim/players_all_2025_26.csv")

# ---------------------------------------------------------------------------
# The 17 role variables, their blocks and weights.
# Shares stored as 0-1 are multiplied by 100 before transforming, so every
# variable is transformed in 0-100 units (z-scores don't depend on units).
# ---------------------------------------------------------------------------
settings <- data.frame(
  variable = c("usg_percent", "ast_percent",
               "freq_pnr_handler", "freq_iso", "freq_spot_up", "freq_roll_man", "freq_cut",
               "x3p_ar", "percent_fga_from_x3_10_range", "percent_fga_from_x16_3p_range",
               "percent_fga_from_x0_3_range", "percent_dunks_of_fga", "f_tr", "orb_percent", "drb_percent", "blk_percent",
               "stl_percent"),
  label = c("Usage %", "Assist %",
            "P&R ball handler freq.", "Isolation freq.", "Spot-up freq.", "P&R roll man freq.", "Cut freq.",
            "3PA rate", "3-10 ft share", "16 ft-3P share",
            "0-3 ft share", "Dunk share", "FT rate", "Off. rebound %", "Def. rebound %", "Block %",
            "Steal %"),
  block = c(rep("creation", 2), rep("play_type", 5), rep("shot_profile", 3), rep("interior", 6), "perimeter_defense"),
  unit_multiplier = c(1, 1, rep(100, 5), rep(100, 3), 100, 100, 1, 1, 1, 1, 1)
)
settings <- settings |>
  group_by(block) |>
  mutate(block_size = n()) |>
  ungroup() |>
  mutate(weight = ifelse(block == "perimeter_defense", 0.5, 1 / sqrt(block_size)),
         skew_before = NA_real_, transformed = NA, yj_lambda = NA_real_, skew_after = NA_real_,
         center = NA_real_, scale = NA_real_) |>
  as.data.frame()
vars <- settings$variable

if (anyNA(players[vars])) stop("Missing values in the role variables of the 279 players")

# Skewness: the moment coefficient, m3 / m2^1.5.
skewness <- function(x) {
  d <- x - mean(x)
  mean(d^3) / mean(d^2)^1.5
}

message("Phase 4: prepare the clustering variables")

# ---------------------------------------------------------------------------
# 1-2. Skewness, Yeo-Johnson for |skewness| > 1, then z-scores (fitted on 279).
# ---------------------------------------------------------------------------
fits <- list()
transformed_values <- list()
for (i in seq_len(nrow(settings))) {
  v <- settings$variable[i]
  x <- players[[v]] * settings$unit_multiplier[i]
  settings$skew_before[i] <- skewness(x)
  settings$transformed[i] <- abs(settings$skew_before[i]) > 1
  if (settings$transformed[i]) {
    fits[[v]] <- bestNormalize::yeojohnson(x, standardize = FALSE)
    xt <- fits[[v]]$x.t
    settings$yj_lambda[i] <- fits[[v]]$lambda
  } else {
    xt <- x
    settings$yj_lambda[i] <- NA
  }
  settings$skew_after[i] <- skewness(xt)
  settings$center[i] <- mean(xt)
  settings$scale[i] <- sd(xt)
  transformed_values[[v]] <- xt
}

# Applies the fitted settings to any players: unit multiplier, Yeo-Johnson
# (fitted lambda), z-score (279-player mean and SD), then block weight.
prepare <- function(df) {
  out <- sapply(seq_len(nrow(settings)), function(i) {
    v <- settings$variable[i]
    x <- df[[v]] * settings$unit_multiplier[i]
    if (settings$transformed[i]) x <- predict(fits[[v]], newdata = x)
    (x - settings$center[i]) / settings$scale[i] * settings$weight[i]
  })
  out <- matrix(out, nrow = nrow(df), dimnames = list(NULL, vars))
  out
}

W <- prepare(players)
message(sprintf("  transformed: %s", paste(settings$variable[settings$transformed], collapse = ", ")))

# Histograms of the 17 role variables as stored, before any transform.
hist_data <- players |>
  select(all_of(vars)) |>
  pivot_longer(everything(), names_to = "variable", values_to = "value") |>
  left_join(settings |> select(variable, label, skew_before, transformed), by = "variable") |>
  mutate(panel = sprintf("%s\nskew %.2f%s", label, skew_before, ifelse(transformed, " · transformed", "")),
         panel = factor(panel, levels = unique(panel[match(vars, variable)])))
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"
p_hist <- ggplot(hist_data, aes(value)) +
  geom_histogram(bins = 30, fill = "#257de0", colour = "white", linewidth = 0.2) +
  facet_wrap(~ panel, scales = "free", ncol = 4) +
  labs(title = "Ten of the 17 role variables have absolute skewness above 1 and get a Yeo-Johnson transform",
       subtitle = "Values as stored, before any transform. 279 players with 1,000+ minutes, 2025-26.",
       x = NULL, y = "Players") +
  theme_minimal(base_size = 10) +
  theme(plot.title = element_text(colour = ink, face = "bold"),
        plot.subtitle = element_text(colour = ink_2),
        strip.text = element_text(colour = ink, hjust = 0),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        panel.grid.major = element_line(colour = grid_col, linewidth = 0.3), panel.grid.minor = element_blank(),
        plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "role_variable_histograms.png"), p_hist, width = 11, height = 11, dpi = 150)

# ---------------------------------------------------------------------------
# 3. Checks on the weighted matrix.
# ---------------------------------------------------------------------------
col_means <- colMeans(W)
block_var <- tapply(apply(W, 2, var), settings$block[match(colnames(W), settings$variable)], sum)
expected_block_var <- ifelse(names(block_var) == "perimeter_defense", 0.25, 1)

# ---------------------------------------------------------------------------
# 4. Correlations (Pearson, on the transformed variables; weighting doesn't
#    change correlations), heatmap, and pairs above 0.8.
# ---------------------------------------------------------------------------
R <- cor(W)
cor_table <- data.frame(variable = vars, round(R, 3), check.names = FALSE)
write_out(cor_table, file.path(tables_dir, "role_variable_correlations.csv"))
pairs <- which(upper.tri(R) & abs(R) > 0.8, arr.ind = TRUE)
cor_pairs <- data.frame(
  variable_1 = vars[pairs[, 1]], variable_2 = vars[pairs[, 2]], r = round(R[pairs], 3)
) |> arrange(desc(abs(r)))
write_out(cor_pairs, file.path(tables_dir, "correlation_pairs_above_0_8.csv"))

lab <- setNames(settings$label, vars)
heat <- as.data.frame(as.table(R)) |>
  setNames(c("v1", "v2", "r")) |>
  mutate(x = factor(lab[as.character(v1)], levels = lab), y = factor(lab[as.character(v2)], levels = rev(lab)),
         txt = ifelse(abs(r) >= 0.5 & v1 != v2, sprintf("%.2f", r), ""))
p_heat <- ggplot(heat, aes(x, y, fill = r)) +
  geom_tile(colour = "white", linewidth = 0.6) +
  geom_text(aes(label = txt), size = 2.6, colour = ink) +
  scale_fill_gradient2(low = "#257de0", mid = "#efefef", high = "#ec4647", midpoint = 0, limits = c(-1, 1),
                       name = "Pearson r") +
  labs(title = "Correlations among the 17 role variables",
       subtitle = "Pearson r on the transformed variables, 279 players. Labels show r of 0.5 or more, or -0.5 or less; full matrix in output/tables.",
       x = NULL, y = NULL) +
  coord_equal() +
  theme_minimal(base_size = 10) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        axis.text = element_text(colour = ink), axis.text.x = element_text(angle = 45, hjust = 1),
        legend.title = element_text(colour = ink_2), legend.text = element_text(colour = ink_2),
        panel.grid = element_blank(), plot.background = element_rect(fill = "white", colour = NA))
ggsave(file.path(figures_dir, "role_variable_correlations.png"), p_heat, width = 10, height = 9, dpi = 150)

# ---------------------------------------------------------------------------
# 5. PCA on the weighted matrix as it is (columns already have mean 0; no
#    rescaling). Components are left unnamed.
# ---------------------------------------------------------------------------
pca <- prcomp(W, center = FALSE, scale. = FALSE)
pc_var <- pca$sdev^2
variance <- data.frame(
  component = paste0("PC", seq_along(pc_var)), variance = round(pc_var, 4),
  share = round(pc_var / sum(pc_var), 4), cumulative_share = round(cumsum(pc_var) / sum(pc_var), 4)
)
write_out(variance, file.path(tables_dir, "pca_variance_explained.csv"))
loadings <- data.frame(variable = vars, label = settings$label, block = settings$block, round(pca$rotation, 4),
                       check.names = FALSE)
write_out(loadings, file.path(tables_dir, "pca_loadings.csv"))

weighted_out <- data.frame(player_id = players$player_id, player = players$player, W, check.names = FALSE)
write_out(weighted_out, "data/processed/weighted_matrix_2025_26.csv")
scores <- data.frame(player_id = players$player_id, player = players$player, team = players$team,
                     pc1 = pca$x[, 1], pc2 = pca$x[, 2], pc3 = pca$x[, 3])
write_out(scores, "data/processed/pca_scores_2025_26.csv")

# ---------------------------------------------------------------------------
# 6. Players with 500-999 minutes: same fitted transforms, z-score settings,
#    weights and PCA. Nothing is refitted.
# ---------------------------------------------------------------------------
mid <- players_all |> filter(mp >= 500, mp <= 999)
W_mid <- prepare(mid)
mid_scores <- W_mid %*% pca$rotation[, 1:3]
mid_out <- data.frame(player_id = mid$player_id, player = mid$player, mp = mid$mp, W_mid,
                      pc1 = mid_scores[, 1], pc2 = mid_scores[, 2], pc3 = mid_scores[, 3], check.names = FALSE)
write_out(mid_out, "data/processed/weighted_matrix_500_999.csv")

# ---------------------------------------------------------------------------
# 7. Regressed 3P%: league 3P% from all 582 players, 242 padded attempts.
# ---------------------------------------------------------------------------
pad <- 242
league_3p <- sum(players_all$x3p) / sum(players_all$x3pa)
regressed <- players_all |>
  transmute(player_id, player, mp, in_final_sample = mp >= 1000, x3p, x3pa,
            x3p_percent_raw = ifelse(x3pa > 0, x3p / x3pa, NA),
            regressed_3p = (x3p + pad * league_3p) / (x3pa + pad),
            league_3p = league_3p)
write_out(regressed, "data/processed/regressed_3p.csv")

# Three players with very different attempt counts, for the check.
ex <- regressed |> filter(x3pa > 0)
examples <- bind_rows(
  ex |> slice_max(x3pa, n = 1, with_ties = FALSE),
  ex |> slice_min(abs(x3pa - 100), n = 1, with_ties = FALSE),
  ex |> filter(x3pa <= 20) |> slice_max(abs(x3p_percent_raw - league_3p), n = 1, with_ties = FALSE)
)
write_out(examples, file.path(tables_dir, "regressed_3p_examples.csv"))

# ---------------------------------------------------------------------------
# 8. Settings and checks.
# ---------------------------------------------------------------------------
settings_out <- settings |>
  mutate(across(c(skew_before, skew_after, yj_lambda, center, scale, weight), ~ round(.x, 4)))
write_out(settings_out, file.path(tables_dir, "variable_settings_phase4.csv"))

checks <- data.frame(
  check = c("rows in weighted matrix", "missing values in weighted matrix",
            "largest absolute column mean", paste0("variance sum, ", names(block_var)),
            "rows in 500-999 matrix", "missing values in 500-999 matrix", "league 3P%"),
  result = c(nrow(W), sum(is.na(W)), format(signif(max(abs(col_means)), 3)), sprintf("%.6f", block_var),
             nrow(W_mid), sum(is.na(W_mid)), sprintf("%.4f", league_3p)),
  expected = c(279, 0, 0, expected_block_var, "", 0, "")
)
write_out(checks, file.path(tables_dir, "checks_phase4.csv"))

message("\nDone.")
print(checks, row.names = FALSE)
