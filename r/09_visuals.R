# 09_visuals.R
# Phase 10: final charts for the report and slides
#
# Builds the final charts from saved outputs only; no analysis changes.
# Everything is saved to output/figures/final as 300-dpi PNG on a white
# background, plus one rotating 3D GIF for slides.
#
# Colors: one Okabe-Ito color per k-means role, the same in every chart.
# HDBSCAN: Pure rim bigs use the Rim bigs color (all 14 are k-means Rim
# bigs), Main pool is Okabe-Ito black, and gray is used for Outliers only.
# The role-to-color table is logged in docs/decisions.md.
#
# The 3D GIF: rgl can't render on this machine (no OpenGL snapshot support
# without XQuartz), so the frames are built in R instead: each frame rotates
# the PC1-PC3 scores, projects them to 2D, draws them with ggplot (far points
# first), and gifski joins the frames into a looping GIF.
#
# Inputs (all read only): data/processed/*.csv and output/tables/*.csv from
# Phases 4-9. Outputs: output/figures/final/*.png and *.gif.

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(ggplot2)
  library(patchwork)
})

seed    <- 2026     # the project seed (docs/decisions.md); used by ggrepel and rpart
out_dir <- "output/figures/final"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
read_csv <- function(path) utils::read.csv(path, check.names = FALSE, fileEncoding = "UTF-8", stringsAsFactors = FALSE)
save_png <- function(p, file, width, height) {
  ggsave(file.path(out_dir, file), p, width = width, height = height, dpi = 300, device = ragg::agg_png, bg = "white")
}

# ---------------------------------------------------------------------------
# 1. Colors.
# ---------------------------------------------------------------------------
role_names  <- read_csv("data/processed/kmeans_k6_cluster_names.csv")
role_levels <- role_names$name[order(role_names$cluster)]
role_cols <- c("Secondary guards"   = "#56B4E9",   # Okabe-Ito sky blue
               "Versatile forwards" = "#009E73",   # Okabe-Ito bluish green
               "Lead creators"      = "#D55E00",   # Okabe-Ito vermillion
               "Rim bigs"           = "#CC79A7",   # Okabe-Ito reddish purple
               "Floor spacers"      = "#E69F00",   # Okabe-Ito orange
               "Low-usage wings"    = "#0072B2")   # Okabe-Ito blue
stopifnot(setequal(names(role_cols), role_levels))
hdb_levels <- c("Pure rim bigs", "Main pool", "Outliers")
hdb_cols <- c("Pure rim bigs" = role_cols[["Rim bigs"]],   # all 14 are k-means Rim bigs
              "Main pool"     = "#000000",                 # Okabe-Ito black
              "Outliers"      = "#9E9E9E")                 # gray: HDBSCAN Outliers only

ink <- "#191919"; ink_2 <- "#555555"; grid_col <- "#E7E7E7"
base_theme <- theme_minimal(base_size = 11) +
  theme(plot.title = element_text(colour = ink, face = "bold", size = 14),
        plot.subtitle = element_text(colour = ink_2, size = 10),
        plot.caption = element_text(colour = ink_2, size = 8.5, hjust = 0),
        axis.text = element_text(colour = ink_2), axis.title = element_text(colour = ink_2),
        strip.text = element_text(colour = ink, face = "bold", hjust = 0),
        legend.text = element_text(colour = ink), legend.title = element_text(colour = ink_2),
        panel.grid.minor = element_blank(), panel.grid.major = element_line(colour = grid_col, linewidth = 0.3),
        plot.margin = margin(12, 18, 12, 12), plot.background = element_rect(fill = "white", colour = NA))

# Data used by several charts.
players  <- read_csv("data/processed/players_2025_26.csv")
pcs      <- read_csv("data/processed/pca_scores_2025_26.csv")
km       <- read_csv("data/processed/kmeans_k6_players.csv")
hdb      <- read_csv("data/processed/hdbscan_final_players.csv")
hy       <- read_csv("data/processed/hybrids_2025_26.csv")
pc_var   <- read_csv("output/tables/pca_variance_explained.csv")
pts <- pcs |>
  select(player_id, player, pc1, pc2, pc3) |>
  inner_join(km |> select(player_id, role = km_name), by = "player_id") |>
  inner_join(hdb |> select(player_id, hdb_name), by = "player_id") |>
  inner_join(hy |> select(player_id, is_hybrid, is_extreme), by = "player_id") |>
  mutate(role = factor(role, levels = role_levels), hdb_name = factor(hdb_name, levels = hdb_levels),
         marker = factor(case_when(is_extreme & is_hybrid ~ "Unique and hybrid", is_extreme ~ "Unique (extreme)",
                                   is_hybrid ~ "Hybrid (ratio above 0.75)", TRUE ~ "Clear role"),
                         levels = c("Clear role", "Hybrid (ratio above 0.75)", "Unique (extreme)", "Unique and hybrid")))
