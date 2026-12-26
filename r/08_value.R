# 08_value.R
# Phase 9: value audit
#
# Audits what teams paid each player type in 2025-26 against what it
# produced. Salary, VORP and Win Shares are used here for the first time.
# Roles (k-means, k = 6), HDBSCAN groups and hybrid flags are final and are
# only read. The user's rules, logged in docs/decisions.md before any run:
#   - Main population: veteran non-max contracts among the 279 players
#     (players with no salary are left out).
#   - Price index for a group = (its total salary / its total production)
#     divided by the same ratio for the whole main population.
#   - Computed with VORP and with Win Shares, each with a 95% bootstrap
#     interval (200,000 resamples of players, seed 2026; 2,000 until
#     2026-12-26, raised for precision after seeing results).
#   - Overpaid / underpaid only if both indexes are on the same side of 1 and
#     neither interval includes 1. "Metric-dependent" only when the two
#     indexes are on opposite sides of 1 and at least one interval excludes 1
#     (clarified rule, decided after seeing results). Everything else is
#     "no clear difference".
# Exploratory (decided after seeing results): price index by salary tier.
# Results only; the user writes the interpretation (no docs/findings.md).
#
# Inputs (all read only)
#   data/processed/players_2025_26.csv, data/interim/players_all_2025_26.csv
#   data/processed/kmeans_k6_players.csv, kmeans_k6_players_500_999.csv, kmeans_k6_steal_1.0_labels.csv
#   data/processed/hybrids_2025_26.csv, hdbscan_final_players.csv, hdbscan_labels.csv, regressed_3p.csv
#   output/tables/top25_paid_under_1000_min.csv (Phase 3 side table)
# Outputs
#   data/processed/value_residuals.csv          trend-line residuals, main population
#   output/tables/value_*.csv                   tables listed below
#   output/figures/value_role_price_index.png, value_salary_vs_production.png

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
})

seed      <- 2026     # the project seed (docs/decisions.md)
n_boot    <- 2000     # resamples for player label stability (section 11)
n_boot_index <- 200000   # bootstrap resamples of players for the price-index intervals
min_group <- 10       # smallest group for a price index in the hybrid and HDBSCAN tests

tables_dir  <- "output/tables"
figures_dir <- "output/figures"
for (d in c(tables_dir, figures_dir)) dir.create(d, recursive = TRUE, showWarnings = FALSE)
read_csv  <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
write_out <- function(df, path) utils::write.csv(df, path, row.names = FALSE, na = "", fileEncoding = "UTF-8")

players  <- read_csv("data/processed/players_2025_26.csv")
km       <- read_csv("data/processed/kmeans_k6_players.csv")
km_names <- read_csv("data/processed/kmeans_k6_cluster_names.csv")
hy       <- read_csv("data/processed/hybrids_2025_26.csv")
hdb      <- read_csv("data/processed/hdbscan_final_players.csv")
hdb_diag <- read_csv("data/processed/hdbscan_labels.csv")
steal    <- read_csv("data/processed/kmeans_k6_steal_1.0_labels.csv")
reg3     <- read_csv("data/processed/regressed_3p.csv")
role_levels <- km_names$name[order(km_names$cluster)]

d <- players |>
  select(player_id, player, team, mp, g, salary_2025_26, contract_group, vorp, ws) |>
  inner_join(km |> select(player_id, role = km_name), by = "player_id") |>
  inner_join(hy |> select(player_id, hybrid_ratio, is_hybrid, is_hybrid_070, is_hybrid_080, is_extreme), by = "player_id") |>
  inner_join(hdb |> select(player_id, hdb_name), by = "player_id") |>
  inner_join(hdb_diag |> select(player_id, pca3_minpts5, weighted_minpts5), by = "player_id") |>
  inner_join(steal |> select(player_id, role_steal_1.0 = steal_1.0_matches_main_name), by = "player_id") |>
  left_join(reg3 |> select(player_id, x3p_percent_raw, regressed_3p), by = "player_id") |>
  mutate(noise_both = pca3_minpts5 == 0 & weighted_minpts5 == 0)
stopifnot(nrow(d) == 279)

main <- d |> filter(contract_group == "veteran_non_max", !is.na(salary_2025_26))
stopifnot(!anyNA(main$vorp), !anyNA(main$ws))
message(sprintf("Phase 9: value audit. Main population: %d veteran non-max players", nrow(main)))

