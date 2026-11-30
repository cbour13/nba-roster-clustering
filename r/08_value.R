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
#     interval (2,000 resamples of players, seed 2026).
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
n_boot    <- 2000     # bootstrap resamples of players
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
# draws players from the whole population (seed 2026, 2,000 resamples), so
# group sizes vary across resamples. Groups below `min_n` players are listed
# instead of indexed.
index_table <- function(pop, group, groups, min_n = 0) {
  v <- price_index(pop$salary_2025_26, pop$vorp, group, groups)
  w <- price_index(pop$salary_2025_26, pop$ws, group, groups)
  set.seed(seed)
  bv <- bw <- matrix(NA_real_, n_boot, length(groups))
  for (b in seq_len(n_boot)) {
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
                                 "Above 1 = more salary per unit.\nLines: 95%% bootstrap intervals (2,000 resamples)."),
                          nrow(main), nrow(main)),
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

message("\nDone.")
print(role_index |> select(role, players, vorp_index, vorp_ci_low, vorp_ci_high, ws_index, ws_ci_low, ws_ci_high, result), row.names = FALSE)