stopifnot(nrow(pts) == 279)

# ---------------------------------------------------------------------------
# 2. Choosing k.
# ---------------------------------------------------------------------------
diag <- read_csv("output/tables/kmeans_diagnostics.csv")
panel_levels <- c("Within-cluster sum of squares", "Average silhouette", "Lowest cluster Jaccard (bootstrap)")
k_data <- diag |>
  transmute(k, `Within-cluster sum of squares` = tot_withinss, `Average silhouette` = avg_silhouette,
            `Lowest cluster Jaccard (bootstrap)` = lowest_jaccard) |>
  pivot_longer(-k, names_to = "panel", values_to = "value") |>
  mutate(panel = factor(panel, levels = panel_levels), chosen = k == 6)
jac_ref <- data.frame(panel = factor(panel_levels[3], levels = panel_levels), y = c(0.75, 0.6),
                      label = c("0.75: stable", "0.60: unstable below"))
p_k <- ggplot(k_data, aes(k, value)) +
  geom_vline(xintercept = 6, colour = ink, linewidth = 0.5, linetype = "dashed") +
  geom_hline(data = jac_ref, aes(yintercept = y), colour = ink_2, linewidth = 0.4, linetype = "dotted") +
  geom_text(data = jac_ref, aes(x = 10, y = y, label = label), colour = ink_2, size = 3, hjust = 1, vjust = -0.5) +
  geom_line(colour = ink, linewidth = 0.7) +
  geom_point(aes(size = chosen, fill = chosen), shape = 21, colour = ink, stroke = 0.6, show.legend = FALSE) +
  geom_text(data = k_data |> filter(chosen, panel == panel_levels[1]), aes(label = "k = 6"),
            colour = ink, size = 3.6, fontface = "bold", hjust = -0.25, vjust = -0.6) +
  scale_size_manual(values = c(`FALSE` = 2, `TRUE` = 3.8)) +
  scale_fill_manual(values = c(`FALSE` = "white", `TRUE` = ink)) +
  scale_x_continuous(breaks = 2:10) +
  facet_wrap(~ panel, scales = "free_y", ncol = 3) +
  labs(title = "Six is the largest k with no unstable cluster",
       subtitle = "K-means on 279 players, k = 2 to 10 (100 random starts per k, seed 2026). Lowest cluster Jaccard from 100 bootstrap resamples.",
       x = "Number of clusters (k)", y = NULL) +
  base_theme
save_png(p_k, "01_choosing_k.png", 13, 4.8)

# ---------------------------------------------------------------------------
# 3. Role profiles: average z-scores (before block weights) on the 17 role
#    variables. Blue below average, red above, gray at zero; values in cells.
# ---------------------------------------------------------------------------
settings <- read_csv("output/tables/variable_settings_phase4.csv")
block_labels <- c(creation = "Creation", play_type = "Play type", shot_profile = "Shot profile",
                  interior = "Interior", perimeter_defense = "Defense")
prof <- read_csv("output/tables/kmeans_profile_k6.csv")
heat <- prof |>
  select(cluster_name, starts_with("z_")) |>
  pivot_longer(-cluster_name, names_to = "var", values_to = "z") |>
  mutate(var = sub("^z_", "", var),
         label = settings$label[match(var, settings$variable)],
         block = factor(block_labels[settings$block[match(var, settings$variable)]], levels = block_labels),
         label = factor(label, levels = settings$label),
         role = factor(cluster_name, levels = rev(role_levels)),
         z1 = round(z, 1),
         z_label = ifelse(z1 == 0, "0.0", sprintf("%+.1f", z1)),          # no "-0.0"
         txt_col = ifelse(abs(z) > 1.2, "white", ink))                   # white text on the darkest cells
zlim <- ceiling(max(abs(heat$z)) * 10) / 10
chips <- data.frame(role = factor(role_levels, levels = rev(role_levels)), block = factor(" ", levels = c(" ", block_labels)),
                    label = factor("Role", levels = c("Role", settings$label)))
heat <- heat |> mutate(block = factor(as.character(block), levels = c(" ", block_labels)),
                       label = factor(as.character(label), levels = c("Role", settings$label)))
p_prof <- ggplot(heat, aes(label, role)) +
  geom_tile(aes(fill = z), colour = "white", linewidth = 0.8) +
  geom_text(aes(label = z_label, colour = I(txt_col)), size = 3) +
  geom_point(data = chips, aes(colour = role), shape = 15, size = 7, inherit.aes = TRUE, show.legend = FALSE) +
  scale_fill_gradient2(low = "#2166AC", mid = "#EBEBEB", high = "#B2182B", midpoint = 0, limits = c(-zlim, zlim),
                       name = "Average z-score") +
  scale_colour_manual(values = role_cols, guide = "none") +
  facet_grid(. ~ block, scales = "free_x", space = "free_x") +
  labs(title = "Each role is defined by how its players create, shoot and finish",
       subtitle = "Average z-score of each k-means role on the 17 role variables (before block weights). 279 players with 1,000+ minutes, 2025-26.",
       x = NULL, y = NULL) +
  base_theme +
  theme(axis.text.x = element_text(angle = 40, hjust = 1, colour = ink), axis.text.y = element_text(colour = ink, size = 11),
        panel.grid = element_blank(), legend.position = "right", strip.text = element_text(hjust = 0.5))