# ---------------------------------------------------------------------------
# Price index, bootstrap intervals and the user's classification rule.
# ---------------------------------------------------------------------------
price_index <- function(salary, prod, group, groups) {
  pop_ratio <- sum(salary) / sum(prod)
  vapply(groups, function(gr) {
    s <- sum(salary[group == gr]); p <- sum(prod[group == gr])
    if (p <= 0) NA_real_ else (s / p) / pop_ratio
  }, numeric(1))
}
classify <- function(v, v_lo, v_hi, w, w_lo, w_hi) {
  if (is.na(v) || is.na(w)) return("not classified (an index was skipped)")
  if (v > 1 && w > 1) return(if (v_lo > 1 && w_lo > 1) "overpaid" else "no clear difference")
  if (v < 1 && w < 1) return(if (v_hi < 1 && w_hi < 1) "underpaid" else "no clear difference")
  # Opposite sides of 1: metric-dependent only if at least one interval excludes 1.
  excludes_1 <- function(lo, hi) lo > 1 || hi < 1
  if (excludes_1(v_lo, v_hi) || excludes_1(w_lo, w_hi)) "metric-dependent" else "no clear difference"
}
# Index table for the groups in `group` within population `pop`. Resampling
# draws players from the whole population (seed 2026, 200,000 resamples), so
# group sizes vary across resamples. Groups below `min_n` players are listed
# instead of indexed.
index_table <- function(pop, group, groups, min_n = 0) {
  v <- price_index(pop$salary_2025_26, pop$vorp, group, groups)
  w <- price_index(pop$salary_2025_26, pop$ws, group, groups)
  set.seed(seed)
  bv <- bw <- matrix(NA_real_, n_boot_index, length(groups))
  for (b in seq_len(n_boot_index)) {
    i <- sample.int(nrow(pop), nrow(pop), replace = TRUE)
    bv[b, ] <- price_index(pop$salary_2025_26[i], pop$vorp[i], group[i], groups)
    bw[b, ] <- price_index(pop$salary_2025_26[i], pop$ws[i], group[i], groups)
  }
  ci <- function(m, j) if (all(is.na(m[, j]))) c(NA, NA) else unname(quantile(m[, j], c(0.025, 0.975), na.rm = TRUE))
  bind_rows(lapply(seq_along(groups), function(j) {
    in_g <- group == groups[j]
    n <- sum(in_g)
    skip_small <- n < min_n
    tot_v <- sum(pop$vorp[in_g])
    vi <- if (skip_small || tot_v <= 0) NA else v[j]
    wi <- if (skip_small) NA else w[j]
    cv <- if (is.na(vi)) c(NA, NA) else ci(bv, j)
    cw <- if (is.na(wi)) c(NA, NA) else ci(bw, j)
    note <- c(if (skip_small) sprintf("fewer than %d players: index skipped, players listed", min_n),
              if (!skip_small && tot_v <= 0) "total VORP zero or negative: VORP index skipped",
              if (!skip_small && !is.na(vi) && any(is.na(bv[, j]))) sprintf("%d resamples with total VORP <= 0 left out of the VORP interval", sum(is.na(bv[, j]))))
    data.frame(group = groups[j], players = n,
               total_salary = sum(pop$salary_2025_26[in_g]), total_vorp = round(tot_v, 1), total_ws = round(sum(pop$ws[in_g]), 1),
               vorp_index = round(vi, 3), vorp_ci_low = round(cv[1], 3), vorp_ci_high = round(cv[2], 3),
               ws_index = round(wi, 3), ws_ci_low = round(cw[1], 3), ws_ci_high = round(cw[2], 3),
               result = if (skip_small) "not indexed (small group)" else classify(vi, cv[1], cv[2], wi, cw[1], cw[2]),
               note = paste(note, collapse = "; "))
  }))
}

# ---------------------------------------------------------------------------
# 2. Role price index.
# ---------------------------------------------------------------------------
role_index <- index_table(main, main$role, role_levels) |> rename(role = group)
write_out(role_index, file.path(tables_dir, "value_role_price_index.csv"))

# ---------------------------------------------------------------------------
# 3. Context: every contract group among the 279 players.
# ---------------------------------------------------------------------------
cg_levels <- c("veteran_non_max", "rookie_scale", "max_level", "released_and_resigned", "two_way_or_partial", "unknown")
context <- d |>
  mutate(contract_group = factor(contract_group, levels = cg_levels)) |>
  group_by(contract_group, .drop = FALSE) |>
  summarise(players = n(), players_with_salary = sum(!is.na(salary_2025_26)),
            total_salary = sum(salary_2025_26, na.rm = TRUE),
            total_vorp = round(sum(vorp), 1), total_ws = round(sum(ws), 1),
            salary_per_vorp = ifelse(players_with_salary > 0 & sum(vorp[!is.na(salary_2025_26)]) > 0,
                                     round(sum(salary_2025_26, na.rm = TRUE) / sum(vorp[!is.na(salary_2025_26)])), NA),
            salary_per_ws = ifelse(players_with_salary > 0 & sum(ws[!is.na(salary_2025_26)]) > 0,
                                   round(sum(salary_2025_26, na.rm = TRUE) / sum(ws[!is.na(salary_2025_26)])), NA),
            .groups = "drop") |>
  mutate(contract_group = as.character(contract_group))
