# library(data.table)
# library(ggplot2)
# library(viridis)
# library(lubridate)
# library(arrow)
# library(sf)
# 
# #===========================================================
# # 1. LOAD DATA
# #===========================================================
# 
boundary <- st_read("~/R_projects/ptstorm/database/ken_adm_iebc_20191031_shp/ken_adm_iebc_20191031_shp/ken_admbnda_adm0_iebc_20191031.shp")
dt <- readRDS("./projects/examples/data/kenya_imerg_200101_30min.rds")
# 
# #===========================================================
# # 2. DEFINE WET/DRY
# #===========================================================
# dt[, wet := precip_30min >= 0.1]
# dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05]
# 
# #===========================================================
# # 3. IDENTIFY STORMS
# #===========================================================
# 
# dt[, storm_id := {
#   dry <- !wet
#   event_start <- wet & shift(dry, fill = TRUE)
#   s <- cumsum(event_start)
#   s[!wet] <- 0
#   s
# }, by = .(lat, lon)]
# 
# 
# # dt[, storm_id := {
# #   dry <- !wet
# #   cumsum(wet & shift(dry, fill = TRUE))
# # }, by = .(lat, lon)]
# 
# # Remove storm_id = 0 (initial dry period)
# #dt <- dt[storm_id > 0]
# 
# #===========================================================
# # 4. SUMMARY OF STORMS
# #===========================================================
# storms <- dt[storm_id > 0, .(
#   start = min(datetime),
#   end   = max(datetime),
#   steps = .N,
#   duration_hours = .N * 0.5,
#   total_rain_mm = sum(precip_30min),
#   max_intensity = max(precip_30min),
#   mean_intensity = mean(precip_30min)
# ), by = .(lat, lon, storm_id)]
# 
# 
# head(dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05], 15)
# 
# summary(storms)
# 
# saveRDS(storms, "./projects/examples/data/storms.RDS")

#===========================================================
# 5. PLOTS
#===========================================================

#-----------------------------------------------------------
# Plot 1: Storm Duration Histogram
#-----------------------------------------------------------
ggplot(storms, aes(duration_hours)) +
  geom_histogram(bins = 40, fill = "steelblue", alpha = 0.8) +
  theme_minimal() +
  labs(title = "Storm Duration Distribution",
       x = "Duration (hours)", y = "Count")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_storm_durat_histogram.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)

#-----------------------------------------------------------
# Plot 2: Total Rainfall Histogram
#-----------------------------------------------------------
ggplot(storms, aes(total_rain_mm)) +
  geom_histogram(bins = 40, fill = "darkgreen", alpha = 0.8) +
  theme_minimal() +
  labs(title = "Storm Total Rainfall Distribution",
       x = "Total Rainfall (mm)", y = "Count")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_total_rain_histogram.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
#-----------------------------------------------------------
# Plot 3: Storm Count Per Grid Cell (heatmap)
#-----------------------------------------------------------
storm_counts <- storms[, .N, by = .(lat, lon)]

ggplot(storm_counts, aes(lon, lat, fill = N)) +
  geom_raster() +
  scale_fill_viridis(option = "magma") + 
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) + 
  coord_sf(expand = FALSE) + 
  theme_minimal() +
  labs(title = "Spatial Distribution of Storm Counts",
       fill = "Storm Count",
       y = "Latitude", x = "Longitude")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_storm_count_spatial.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)

#-----------------------------------------------------------
# Plot 4: Example Time Series Showing Storm Segmentation
# Choose one random grid cell
#-----------------------------------------------------------
onecell <- dt[lat == dt$lat[1] & lon == dt$lon[1]]

ggplot(onecell, aes(datetime, precip_30min, color = factor(storm_id))) +
  geom_line() +
  theme_minimal() +
  labs(title = "Storm Segmentation Example",
       x = "Time", y = "Precip (mm/30 min)",
       color = "Storm ID")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_storm_timeseries.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
#-----------------------------------------------------------
# Plot 5: Intensity–Duration Relationship
#-----------------------------------------------------------
ggplot(storms, aes(duration_hours, max_intensity)) +
  geom_point(alpha = 0.4) +
  theme_minimal() +
  labs(title = "Intensity vs Duration",
       x = "Duration (hours)",
       y = "Peak Intensity (mm / 30 min)")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_idf.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)


#-----------------------------------------------------------
# Plot 6: Storm Interarrival Time (minutes)
#-----------------------------------------------------------

# compute gap between storms at each grid cell
storms[, prev_end := shift(end), by = .(lat, lon)]
storms[, interarrival_min := as.numeric(difftime(start, prev_end, units = "mins"))]

ggplot(storms[!is.na(interarrival_min)], aes(interarrival_min)) +
  geom_histogram(bins = 40, fill = "purple", alpha = 0.8) +
  theme_minimal() +
  labs(title = "Storm Interarrival Time Distribution",
       x = "Interarrival (minutes)", y = "Frequency")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_storm_inter_arrival.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
#-----------------------------------------------------------
# Plot 7: Spatial Map of Mean Storm Duration
#-----------------------------------------------------------
storm_dur_map <- storms[, .(mean_duration = mean(duration_hours)), by = .(lat, lon)]

ggplot(storm_dur_map, aes(lon, lat, fill = mean_duration)) +
  geom_raster() +
  scale_fill_viridis(option = "inferno") +
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) +
  theme_minimal() +
  labs(title = "Spatial Mean Storm Duration (hours)",
       fill = "Hours")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_mean_storm_durat.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