save_png(p_prof, "02_role_profiles.png", 15, 6.2)

# ---------------------------------------------------------------------------
# 4. 2D cluster maps: PC1 against PC2, k-means roles (left) and HDBSCAN
#    groups (right). Hulls are trimmed to the 90% of each group's players
#    closest to its center (in the map); Outliers, as noise, get no hull.
# ---------------------------------------------------------------------------
label_names <- c("Nikola Jokić" = "Jokić", "Giannis Antetokounmpo" = "Giannis", "Victor Wembanyama" = "Wembanyama",
                 "Kevin Durant" = "Durant", "Tyrese Maxey" = "Maxey", "Jalen Brunson" = "Brunson",
                 "Derrick White" = "Derrick White", "Desmond Bane" = "Bane", "LaMelo Ball" = "LaMelo Ball",
                 "Rudy Gobert" = "Gobert", "Neemias Queta" = "Queta", "Donovan Clingan" = "Clingan",
                 "Mikal Bridges" = "Mikal Bridges", "Toumani Camara" = "Camara", "OG Anunoby" = "Anunoby",
                 "Donte DiVincenzo" = "DiVincenzo", "Kon Knueppel" = "Knueppel", "Isaiah Joe" = "Isaiah Joe",
                 "Amen Thompson" = "Amen Thompson", "Bam Adebayo" = "Adebayo", "Alperen Şengün" = "Şengün")
stopifnot(all(names(label_names) %in% pts$player))
pts$short <- unname(label_names[pts$player])

trimmed_hull <- function(df, keep = 0.9) {
  bind_rows(lapply(split(df, df$grp, drop = TRUE), function(g) {
    d <- sqrt((g$pc1 - mean(g$pc1))^2 + (g$pc2 - mean(g$pc2))^2)
    core <- g[order(d)[seq_len(ceiling(keep * nrow(g)))], ]
    core[chull(core$pc1, core$pc2), c("grp", "pc1", "pc2")]
  }))
}
xlim <- range(pts$pc1) + c(-0.15, 0.15); ylim <- range(pts$pc2) + c(-0.15, 0.15)
marker_shapes <- c("Clear role" = 21, "Hybrid (ratio above 0.75)" = 21, "Unique (extreme)" = 24, "Unique and hybrid" = 24)
map_panel <- function(group_col, cols, hull_groups, panel_title, legend_title) {
  df <- pts |> mutate(grp = factor(.data[[group_col]], levels = names(cols)),
                      fill_key = ifelse(is_hybrid, "hollow", as.character(grp)))
  hulls <- trimmed_hull(df |> filter(grp %in% hull_groups))
  centers <- df |> filter(grp %in% hull_groups) |> group_by(grp) |>
    group_modify(function(g, key) {
      d <- sqrt((g$pc1 - mean(g$pc1))^2 + (g$pc2 - mean(g$pc2))^2)
      core <- g[order(d)[seq_len(ceiling(0.9 * nrow(g)))], ]
      data.frame(pc1 = mean(core$pc1), pc2 = mean(core$pc2))
    }) |> ungroup()
  hulls$hull_alpha <- ifelse(hulls$grp == "Main pool", 0.04, 0.13)   # Main pool shading kept faint, so it isn't read as gray
  # Group names (bold, at the center of each group's core) and player names in
  # one repel layer, so neither covers the other. Group names get no leader line.
  labs_df <- bind_rows(
    df |> filter(!is.na(short)) |>
      transmute(pc1, pc2, text = short, face = "plain", txt_size = 2.7, seg_alpha = 1, pt_size = 2.1),
    centers |> transmute(pc1, pc2, text = as.character(grp), face = "bold", txt_size = 3.7, seg_alpha = 0, pt_size = 0)
  )
  ggplot(df, aes(pc1, pc2)) +
    geom_hline(yintercept = 0, colour = grid_col, linewidth = 0.4) +
    geom_vline(xintercept = 0, colour = grid_col, linewidth = 0.4) +
    geom_polygon(data = hulls, aes(group = grp, fill = grp, colour = grp, alpha = I(hull_alpha)), linewidth = 0.5,
                 show.legend = FALSE) +
    geom_point(aes(colour = grp, fill = fill_key, shape = marker), size = 2.1, stroke = 0.75) +
    ggrepel::geom_label_repel(data = labs_df, aes(label = text, fontface = face, size = I(txt_size),
                                                  segment.alpha = I(seg_alpha), point.size = I(pt_size)),
                              colour = ink, fill = scales::alpha("white", 0.88), linewidth = 0,
                              label.padding = unit(0.12, "lines"), box.padding = 0.4, point.padding = 0.2,
                              min.segment.length = 0, segment.colour = ink_2, segment.size = 0.3,
                              max.overlaps = Inf, seed = seed) +
    scale_colour_manual(values = cols, name = legend_title, drop = FALSE) +
    scale_fill_manual(values = c(cols, hollow = "white"), breaks = names(cols), guide = "none") +
    scale_shape_manual(values = marker_shapes, name = "Player",
                       guide = guide_legend(override.aes = list(fill = c(ink, "white", ink, "white"), colour = ink,
                                                                size = 2.6))) +
    guides(colour = guide_legend(override.aes = list(shape = 21, fill = unname(cols), size = 3), order = 1)) +
    coord_cartesian(xlim = xlim, ylim = ylim) +
    labs(subtitle = panel_title, x = "On-ball creation (PC1)", y = "Perimeter spacing (PC2)") +
    base_theme + theme(plot.subtitle = element_text(colour = ink, face = "bold", size = 12))
}
p_left  <- map_panel("role", role_cols, role_levels, "K-means roles (k = 6)", "K-means role")
p_right <- map_panel("hdb_name", hdb_cols, c("Pure rim bigs", "Main pool"),
                     "HDBSCAN groups (PCA input, minPts = 5); Outliers in gray, no hull", "HDBSCAN group")