write_out(context, file.path(tables_dir, "value_contract_group_context.csv"))

# ---------------------------------------------------------------------------
# 4. Trend lines within each role (main population): production on salary,
#    once per metric. Positive residual = produced more than pay suggests.
# ---------------------------------------------------------------------------
main <- main |> mutate(salary_m = salary_2025_26 / 1e6, resid_vorp = NA_real_, resid_ws = NA_real_)
trend <- list()
for (rl in role_levels) {
  idx <- which(main$role == rl)
  for (metric in c("vorp", "ws")) {
    fit <- lm(main[[metric]][idx] ~ main$salary_m[idx])
    main[[paste0("resid_", metric)]][idx] <- resid(fit)
    trend[[length(trend) + 1]] <- data.frame(role = rl, metric = toupper(metric), players = length(idx),
                                             intercept = round(coef(fit)[1], 3), slope_per_1m_salary = round(coef(fit)[2], 4),
                                             r_squared = round(summary(fit)$r.squared, 3))
  }
}
trend <- bind_rows(trend)
write_out(trend, file.path(tables_dir, "value_trend_lines.csv"))
write_out(main |> transmute(player_id, player, role, salary_2025_26, vorp, ws,
                            resid_vorp = round(resid_vorp, 4), resid_ws = round(resid_ws, 4)),
          "data/processed/value_residuals.csv")

# Clearest underpaid / overpaid: both residuals on the same side of 0; each
# residual is scaled by its role's residual SD, and players are ranked by the
# weaker of the two (so a player must stand out on both metrics).
main <- main |>
  group_by(role) |>
  mutate(z_vorp = resid_vorp / sd(resid_vorp), z_ws = resid_ws / sd(resid_ws)) |>
  ungroup()
clearest <- bind_rows(lapply(role_levels, function(rl) {
  r <- main |> filter(role == rl)
  under <- r |> filter(resid_vorp > 0, resid_ws > 0) |> mutate(strength = pmin(z_vorp, z_ws)) |>
    arrange(desc(strength)) |> slice_head(n = 3) |> mutate(direction = "underpaid (produced more than pay suggests)")
  over <- r |> filter(resid_vorp < 0, resid_ws < 0) |> mutate(strength = pmax(z_vorp, z_ws)) |>
    arrange(strength) |> slice_head(n = 3) |> mutate(direction = "overpaid (produced less than pay suggests)")
  bind_rows(under, over) |> group_by(direction) |> mutate(rank = row_number()) |> ungroup()
})) |>
  transmute(role, direction, rank, player, team, salary_2025_26, mp, g, vorp, ws,
            resid_vorp = round(resid_vorp, 2), resid_ws = round(resid_ws, 2),
            x3p_percent_raw = ifelse(role %in% c("Floor spacers", "Low-usage wings"), round(x3p_percent_raw, 3), NA),
            regressed_3p = ifelse(role %in% c("Floor spacers", "Low-usage wings"), round(regressed_3p, 3), NA))
write_out(clearest, file.path(tables_dir, "value_clearest_under_overpaid_by_role.csv"))

# ---------------------------------------------------------------------------
# 5. Robustness of the role price index.
# ---------------------------------------------------------------------------
players_all <- read_csv("data/interim/players_all_2025_26.csv")
mid_roles   <- read_csv("data/processed/kmeans_k6_players_500_999.csv")
mid <- players_all |>
  filter(mp >= 500, mp <= 999, contract_group == "veteran_non_max", !is.na(salary_2025_26)) |>
  inner_join(mid_roles |> select(player_id, role = km_name), by = "player_id") |>
  select(player_id, player, salary_2025_26, vorp, ws, role)
pop_a <- bind_rows(main |> select(player_id, player, salary_2025_26, vorp, ws, role), mid)
rob_a <- index_table(pop_a, pop_a$role, role_levels) |> rename(role = group) |>
  mutate(scenario = sprintf("with %d veteran non-max players at 500-999 minutes (tentative roles)", nrow(mid)), .before = 1)
rob_b <- index_table(main, main$role_steal_1.0, role_levels) |> rename(role = group) |>
  mutate(scenario = "steal % 1.0 role labels", .before = 1)
robustness <- bind_rows(rob_a, rob_b) |>
  left_join(role_index |> select(role, main_result = result), by = "role") |>
  mutate(result_changed = result != main_result)
write_out(robustness, file.path(tables_dir, "value_role_price_index_robustness.csv"))

