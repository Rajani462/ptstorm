# Example from projects/kenya/code/script.R
source("./source/R/ptstorm_setup.R")  # adjust path relative to your script
set_region("kenya")

library(viridis)

# Read datasets -----------------------------------------------------------

dt <- readRDS(file.path(PATH_DATA$pre, "kenya_imerg_200101_30min.rds"))
boundary <- get_boundary()

# independent storms ------------------------------------------------------

# --- WET/DRY ---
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

running_param
str(running_param)
summary(running_param)

saveRDS(running_param, file.path(PATH_DATA$pre, "running_param_200101.rds"))

# spatial plot of the running parameters 

ggplot(running_param, aes(lon, lat, fill = RP)) +
  geom_tile() +
  #scale_fill_viridis(option = "plasma") +
  scale_fill_viridis(
    option = "plasma",
    limits = c(0, 60),     # <-- SET RANGE HERE
    oob = scales::squish    # pushes out-of-range values to nearest limit
  ) + 
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) + 
  theme_minimal() +
  labs(#title = "Running Parameter",
       fill = "Running Parameter")

ggplot(running_param, aes(lon, lat, fill = RP)) +
  geom_tile() +
  #scale_fill_viridis(option = "plasma") +
  scale_fill_viridis(option = "plasma", limits = c(0, 50)) + # <-- SET RANGE HERE
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) + 
  theme_minimal() +
  labs(#title = "Running Parameter",
    fill = "Running Parameter")

ggsave(file.path(PATH_FIG, "03_running_param_spatial.png"), width = 8.5, height = 5.3, 
       units = "in", dpi = 600)


# Identification of INDEPENDENT STORMS -------------------------------------------


dt <- merge(dt, running_param, by = c("lat", "lon", "year"))
setorder(dt, lat, lon, datetime)

dt[, wet := precip_30min >= 0.1]

# dt[, storm_indep := {
#   w <- wet
#   gap <- c(Inf, diff(which(w)))
#   newstorm <- integer(length(w))
#   newstorm[w] <- cumsum(gap[w] >= RP)
#   newstorm
# }, by = .(lat, lon, year)]

dt[, storm_id := {
  wet_idx <- which(wet)
  gaps <- c(Inf, diff(wet_idx))
  independent <- cumsum(gaps >= RP)
  
  out <- integer(.N)
  out[wet] <- independent
  out
}, by = .(lat, lon, year)]

summary(dt)
storms_dt <- dt[storm_id > 0]

storm_summary <- storms_dt[, .(
  start            = min(datetime),
  end              = max(datetime),
  steps            = .N,
  duration_hours   = .N * 0.5,         # each step = 30 min
  total_rain_mm    = sum(precip_30min),
  max_intensity    = max(precip_30min),
  mean_intensity   = mean(precip_30min),
  RP_used          = unique(RP)
), by = .(lat, lon, year, storm_id)]

saveRDS(storm_summary, file.path(PATH_DATA$pre, "storm_summary_200101.rds"))

#quick check
storm_summary[round(lat,2)==-4.95 & round(lon,2)==34.05]
summary(storm_summary)


# plots -------------------------------------------------------------------


#storm duration histogram
ggplot(storm_summary, aes(duration_hours)) +
  geom_histogram(bins=40, fill="steelblue", alpha=0.8) +
  theme_minimal() +
  labs(title="Storm Duration Distribution",
       x="Duration (hours)", y="Count")

ggsave(file.path(PATH_FIG, "03_storm_duration_histogram.png"),
       width=8.5, height=5.3, units="in", dpi=600)

#total rainfall
ggplot(storm_summary, aes(total_rain_mm)) +
  geom_histogram(bins=40, fill="darkgreen", alpha=0.8) +
  theme_minimal() +
  labs(title="Storm Total Rainfall", x="Rainfall (mm)", y="Count")

ggsave(file.path(PATH_FIG, "03_storm_total_rain.png"),
       width=8.5, height=5.3, units="in", dpi=600)

#spatial map of storm count
storm_counts <- storm_summary[, .N, by = .(lat, lon)]

ggplot(storm_counts, aes(lon, lat, fill=N)) +
  geom_tile() +
  scale_fill_viridis_c(option="magma") + 
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand=FALSE) +
  theme_minimal() +
  labs(title="Storm Count per Grid Cell", fill="Storm Count")

ggsave(file.path(PATH_FIG, "03_storm_count_map.png"),
       width=8.5, height=5.3, units="in", dpi=600)


#Average Storm Duration per Grid Cell

avg_duration <- storm_summary[, .(
  mean_duration = mean(duration_hours)
), by = .(lat, lon)]

summary(avg_duration)

ggplot(avg_duration, aes(lon, lat, fill = mean_duration)) +
  geom_tile() +
  scale_fill_viridis_c(option = "inferno") +
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) +
  theme_minimal() +
  labs(title = "Mean Storm Duration (hours)", fill = "Hours")

ggsave(
  file.path(PATH_FIG, "03_mean_storm_duration_map.png"), width = 8.5, 
  height = 5.3, units = "in", dpi = 600)

#maximum storm intensity per grid cell
max_intensity <- storm_summary[, .(
  max_intensity = max(max_intensity)
), by = .(lat, lon)]

ggplot(max_intensity, aes(lon, lat, fill = max_intensity)) +
  geom_tile() +
  scale_fill_viridis_c(option = "plasma") +
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) +
  coord_sf(expand = FALSE) +
  theme_minimal() +
  labs(title = "Maximum Storm Intensity (mm/30min)", fill = "mm/30min")

ggsave(
  file.path(PATH_FIG, "03_max_storm_intensity_map.png"), width = 8.5, 
  height = 5.3, units = "in", dpi = 600)




#########################################################################