p_maps <- (p_left | p_right) +
  plot_layout(guides = "collect") +
  plot_annotation(
    title = "K-means draws six roles; HDBSCAN finds one mass, a rim-big core and outliers",
    subtitle = sprintf("279 players with 1,000+ minutes, 2025-26. PC1 and PC2 explain %.1f%% of the variance in the weighted role variables.",
                       100 * pc_var$cumulative_share[2]),
    caption = "Shaded areas: convex hull around the 90% of each group's players closest to its center. Hollow markers: hybrids (ratio above 0.75); triangles: the 13 unique players.",
    theme = base_theme) &
  theme(legend.position = "bottom", legend.box = "vertical", legend.justification = "left")
save_png(p_maps, "03_cluster_maps.png", 17, 9.5)

# ---------------------------------------------------------------------------
# 5. Rotating 3D GIF (slides): PC1-PC3 colored by k-means role, PC3 flipped
#    so higher means more steals. Frames built in R (see header) and joined
#    with gifski: 100 frames at 10 per second = one 360-degree turn in 10 s.
# ---------------------------------------------------------------------------
n_frames <- 100; fps <- 10; elevation <- 20 * pi / 180
role_shapes <- c("Secondary guards" = 21, "Versatile forwards" = 22, "Lead creators" = 24,
                 "Rim bigs" = 23, "Floor spacers" = 25, "Low-usage wings" = 21)
xyz <- pts |> transmute(player, role, x = pc1, z = pc2, y = -pc3)   # y: steal activity (PC3 flipped)
gif_labels <- c("Derrick White", "Amen Thompson", "Nikola Jokić", "Rudy Gobert", "Donte DiVincenzo", "Mikal Bridges")
gif_short  <- c("Derrick White", "Amen Thompson", "Jokić", "Gobert", "DiVincenzo", "Mikal Bridges")
axes3d <- data.frame(name = c("On-ball creation (PC1)", "Perimeter spacing (PC2)", "Steal activity (PC3)"),
                     x = c(max(xyz$x) * 1.15, 0, 0), z = c(0, max(xyz$z) * 1.15, 0), y = c(0, 0, max(xyz$y) * 1.25))