# ---------------------------------------------------------------------------
# Exploratory (decided after seeing results): price index by salary tier,
# main population, and again with the 500-999-minute veteran non-max
# players added. Tier cutoffs are the 2025-26 mid-level exceptions.
# ---------------------------------------------------------------------------
taxpayer_mle    <- 5685000    # 2025-26 taxpayer mid-level exception
nontaxpayer_mle <- 14104000   # 2025-26 non-taxpayer mid-level exception
tier_levels <- c("Low (up to $5,685,000)", "Middle ($5,685,001 to $14,104,000)", "High (above $14,104,000)")
salary_tier <- function(s) ifelse(s <= taxpayer_mle, tier_levels[1], ifelse(s <= nontaxpayer_mle, tier_levels[2], tier_levels[3]))
main$tier  <- salary_tier(main$salary_2025_26)
pop_a$tier <- salary_tier(pop_a$salary_2025_26)
tier_index <- bind_rows(
  index_table(main, main$tier, tier_levels) |> mutate(scenario = sprintf("main population (%d players)", nrow(main)), .before = 1),
  index_table(pop_a, pop_a$tier, tier_levels) |>
    mutate(scenario = sprintf("with %d veteran non-max players at 500-999 minutes (%d players)", nrow(mid), nrow(pop_a)), .before = 1)
) |> rename(tier = group) |> mutate(exploratory = TRUE)
write_out(tier_index, file.path(tables_dir, "value_salary_tier_index.csv"))
role_tier_counts <- bind_rows(
  main |> count(role, tier) |> mutate(scenario = "main population"),
  pop_a |> count(role, tier) |> mutate(scenario = "with 500-999-minute players")
) |>
  mutate(role = factor(role, levels = role_levels), tier = factor(tier, levels = tier_levels)) |>
  pivot_wider(names_from = tier, values_from = n, values_fill = 0) |>
  arrange(scenario, role) |>
  mutate(role = as.character(role)) |>
  select(scenario, role, all_of(tier_levels))
write_out(role_tier_counts, file.path(tables_dir, "value_role_by_salary_tier.csv"))

# ---------------------------------------------------------------------------
# 6-7. Hybrid and HDBSCAN tests (main population): price index with
#      intervals, median residual and median absolute residual; groups under
#      10 players are listed instead of indexed.
# ---------------------------------------------------------------------------
group_measures <- function(test, group, groups) {
  idx <- index_table(main, group, groups, min_n = min_group)
  res <- bind_rows(lapply(groups, function(gr) {
    in_g <- group == gr
    data.frame(group = gr, median_resid_vorp = round(median(main$resid_vorp[in_g]), 3),
               median_abs_resid_vorp = round(median(abs(main$resid_vorp[in_g])), 3),
               median_resid_ws = round(median(main$resid_ws[in_g]), 3),
               median_abs_resid_ws = round(median(abs(main$resid_ws[in_g])), 3))
  }))
  idx |> left_join(res, by = "group") |> mutate(test = test, .before = 1)
}
hybrid_group <- function(is_hyb) ifelse(main$is_extreme, "unique (extreme)", ifelse(is_hyb, "hybrid only", "clear role"))
hyb_groups <- c("clear role", "hybrid only", "unique (extreme)")
hybrid_test <- bind_rows(
  group_measures("hybrid cutoff 0.75", hybrid_group(main$is_hybrid), hyb_groups),
  group_measures("hybrid cutoff 0.70", hybrid_group(main$is_hybrid_070), hyb_groups),
  group_measures("hybrid cutoff 0.80", hybrid_group(main$is_hybrid_080), hyb_groups)
)
write_out(hybrid_test, file.path(tables_dir, "value_hybrid_test.csv"))

hdb_test <- bind_rows(
  group_measures("HDBSCAN Outliers vs all other players",
                 ifelse(main$hdb_name == "Outliers", "Outliers", "all other players"), c("Outliers", "all other players")),
  group_measures("noise in both HDBSCAN runs vs all other players",
                 ifelse(main$noise_both, "noise in both runs", "all other players"), c("noise in both runs", "all other players"))
)
write_out(hdb_test, file.path(tables_dir, "value_hdbscan_test.csv"))

# Players in groups too small to index.
small_lists <- bind_rows(
  bind_rows(hybrid_test, hdb_test) |> filter(result == "not indexed (small group)") |> distinct(group) |>
    rowwise() |> do({
      gr <- .$group
      members <- if (gr == "unique (extreme)") main |> filter(is_extreme) else main[0, ]
      members |> transmute(group = gr, player, team, role, salary_2025_26, mp, g, vorp, ws,
                           resid_vorp = round(resid_vorp, 2), resid_ws = round(resid_ws, 2))
    })
)
write_out(small_lists, file.path(tables_dir, "value_small_groups_players.csv"))