#-----------------------------------------------------------
# Plot 8: Spatial Map of Max Intensity
#-----------------------------------------------------------
storm_maxi_map <- storms[, .(max_intensity = max(max_intensity)), by = .(lat, lon)]

ggplot(storm_maxi_map, aes(lon, lat, fill = max_intensity)) +
  geom_raster() +
  scale_fill_viridis(option = "plasma") +
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) + 
  theme_minimal() +
  labs(title = "Spatial Max Storm Intensity (mm/30min)",
       fill = "Max Intensity")

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_max_intensity_spatial.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
#-----------------------------------------------------------
# Plot 9: Storm Hyetograph Function
#-----------------------------------------------------------
plot_hyetograph <- function(lat0, lon0, storm_id0) {
  d <- dt[lat == lat0 & lon == lon0 & storm_id == storm_id0]
  
  ggplot(d, aes(datetime, precip_30min)) +
    geom_col(fill = "dodgerblue4") +
    theme_minimal() +
    labs(title = paste("Hyetograph — lat:", lat0, "lon:", lon0, "storm:", storm_id0),
         x = "Time", y = "Rain (mm/30 min)")
}

# Example hyetograph for storm 1 at one grid cell
example_storm <- storms[1]
plot_hyetograph(example_storm$lat, example_storm$lon, example_storm$storm_id)

ggsave("~/R_projects/ptstorm/projects/examples/fig/03_hyetograph.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)


###################################################################################################

# independent storms ------------------------------------------------------

# --- WET/DRY ---
dt[, wet := precip_30min > 0]
dt[, year := year(datetime)]

# --- RUNNING PARAMETER ---
compute_running_parameter <- function(x, max_days = 15) {
  max_lag <- min(max_days * 48, length(x) - 1)
  ac <- as.numeric(acf(x, lag.max = max_lag, plot = FALSE)$acf[-1])
  long_start <- min(10 * 48, length(ac))
  long_noise <- as.numeric(quantile(ac[long_start:length(ac)], 0.75, na.rm = TRUE))
  idx <- which(ac <= long_noise)[1]
  if (is.na(idx)) idx <- max_lag
  return(as.integer(idx))
}

running_param <- dt[, .(
  RP = compute_running_parameter(precip_30min)
), by = .(lat, lon, year)]

dt <- merge(dt, running_param, by = c("lat", "lon", "year"))
setorder(dt, lat, lon, datetime)

# --- INDEPENDENT STORMS ---
dt[, storm_indep := {
  w <- wet
  gap <- c(Inf, diff(which(w)))
  newstorm <- integer(length(w))
  newstorm[w] <- cumsum(gap[w] >= RP)
  newstorm
}, by = .(lat, lon, year)]
















library(data.table)
library(ggplot2)

#--------------------------------------------
# 1. Filter one grid cell & year
#--------------------------------------------
lat0  <- -4.95
lon0  <- 34.05
year0 <- 2001

d <- dt[round(lat, 2) == lat0 & round(lon, 2) == lon0 & year == year0]

if (nrow(d) == 0) stop("No data found for this grid cell & year.")

x <- d$precip_30min

#--------------------------------------------
# 2. Compute ACF exactly as compute_running_parameter()
#--------------------------------------------
max_days <- 15
max_lag  <- min(max_days * 48, length(x) - 1)

ac <- as.numeric(acf(x, lag.max = max_lag, plot = FALSE)$acf[-1])

# long-lag noise (lags >10 days)
long_start <- min(10 * 48, length(ac))
long_lags  <- long_start:length(ac)

long_noise <- quantile(ac[long_lags], 0.75, na.rm = TRUE)

# running parameter = first lag where acf ≤ noise
rp <- which(ac <= long_noise)[1]
if (is.na(rp)) rp <- max_lag

#--------------------------------------------
# 3. Build data frame for plotting
#--------------------------------------------
df_acf <- data.frame(
  lag = 1:length(ac),
  acf = ac
)

#--------------------------------------------
# 4. Plot
#--------------------------------------------
ggplot(df_acf, aes(lag, acf)) +
  geom_line(color = "steelblue", linewidth = 0.8) +
  
  # Shade long-lag region
  geom_rect(aes(xmin = long_start, xmax = max_lag,
                ymin = -Inf, ymax = Inf),
            fill = "orange", alpha = 0.15, inherit.aes = FALSE) +
  
  # Horizontal line: long-lag noise
  geom_hline(yintercept = long_noise, linetype = "dashed", color = "red") +
  
  # Vertical line: running parameter
  geom_vline(xintercept = rp, linetype = "dashed", color = "darkgreen") +
  
  annotate("text", x = long_start + 50, y = max(ac)*0.9,
           label = "Long-lag region (>10 days)", hjust = 0) +
  annotate("text", x = 5, y = long_noise,
           label = sprintf("75th percentile noise = %.3f", long_noise),
           vjust = -1, color = "red") +
  annotate("text", x = rp, y = min(ac),
           label = sprintf("Running parameter = %d steps (~%.1f hours)",
                           rp, rp * 0.5),
           vjust = 1.5, hjust = -0.1, color = "darkgreen") +
  
  theme_minimal() +
  labs(
    title = sprintf("ACF and Running Parameter\nlat = %.2f, lon = %.2f, year = %d",
                    lat0, lon0, year0),
    x = "Lag (30-min steps)",
    y = "Autocorrelation"
  )