project <- function(x, y, z, theta) {
  xr <- x * cos(theta) - z * sin(theta)
  zr <- x * sin(theta) + z * cos(theta)
  data.frame(sx = xr, sy = y * cos(elevation) - zr * sin(elevation), depth = y * sin(elevation) + zr * cos(elevation))
}
# Fixed plot limits that fit every frame of the turn (points and axis ends).
all_proj <- bind_rows(lapply(seq_len(n_frames), function(f) {
  th <- 2 * pi * (f - 1) / n_frames
  rbind(project(xyz$x, xyz$y, xyz$z, th), project(axes3d$x, axes3d$y, axes3d$z, th))
}))
x_span <- diff(range(all_proj$sx)); y_span <- diff(range(all_proj$sy))
xlim3 <- range(all_proj$sx) + c(-0.28, 0.28) * x_span   # room for the axis titles
ylim3 <- range(all_proj$sy) + c(-0.06, 0.10) * y_span
frame_w <- 6.4                                                  # inches; 150 dpi -> 960 px wide
frame_h <- round(frame_w * diff(ylim3) / diff(xlim3) + 1.7, 2)  # plot area plus title, legend and caption
frame_px <- c(960, 2 * round(frame_h * 150 / 2))
frame_dir <- file.path(tempdir(), "nba_roles_3d_frames")
unlink(frame_dir, recursive = TRUE); dir.create(frame_dir)
frame_files <- character(n_frames)
for (f in seq_len(n_frames)) {
  theta <- 2 * pi * (f - 1) / n_frames                    # 0 to 356.4 degrees: seamless loop
  pp <- cbind(xyz, project(xyz$x, xyz$y, xyz$z, theta)) |> arrange(desc(depth))   # far points first
  ap <- cbind(axes3d, project(axes3d$x, axes3d$y, axes3d$z, theta)) |>
    mutate(hj = ifelse(sx >= 0, 0, 1), lx = sx + ifelse(sx >= 0, 0.08, -0.08))   # titles extend outward
  # Player labels pushed outward from the center of the cloud, so they spread apart.
  lp <- pp |> filter(player %in% gif_labels) |>
    mutate(short = gif_short[match(player, gif_labels)],
           r = pmax(sqrt(sx^2 + sy^2), 1e-6), lx = sx + 0.45 * sx / r, ly = sy + 0.45 * sy / r)
  g <- ggplot() +
    geom_segment(data = ap, aes(x = 0, y = 0, xend = sx, yend = sy), colour = ink_2, linewidth = 0.4,
                 arrow = arrow(length = unit(0.12, "cm"))) +
    geom_text(data = ap, aes(lx, sy, label = name, hjust = hj), colour = ink_2, size = 3.2) +
    geom_point(data = pp, aes(sx, sy, fill = role, shape = role, size = depth), colour = "white", stroke = 0.3) +
    geom_segment(data = lp, aes(x = sx, y = sy, xend = lx, yend = ly), colour = ink_2, linewidth = 0.3) +
    geom_label(data = lp, aes(lx, ly, label = short), size = 3, colour = ink, fill = scales::alpha("white", 0.9),
               linewidth = 0, label.padding = unit(0.1, "lines")) +
    scale_fill_manual(values = role_cols, name = NULL, drop = FALSE) +
    scale_shape_manual(values = role_shapes, name = NULL, drop = FALSE) +
    scale_size_continuous(range = c(3.2, 1.8), guide = "none") +   # nearer points slightly larger
    coord_fixed(xlim = xlim3, ylim = ylim3, clip = "off") +
    labs(title = "2025-26 player roles in three dimensions",
         caption = sprintf("The three axes explain %.1f%% of the variance. PC3 is flipped so higher means more steals.",
                           100 * pc_var$cumulative_share[3])) +
    theme_void(base_size = 11) +
    theme(plot.title = element_text(colour = ink, face = "bold", hjust = 0.5),
          plot.caption = element_text(colour = ink_2, hjust = 0.5, size = 9),
          legend.position = "bottom", legend.text = element_text(colour = ink, size = 8.5),
          plot.background = element_rect(fill = "white", colour = NA), plot.margin = margin(8, 8, 8, 8)) +
    guides(fill = guide_legend(nrow = 2, override.aes = list(size = 3.4, colour = "white")),
           shape = guide_legend(nrow = 2))
  frame_files[f] <- file.path(frame_dir, sprintf("frame_%03d.png", f))
  ragg::agg_png(frame_files[f], width = frame_px[1], height = frame_px[2], res = 150, background = "white")
  print(g)
  invisible(dev.off())
}
gif_file <- file.path(out_dir, "04_roles_3d_rotation.gif")
invisible(gifski::gifski(frame_files, gif_file, width = frame_px[1], height = frame_px[2], delay = 1 / fps,
                         loop = TRUE, progress = FALSE))
unlink(frame_dir, recursive = TRUE)