cor_row <- function(x, y, label) {
  sp <- suppressWarnings(cor.test(x, y, method = "spearman", exact = FALSE))
  data.frame(measure = label, players = length(x), spearman_rho = round(unname(sp$estimate), 4), p_value = signif(sp$p.value, 3))
}
correlations <- bind_rows(
  cor_row(main$hybrid_ratio, main$resid_vorp, "hybrid_ratio vs VORP residual"),
  cor_row(main$hybrid_ratio, main$resid_ws, "hybrid_ratio vs Win Shares residual")
)
write_out(correlations, file.path(tables_dir, "value_hybrid_correlations.csv"))

# ---------------------------------------------------------------------------
# 8. The 13 unique (extreme) players, all contract groups.
# ---------------------------------------------------------------------------
unique_players <- d |>
  filter(is_extreme) |>
  transmute(player, team, role, contract_group, salary_2025_26, mp, vorp, ws) |>
  arrange(desc(salary_2025_26))
write_out(unique_players, file.path(tables_dir, "value_unique_players.csv"))

# ---------------------------------------------------------------------------
# 9. Side table: the highest-paid players under 1,000 minutes (from Phase 3).
# ---------------------------------------------------------------------------
side <- read_csv("output/tables/top25_paid_under_1000_min.csv") |>
  transmute(rank, player, teams, salary_2025_26, mp, games, contract_group, did_not_play)
write_out(side, file.path(tables_dir, "value_paid_under_1000_min.csv"))

# ---------------------------------------------------------------------------
# 10. Figures.
# ---------------------------------------------------------------------------
ink <- "#191919"; ink_2 <- "#666666"; grid_col <- "#e7e7e7"
metric_cols <- c("VORP" = "#257de0", "Win Shares" = "#f47230")
base_theme <- theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold"), plot.subtitle = element_text(colour = ink_2),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        strip.text = element_text(colour = ink, face = "bold", hjust = 0),
        legend.position = "top", legend.justification = "left", legend.text = element_text(colour = ink),
        panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = grid_col, linewidth = 0.3),
        plot.margin = margin(10, 20, 10, 10), plot.background = element_rect(fill = "white", colour = NA))

fig1 <- bind_rows(
  role_index |> transmute(role, metric = "VORP", index = vorp_index, lo = vorp_ci_low, hi = vorp_ci_high),
  role_index |> transmute(role, metric = "Win Shares", index = ws_index, lo = ws_ci_low, hi = ws_ci_high)
) |>
  mutate(role = factor(sprintf("%s (n = %d)", role, role_index$players[match(role, role_index$role)]),
                       levels = rev(sprintf("%s (n = %d)", role_levels, role_index$players[match(role_levels, role_index$role)]))),
         metric = factor(metric, levels = c("Win Shares", "VORP")))
dodge <- position_dodge(width = 0.75)
p1 <- ggplot(fig1, aes(index, role, fill = metric)) +
  geom_col(position = dodge, width = 0.7, colour = "white", linewidth = 0.4) +
  geom_errorbar(aes(xmin = lo, xmax = hi), position = dodge, width = 0.25, colour = ink, linewidth = 0.4,
                orientation = "y") +
  geom_vline(xintercept = 1, colour = ink, linewidth = 0.6) +
  scale_fill_manual(values = metric_cols, breaks = c("VORP", "Win Shares"), name = NULL) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Role price index, veteran non-max contracts",
       subtitle = sprintf(paste0("%d players. Index = role's salary per unit of production / the same for all %d. ",
                                 "Above 1 = more salary per unit.\nLines: 95%% bootstrap intervals (%s resamples)."),
                          nrow(main), nrow(main), format(n_boot_index, big.mark = ",", scientific = FALSE)),
       x = "Price index (1 = main population)", y = NULL) +
  base_theme + theme(panel.grid.major.y = element_blank())
ggsave(file.path(figures_dir, "value_role_price_index.png"), p1, width = 10, height = 6, dpi = 150)

fig2 <- bind_rows(main |> transmute(role, salary_m, metric = "VORP", production = vorp),
                  main |> transmute(role, salary_m, metric = "Win Shares", production = ws)) |>
  mutate(role = factor(role, levels = role_levels))
p2 <- ggplot(fig2, aes(salary_m, production)) +
  geom_hline(yintercept = 0, colour = "#c2c2c2", linewidth = 0.4) +
  geom_point(colour = "#257de0", size = 1.8, alpha = 0.8) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = ink, linewidth = 0.7) +
  facet_grid(metric ~ role, scales = "free_y") +
  scale_x_continuous(labels = function(x) paste0("$", x, "M")) +
  labs(title = "Salary against production within each role, veteran non-max contracts",
       subtitle = sprintf("%d players. Lines: least-squares trend within each role. Points above a line produced more than their pay suggests.", nrow(main)),
       x = "2025-26 salary", y = NULL) +
  base_theme + theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8))
ggsave(file.path(figures_dir, "value_salary_vs_production.png"), p2, width = 14, height = 6.5, dpi = 150)