# ---------------------------------------------------------------------------
# 5b. The same rotating 3D GIF drawn with rgl (saved as a separate file; the
#     GIF above is kept). Needs an rgl build with OpenGL and a running X11
#     server (on macOS, XQuartz). Same colors, shapes, labels, flipped PC3,
#     caption and 10-second loop. rgl draws the 3D scene; the title, legend and
#     caption are drawn once and stacked around every frame with magick.
#     If rgl can't open a window, this step is skipped with a message.
# ---------------------------------------------------------------------------
rgl_gif_file <- file.path(out_dir, "04b_roles_3d_rotation_rgl.gif")
make_rgl_gif <- function() {
  options(rgl.useNULL = FALSE)
  scene_w <- 960; scene_h <- 560
  rgl::open3d(windowRect = c(0, 0, scene_w, scene_h))
  if (rgl::rgl.useNULL()) {
    rgl::close3d()
    stop("rgl could not open a window (no X11 display or no OpenGL in this rgl build)")
  }
  on.exit(rgl::close3d(), add = TRUE)
  x <- pts$pc1; y <- -pts$pc3; z <- pts$pc2      # y is up: steal activity (PC3 flipped)
  rgl::bg3d("white")
  rgl::pch3d(x, y, z, pch = unname(role_shapes[as.character(pts$role)]), bg = unname(role_cols[as.character(pts$role)]),
             color = "white", cex = 0.13, lwd = 1)
  ax <- c(max(x) * 1.15, max(y) * 1.25, max(z) * 1.15)
  for (k in 1:3) {
    end <- c(0, 0, 0); end[k] <- ax[k]
    rgl::arrow3d(c(0, 0, 0), end, type = "lines", col = ink_2, s = 0.08)
  }
  rgl::text3d(c(ax[1] * 1.08, 0, 0), c(0, ax[2] * 1.08, 0), c(0, 0, ax[3] * 1.08),
              c("On-ball creation (PC1)", "Steal activity (PC3)", "Perimeter spacing (PC2)"),
              col = ink_2, cex = 0.9, depth_test = "always")
  lab <- pts |> filter(player %in% gif_labels)
  rgl::text3d(lab$pc1, -lab$pc3 + 0.3, lab$pc2, gif_short[match(lab$player, gif_labels)],
              col = ink, cex = 0.9, depth_test = "always")
  rgl::aspect3d("iso")

  rgl_dir <- file.path(tempdir(), "nba_roles_3d_rgl_frames")
  unlink(rgl_dir, recursive = TRUE); dir.create(rgl_dir)
  on.exit(unlink(rgl_dir, recursive = TRUE), add = TRUE)
  header_png <- file.path(rgl_dir, "header.png"); footer_png <- file.path(rgl_dir, "footer.png")
  ragg::agg_png(header_png, width = scene_w, height = 70, res = 150, background = "white")
  par(mar = c(0, 0, 0, 0)); plot.new()
  text(0.5, 0.4, "2025-26 player roles in three dimensions", font = 2, cex = 1.15, col = ink)
  invisible(dev.off())
  ragg::agg_png(footer_png, width = scene_w, height = 120, res = 150, background = "white")
  par(mar = c(0, 0, 0, 0)); plot.new()
  legend("top", legend = role_levels, pch = unname(role_shapes[role_levels]), pt.bg = unname(role_cols[role_levels]),
         col = "white", pt.cex = 1.6, ncol = 3, bty = "n", cex = 0.8, text.col = ink, x.intersp = 1.1,
         text.width = max(strwidth(role_levels, cex = 0.8)) * 1.12)   # even columns, no crowding
  text(0.5, 0.1, sprintf("The three axes explain %.1f%% of the variance. PC3 is flipped so higher means more steals.",
                         100 * pc_var$cumulative_share[3]), cex = 0.72, col = ink_2)
  invisible(dev.off())
  header <- magick::image_read(header_png); footer <- magick::image_read(footer_png)

  files <- character(n_frames)
  for (f in seq_len(n_frames)) {
    rgl::view3d(theta = 360 * (f - 1) / n_frames, phi = 20, fov = 20, zoom = 0.55)   # 0 to 356.4 degrees: seamless loop
    scene_png <- file.path(rgl_dir, "scene.png")
    rgl::snapshot3d(scene_png, webshot = FALSE)
    scene <- magick::image_scale(magick::image_read(scene_png), sprintf("%dx%d!", scene_w, scene_h))
    files[f] <- file.path(rgl_dir, sprintf("frame_%03d.png", f))
    magick::image_write(magick::image_append(c(header, scene, footer), stack = TRUE), files[f], format = "png")
  }
  size <- magick::image_info(magick::image_read(files[1]))
  invisible(gifski::gifski(files, rgl_gif_file, width = size$width, height = size$height, delay = 1 / fps,
                           loop = TRUE, progress = FALSE))
  message("  rgl GIF saved: ", rgl_gif_file)
}
tryCatch(make_rgl_gif(), error = function(e) message("  rgl GIF skipped: ", conditionMessage(e)))

# ---------------------------------------------------------------------------
# 6. Method comparison: roles against HDBSCAN groups, counts and row %.
# ---------------------------------------------------------------------------
xt <- read_csv("output/tables/compare_crosstab.csv") |> filter(role != "All players")
cmp <- bind_rows(lapply(hdb_levels, function(g) {
  data.frame(role = xt$role, players = xt$players, group = g, n = xt[[paste0(g, " (n)")]], pct = xt[[paste0(g, " (row %)")]])
})) |>
  mutate(role_lab = factor(sprintf("%s (n = %d)", role, players), levels = rev(sprintf("%s (n = %d)", xt$role, xt$players))),
         group = factor(group, levels = hdb_levels), label = sprintf("%d\n%.1f%%", n, pct))
cmp_chips <- data.frame(role_lab = levels(cmp$role_lab), role = rev(xt$role), group = "Role")
cmp_lv <- c("Role", hdb_levels)
p_cmp <- ggplot(cmp, aes(factor(group, levels = cmp_lv), role_lab)) +
  geom_tile(aes(fill = pct), colour = "white", linewidth = 1) +
  geom_text(aes(label = label, colour = pct > 55), size = 3.6, lineheight = 0.9, show.legend = FALSE) +
  geom_point(data = cmp_chips, aes(x = factor(group, levels = cmp_lv), y = role_lab, colour = role),
             shape = 15, size = 8, show.legend = FALSE) +
  scale_fill_gradient(low = "#EEF4FB", high = "#08306B", limits = c(0, 100), name = "Share of role (%)") +
  scale_colour_manual(values = c(`FALSE` = ink, `TRUE` = "white", role_cols)) +
  scale_x_discrete(limits = cmp_lv, labels = c("Role" = "", setNames(hdb_levels, hdb_levels)), position = "top") +
  labs(title = "Five of six roles sit inside HDBSCAN's Main pool",
       subtitle = "Players by k-means role and HDBSCAN group: count and share of the role (row %). 279 players.",
       x = NULL, y = NULL) +
  base_theme +
  theme(panel.grid = element_blank(), axis.text = element_text(colour = ink, size = 11))
save_png(p_cmp, "05_method_comparison.png", 9.5, 6)

# ---------------------------------------------------------------------------
# 7. Value charts. Price index bars: filled = VORP, outlined = Win Shares,
#    with 95% bootstrap intervals and a line at 1; the result under the
#    user's rule is printed at the right.
# ---------------------------------------------------------------------------
price_chart <- function(tab, group_col, cols, title, subtitle) {
  tab <- tab |> mutate(grp = .data[[group_col]], i = rev(seq_len(n())))
  bars <- bind_rows(
    tab |> transmute(grp, i, metric = "VORP", y = i + 0.19, index = vorp_index, lo = vorp_ci_low, hi = vorp_ci_high),
    tab |> transmute(grp, i, metric = "Win Shares", y = i - 0.19, index = ws_index, lo = ws_ci_low, hi = ws_ci_high)
  ) |> mutate(col = unname(cols[as.character(grp)]))
  x_max <- max(bars$hi, na.rm = TRUE) * 1.04
  top <- bars |> filter(i == max(i))
  ggplot(bars) +
    geom_rect(data = bars |> filter(metric == "VORP"), aes(xmin = 0, xmax = index, ymin = y - 0.16, ymax = y + 0.16),
              fill = bars$col[bars$metric == "VORP"], colour = bars$col[bars$metric == "VORP"], linewidth = 0.6) +
    geom_rect(data = bars |> filter(metric == "Win Shares"), aes(xmin = 0, xmax = index, ymin = y - 0.16, ymax = y + 0.16),
              fill = "white", colour = bars$col[bars$metric == "Win Shares"], linewidth = 0.9) +
    geom_errorbar(aes(y = y, xmin = lo, xmax = hi), orientation = "y", width = 0.14, colour = ink, linewidth = 0.45) +
    geom_vline(xintercept = 1, colour = ink, linewidth = 0.7) +
    geom_text(data = top, aes(x = hi, y = y, label = metric), hjust = -0.15, size = 3.2, colour = ink_2) +
    geom_text(data = tab, aes(x = x_max * 1.02, y = i, label = result), hjust = 0, size = 3.5, colour = ink,
              fontface = "italic") +
    scale_y_continuous(breaks = tab$i, labels = sprintf("%s (n = %d)", tab$grp, tab$players), expand = expansion(add = 0.5)) +
    scale_x_continuous(breaks = seq(0, ceiling(x_max * 2) / 2, 0.5), expand = expansion(mult = c(0, 0.02))) +
    coord_cartesian(xlim = c(0, x_max * 1.35), clip = "off") +
    labs(title = title, subtitle = subtitle, x = "Price index (1 = the population's salary per unit of production)", y = NULL) +
    base_theme + theme(panel.grid.major.y = element_blank(), axis.text.y = element_text(colour = ink, size = 11))
}
role_idx <- read_csv("output/tables/value_role_price_index.csv")
p_val <- price_chart(role_idx, "role", role_cols, "Only Rim bigs came out underpaid in 2025-26, and only narrowly",
                     paste0("Veteran non-max contracts, 166 players. Filled bars: VORP; outlined bars: Win Shares; lines: 95% bootstrap intervals.\n",
                            "Right: result under the rule (over- or underpaid only if both indexes are on the same side of 1 and neither interval includes 1)."))
save_png(p_val, "06_role_price_index.png", 12, 6.8)

tier_idx <- read_csv("output/tables/value_salary_tier_index.csv") |>
  filter(grepl("^main population", scenario)) |>
  mutate(tier = c("Low (up to $5.685M)", "Middle ($5.685M to $14.104M)", "High (above $14.104M)")[match(tier, unique(tier))])