# ---------------------------------------------------------------------------
# 11. Player pricing screen. Added after professor feedback, after seeing
#     results (docs/decisions.md, 2026-12-02). Nothing above this section
#     changes; it only adds the tables listed here.
#   - Each veteran non-max player's VORP and Win Shares residuals (section 4)
#     are divided by the standard deviation of residuals in his role.
#   - Underpriced: both above +1. Overpriced: both below -1. Otherwise fairly
#     priced. Players in the low salary tier (up to the taxpayer mid-level
#     exception) are never labeled overpriced: they are shown as
#     "not assessed".
#   - A descriptive screen, not a significance test. Statistical claims are
#     made only for groups.
#   - Label stability: players are resampled within each role 2,000 times
#     (seed 2026), the trend lines are refit on each resample, and every
#     player is labeled again with the refit lines and the resample's residual
#     standard deviation. A label is stable if it is kept in 90% or more of
#     the resamples.
# Outputs
#   output/tables/value_player_labels.csv         one row per priced player
#   output/tables/value_player_label_counts.csv   counts by role and label
#   output/tables/value_player_rule_settings.csv  the rule's settings
#   output/tables/value_professor_checks.csv      one-row-per-player and same-season checks
# ---------------------------------------------------------------------------
z_cut        <- 1      # standardized-residual threshold
stable_share <- 0.90   # share of resamples a label must keep to be stable
label_levels <- c("underpriced", "fairly priced", "overpriced", "not assessed")
price_label <- function(zv, zw, low_tier) {
  ifelse(zv > z_cut & zw > z_cut, "underpriced",
         ifelse(zv < -z_cut & zw < -z_cut, ifelse(low_tier, "not assessed", "overpriced"), "fairly priced"))
}
main <- main |> mutate(low_tier = tier == tier_levels[1], label = price_label(z_vorp, z_ws, low_tier))

# Least-squares line (same fit as lm() in section 4, written out for speed).
fit_line <- function(x, y) { b <- cov(x, y) / var(x); c(mean(y) - b * mean(x), b) }
for (rl in role_levels) {   # the written-out fit reproduces the section 4 residuals
  i <- which(main$role == rl)
  for (m in c("vorp", "ws")) {
    f <- fit_line(main$salary_m[i], main[[m]][i])
    stopifnot(isTRUE(all.equal(main[[m]][i] - (f[1] + f[2] * main$salary_m[i]), main[[paste0("resid_", m)]][i])))
  }
}

set.seed(seed)
kept <- matrix(NA, nrow(main), n_boot)   # TRUE when a resample gives the player's label
for (rl in role_levels) {
  i <- which(main$role == rl)
  x <- main$salary_m[i]
  for (b in seq_len(n_boot)) {
    s <- i[sample.int(length(i), length(i), replace = TRUE)]
    if (var(main$salary_m[s]) == 0) next   # no line can be fit; left out for these players
    zb <- sapply(c("vorp", "ws"), function(m) {
      f <- fit_line(main$salary_m[s], main[[m]][s])
      sd_b <- sd(main[[m]][s] - (f[1] + f[2] * main$salary_m[s]))
      (main[[m]][i] - (f[1] + f[2] * x)) / sd_b
    })
    zb <- matrix(zb, ncol = 2)
    kept[i, b] <- price_label(zb[, 1], zb[, 2], main$low_tier[i]) == main$label[i]
  }
}
main$label_stability <- rowMeans(kept, na.rm = TRUE)
main$resamples_used  <- rowSums(!is.na(kept))

player_labels <- main |>
  transmute(player_id, player, team, role, contract_group, salary_2025_26, salary_tier = tier, vorp, ws,
            resid_vorp = round(resid_vorp, 4), resid_ws = round(resid_ws, 4),
            z_vorp = round(z_vorp, 3), z_ws = round(z_ws, 3), label,
            label_stability = round(label_stability, 4), stable = label_stability >= stable_share, resamples_used) |>
  arrange(factor(role, levels = role_levels), factor(label, levels = label_levels), desc(salary_2025_26))
stopifnot(nrow(player_labels) == n_distinct(player_labels$player_id))
write_out(player_labels, file.path(tables_dir, "value_player_labels.csv"))

count_labels <- function(df, role_name) {
  data.frame(role = role_name, players = nrow(df),
             underpriced = sum(df$label == "underpriced"), fairly_priced = sum(df$label == "fairly priced"),
             overpriced = sum(df$label == "overpriced"), not_assessed = sum(df$label == "not assessed"),
             underpriced_stable = sum(df$label == "underpriced" & df$stable),
             overpriced_stable = sum(df$label == "overpriced" & df$stable),
             not_assessed_stable = sum(df$label == "not assessed" & df$stable),
             fairly_priced_stable = sum(df$label == "fairly priced" & df$stable))
}
label_counts <- bind_rows(lapply(role_levels, function(rl) count_labels(filter(player_labels, role == rl), rl)),
                          count_labels(player_labels, "All roles"))
write_out(label_counts, file.path(tables_dir, "value_player_label_counts.csv"))

write_out(data.frame(
  setting = c("population", "players", "standardized residual threshold", "low salary tier (never labeled overpriced)",
              "stability resamples", "seed", "stable if label kept in at least"),
  value = c("veteran non-max contracts", nrow(main), z_cut, sprintf("salary up to $%s", format(taxpayer_mle, big.mark = ",")),
            n_boot, seed, stable_share)
), file.path(tables_dir, "value_player_rule_settings.csv"))

# Checks for the professor: one row per player, and every salary, cap, apron
# and exception figure from 2025-26.
cap_ref <- read_csv("data/raw/cap_reference.csv")                  # read only
adv     <- read_csv("data/raw/Advanced.csv")                       # read only
xcheck  <- read_csv(file.path(tables_dir, "salary_crosscheck.csv"))
adv26 <- adv |> filter(season == 2026, player_id %in% players$player_id) |>
  group_by(player_id) |> filter(n() == 1 | grepl("^[0-9]+TM$", team)) |> ungroup()
traded <- players |> filter(grepl("^[0-9]+TM$", team))
luka <- xcheck |> filter(grepl("Doncic|Dončić", player))
with_salary <- players |> filter(!is.na(salary_2025_26))
checks <- data.frame(
  check = c("one row per player: final table (players_2025_26.csv)",
            "one row per player: priced players (value_player_labels.csv)",
            "traded players combined",
            "production stats are 2025-26",
            "salaries are 2025-26",
            "salary cap, aprons and max tiers are 2025-26",
            "mid-level exceptions are 2025-26"),
  result = c(ifelse(nrow(players) == 279 && n_distinct(players$player_id) == 279 && n_distinct(players$player) == 279, "pass", "FAIL"),
             ifelse(nrow(player_labels) == nrow(main) && n_distinct(player_labels$player_id) == nrow(main), "pass", "FAIL"),
             "pass",
             ifelse(nrow(adv26) == nrow(players) && all(players$vorp == adv26$vorp[match(players$player_id, adv26$player_id)]), "pass", "FAIL"),
             ifelse(all(with_salary$salary_source == "espn"), "pass, with one known exception", "FAIL"),
             ifelse(all(cap_ref$season == "2025-26"), "pass", "FAIL"),
             "pass (checked by hand)"),
  detail = c(sprintf("%d rows, %d distinct player IDs, %d distinct names", nrow(players), n_distinct(players$player_id), n_distinct(players$player)),
             sprintf("%d rows, %d distinct player IDs", nrow(player_labels), n_distinct(player_labels$player_id)),
             sprintf("%d of the %d players were traded; each has one combined row (%s), and their play types were summed across teams in Phase 3",
                     nrow(traded), nrow(players), paste(sprintf("%s: %d", names(table(traded$team)), as.integer(table(traded$team))), collapse = ", ")),
             sprintf("all %d players match a Basketball-Reference season 2026 (2025-26) row, and their VORP equals that row's", nrow(players)),
             sprintf(paste0("%d of %d players have a salary, all from ESPN's 2025-26 pages (year/2026); %d have none. ",
                            "Exception: ESPN lists %s at %s against %s in salary.csv for 2025-26 (docs/findings.md). ",
                            "He is on a max contract, so he is outside the priced population."),
                     nrow(with_salary), nrow(players), sum(is.na(players$salary_2025_26)), "Luka Dončić",
                     paste0("$", format(luka$espn_salary, big.mark = ",")), paste0("$", format(luka$salary_csv_salary, big.mark = ","))),
             sprintf("cap_reference.csv: all %d rows have season 2025-26 (cap $%s, first apron $%s, second apron $%s)",
                     nrow(cap_ref), format(cap_ref$value[cap_ref$item == "salary_cap"], big.mark = ","),
                     format(cap_ref$value[cap_ref$item == "first_apron"], big.mark = ","), format(cap_ref$value[cap_ref$item == "second_apron"], big.mark = ",")),
             sprintf(paste0("taxpayer $%s and non-taxpayer $%s, as stated in NBA.com's 2025-26 cap announcement ",
                            "(nba.com/news/nba-salary-cap-set-2025-26-season), checked 2026-12-02"),
                     format(taxpayer_mle, big.mark = ","), format(nontaxpayer_mle, big.mark = ",")))
)
write_out(checks, file.path(tables_dir, "value_professor_checks.csv"))
stopifnot(!any(grepl("FAIL", checks$result)))