tier_cols <- setNames(rep("#000000", 3), tier_idx$tier)
p_tier <- price_chart(tier_idx, "tier", tier_cols, "Production was cheapest on small veteran contracts",
                      paste0("Exploratory: salary tiers were added after seeing the role results. Veteran non-max contracts, 166 players;\n",
                             "tier cutoffs are the 2025-26 taxpayer and non-taxpayer mid-level exceptions. Filled: VORP; outlined: Win Shares; lines: 95% intervals."))
save_png(p_tier, "07_salary_tier_price_index.png", 12, 4.8)

res <- read_csv("data/processed/value_residuals.csv")
sc <- bind_rows(res |> transmute(role, salary_m = salary_2025_26 / 1e6, metric = "VORP", production = vorp),
                res |> transmute(role, salary_m = salary_2025_26 / 1e6, metric = "Win Shares", production = ws)) |>
  mutate(role = factor(role, levels = role_levels))
p_sc <- ggplot(sc, aes(salary_m, production)) +
  geom_hline(yintercept = 0, colour = "#C8C8C8", linewidth = 0.4) +
  geom_point(aes(fill = role), shape = 21, colour = "white", size = 2.3, stroke = 0.3, show.legend = FALSE) +
  geom_smooth(method = "lm", formula = y ~ x, se = FALSE, colour = ink, linewidth = 0.7) +
  facet_grid(metric ~ role, scales = "free_y") +
  scale_fill_manual(values = role_cols) +
  scale_x_continuous(labels = function(x) paste0("$", x, "M")) +
  labs(title = "Salary against production within each role, 2025-26",
       subtitle = "Veteran non-max contracts, 166 players. Lines: least-squares trend within each role. Points above a line produced more than their pay suggests.",
       x = "2025-26 salary", y = NULL) +
  base_theme + theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 8))
save_png(p_sc, "08_salary_vs_production.png", 15, 6.8)

# ---------------------------------------------------------------------------
# 8. Decision tree: the depth-4 tree from Phase 5 (refitted with the same data,
#    settings and seed; checked against Phase 5's rules), in the role colors.
# ---------------------------------------------------------------------------
tree_vars <- c(usage_pct = "usg_percent", assist_pct = "ast_percent", pnr_handler_freq = "freq_pnr_handler",
               iso_freq = "freq_iso", spot_up_freq = "freq_spot_up", roll_man_freq = "freq_roll_man",
               cut_freq = "freq_cut", three_pa_rate = "x3p_ar", share_3_10ft = "percent_fga_from_x3_10_range",
               share_16ft_3p = "percent_fga_from_x16_3p_range", share_0_3ft = "percent_fga_from_x0_3_range",
               dunk_share = "percent_dunks_of_fga", ft_rate = "f_tr", orb_pct = "orb_percent",
               drb_pct = "drb_percent", blk_pct = "blk_percent", stl_pct = "stl_percent")
tp <- players[match(km$player_id, players$player_id), ]
tree_data <- setNames(tp[unname(tree_vars)], names(tree_vars))
tree_data$cluster <- factor(km$km_cluster, levels = 1:6)
set.seed(seed)
tree <- rpart::rpart(cluster ~ ., data = tree_data, method = "class", control = rpart::rpart.control(maxdepth = 4))
phase5_rules <- read_csv("output/tables/kmeans_k6_tree_rules.csv")
rr <- rpart.plot::rpart.rules(tree, cover = TRUE, nn = TRUE, roundint = FALSE)
new_rules <- apply(rr[, -c(1, 2, ncol(rr)), drop = FALSE], 1, function(r) trimws(gsub("\\s+", " ", paste(r, collapse = " "))))
if (!identical(unname(new_rules), phase5_rules$rule)) stop("The refitted tree differs from the Phase 5 depth-4 tree")
attr(tree, "ylevels") <- role_levels
tint <- function(col, amount = 0.45) grDevices::colorRampPalette(c(col, "white"))(100)[round(amount * 100)]
ragg::agg_png(file.path(out_dir, "09_decision_tree.png"), width = 16, height = 8.5, units = "in", res = 300, background = "white")
rpart.plot::rpart.plot(tree, type = 2, extra = 102, under = TRUE, roundint = FALSE,
                       box.palette = as.list(vapply(role_cols[role_levels], tint, character(1))),
                       shadow.col = 0, branch.col = ink_2, split.col = ink, col = ink, cex = 0.95,
                       main = "Four questions sort most players into a role")
mtext("Depth-4 classification tree on the role variables in original units; 84% of the 279 players classified correctly (77% cross-validated). A reading guide, not a prediction model.",
      side = 3, line = 0.4, cex = 0.85, col = ink_2)
invisible(dev.off())

message("Phase 10: final charts saved to ", out_dir)
print(list.files(out_dir))