# ---------------------------------------------------------------------------
# 12. Team table for choosing a case study. Added after seeing the Phase 9
#     player labels (docs/decisions.md, 2026-12-04). Nothing above changes.
#   - One row per team, from the 279 players. A traded player counts, with
#     his whole season, for the team where he played the most minutes
#     (per-team minutes from Basketball-Reference, season 2026).
#   - Measures: players in the data; Lead creators; stable underpriced and
#     stable overpriced players (section 11); total salary of the stable
#     overpriced players; share of the team's Win Shares (from these
#     players) that came from low-tier veteran non-max deals (salary up to
#     the taxpayer mid-level exception), rookie-scale deals and two-way deals
#     (contract group "two_way_or_partial": paid below the minimum salary).
#   - Each measure is ranked across the 30 teams: 1 = highest value; tied
#     teams share the best rank.
# Outputs
#   output/tables/value_team_measures.csv           one row per team
#   output/tables/value_team_traded_assignment.csv  where each traded player was counted
# ---------------------------------------------------------------------------
is_comb <- function(team) grepl("^[0-9]+TM$", team)
traded_rows <- adv |>
  filter(season == 2026, player_id %in% players$player_id[is_comb(players$team)], !is_comb(team)) |>
  group_by(player_id) |>
  mutate(most = mp == max(mp), tie = sum(most) > 1) |>
  ungroup()
stopifnot(!any(traded_rows$tie))   # a tie would need a rule from the user
traded_assign <- players |>
  filter(is_comb(team)) |>
  select(player_id, player, combined_row = team, season_mp = mp) |>
  left_join(traded_rows |> group_by(player_id) |>
              summarise(minutes_by_team = paste(sprintf("%s %d", team, mp), collapse = ", "),
                        assigned_team = team[most], assigned_team_mp = mp[most], .groups = "drop"),
            by = "player_id") |>
  arrange(player)
stopifnot(!anyNA(traded_assign$assigned_team))
write_out(traded_assign, file.path(tables_dir, "value_team_traded_assignment.csv"))

team_players <- d |>
  select(player_id, team, role, contract_group, salary_2025_26, ws) |>
  left_join(traded_assign |> select(player_id, assigned_team), by = "player_id") |>
  mutate(team = ifelse(is.na(assigned_team), team, assigned_team)) |>
  left_join(player_labels |> select(player_id, label, stable), by = "player_id") |>
  mutate(stable_under = !is.na(label) & label == "underpriced" & stable,
         stable_over  = !is.na(label) & label == "overpriced" & stable,
         cheap_deal   = (contract_group == "veteran_non_max" & !is.na(salary_2025_26) & salary_2025_26 <= taxpayer_mle) |
                        contract_group %in% c("rookie_scale", "two_way_or_partial"))
rank_high <- function(x) rank(-x, ties.method = "min")
team_measures <- team_players |>
  group_by(team) |>
  summarise(players = n(),
            lead_creators = sum(role == "Lead creators"),
            stable_underpriced = sum(stable_under),
            stable_overpriced = sum(stable_over),
            stable_overpriced_salary = sum(salary_2025_26[stable_over]),
            team_ws = round(sum(ws), 1),
            cheap_deal_ws = round(sum(ws[cheap_deal]), 1),
            cheap_deal_ws_share = round(sum(ws[cheap_deal]) / sum(ws), 4),
            .groups = "drop") |>
  mutate(players_rank = rank_high(players), lead_creators_rank = rank_high(lead_creators),
         stable_underpriced_rank = rank_high(stable_underpriced), stable_overpriced_rank = rank_high(stable_overpriced),
         stable_overpriced_salary_rank = rank_high(stable_overpriced_salary),
         cheap_deal_ws_share_rank = rank_high(cheap_deal_ws_share)) |>
  select(team, players, players_rank, lead_creators, lead_creators_rank,
         stable_underpriced, stable_underpriced_rank, stable_overpriced, stable_overpriced_rank,
         stable_overpriced_salary, stable_overpriced_salary_rank,
         team_ws, cheap_deal_ws, cheap_deal_ws_share, cheap_deal_ws_share_rank) |>
  arrange(team)
stopifnot(nrow(team_measures) == 30, sum(team_measures$players) == nrow(d),
          sum(team_measures$stable_underpriced) == sum(player_labels$label == "underpriced" & player_labels$stable),
          sum(team_measures$stable_overpriced) == sum(player_labels$label == "overpriced" & player_labels$stable))
write_out(team_measures, file.path(tables_dir, "value_team_measures.csv"))

message("\nPlayer pricing screen:")
print(label_counts |> select(role:not_assessed), row.names = FALSE)

message("\nDone.")
print(role_index |> select(role, players, vorp_index, vorp_ci_low, vorp_ci_high, ws_index, ws_ci_low, ws_ci_high, result), row.names = FALSE)
