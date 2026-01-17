library(data.table)
library(zoo)
library(ggplot2)
library(sf)
library(viridis)

# dt must have:
# lat, lon, datetime (POSIXct), precip_30min
dt <- readRDS("./projects/examples/data/kenya_imerg_200101_30min.rds")
dt <- fread("C:/Users/rkpra/OneDrive/Documents/R_projects/ptstorm/projects/examples/data/imerg_kenya_rainyhours_jan.csv")
boundary <- st_read("~/R_projects/ptstorm/database/ken_adm_iebc_20191031_shp/ken_adm_iebc_20191031_shp/ken_admbnda_adm0_iebc_20191031.shp")

dt <- dt[precip_30min >= 0.1]
setnames(dt, "precip", "precip_30min")


# --- Helper function: compute running parameter for one time series ---
# compute_running_parameter <- function(x, max_days = 15) {
#   max_lag <- as.integer(max_days * 48)
#   max_lag <- min(max_lag, length(x) - 1)
#   max_lag <- as.integer(max_lag)
#   
#   ac <- acf(x, lag.max = max_lag, plot = FALSE)$acf[-1]
#   
#   long_lag_start <- as.integer(10 * 48)
#   long_lag_start <- min(long_lag_start, length(ac))
#   
#   long_lag_noise <- quantile(ac[long_lag_start:length(ac)], 0.75, na.rm = TRUE)
#   
#   idx <- which(ac <= long_lag_noise)[1]
#   
#   if (is.na(idx)) idx <- max_lag
#   
#   return(as.integer(idx))
# }
# 
# 
# # --- Apply per pixel per year ---
# dt[, year := year(datetime)]
# 
# running_params <- dt[, .(
#   run_param_steps = compute_running_parameter(precip_30min)
# ), by = .(lat, lon, year)]
# 
# print(running_params)

decorrelation_time <- function(data, max_sep, q = 0.75, default_sep) {
  
  ac <- acf(data, lag.max = max_sep, plot = FALSE)$acf
  ACF <- as.numeric(ac)
  
  M <- matrix(rep(ACF, max_sep + 1), 
              nrow = length(ACF), 
              ncol = max_sep + 1)
  
  M[upper.tri(M)] <- NA
  
  qvals <- apply(M, 2, function(col) quantile(col, probs = q, na.rm = TRUE))
  
  comparison <- ACF[1:length(qvals)] < qvals
  
  decor <- which(comparison)[1]
  
  if (is.na(decor)) {
    decor <- default_sep
  }
  
  return(decor - 1)
}

# --- Apply per pixel per year ---
dt[, year := year(datetime)]

running_params <- dt[, .(
  run_param_steps = decorrelation_time(
    precip_30min,
    #max_sep = 720,   # 15 days
    max_sep = 480,   # 15 days
    default_sep = 240  # 5 days fallback (240 half-hours = 120 hours)
  )
), by = .(lat, lon, year)]


# library(future.apply)
# plan(multisession, workers = 8)
# 
# running_params <- dt[, .(
#   run_param_steps = future_sapply(list(precip_30min), 
#                                   decorrelation_time_fast, 
#                                   max_sep = 720, default_sep = 240)
# ), by = .(lat, lon, year)]

running_params
str(running_params)
summary(running_params)


ggplot(running_params, aes(lon, lat, fill = run_param_steps)) +
  geom_raster() +
  #scale_fill_viridis(option = "magma") + 
  scale_fill_viridis(option="magma", limits=c(0,20), oob=scales::squish) + 
  geom_sf(data = boundary, fill = NA, color = "white", linewidth = 0.4, inherit.aes = FALSE) + 
  coord_sf(expand = FALSE) + 
  theme_minimal() +
  labs(title = "Spatial Distribution running_params",
       fill = "values",
       y = "Latitude", x = "Longitude")

# step 2 : Join running parameters back to dt ------------------------------------------------------------------

dt <- merge(dt, running_params, by = c("lat", "lon", "year"))

saveRDS(dt, "./projects/examples/data/kenya_imerg_200101_30min_with_runningparameters.rds")
write.csv(dt, "./projects/examples/data/kenya_imerg_200101_30min_with_runningparameters.csv")
# Identify wet timesteps
# Identify wet timesteps
dt <- readRDS("./projects/examples/data/kenya_imerg_200101_30min_with_runningparameters.rds")
dt[, wet := precip_30min > 0]

# Compute event index per pixel-year
dt[, event_id := {
  
  r <- run_param_steps[1]   # <-- FIX HERE
  is_wet <- wet
  
  event_id <- integer(length(is_wet))
  current_event <- 0
  last_wet_idx <- -Inf
  
  for (i in seq_along(is_wet)) {
    if (is_wet[i]) {
      if ((i - last_wet_idx) > r) {
        current_event <- current_event + 1
      }
      event_id[i] <- current_event
      last_wet_idx <- i
    }
  }
  
  event_id
  
}, by = .(lat, lon, year)]



#######
## Storm Event Detection---------

# Mark wet timesteps
dt[, wet := precip_30min > 0]

# Assign storm event IDs
dt[, event_id := {
  
  r <- run_param_steps[1]   # number of dry 30-min steps for independence
  w <- wet
  
  event_id <- integer(length(w))
  current_event <- 0
  last_wet_idx <- -Inf
  
  for (i in seq_along(w)) {
    if (w[i]) {
      if ((i - last_wet_idx) > r) {
        current_event <- current_event + 1
      }
      event_id[i] <- current_event
      last_wet_idx <- i
    }
  }
  
  event_id
  
}, by = .(lat, lon, year)]

## storm summary
events <- dt[event_id > 0, .(
  start_time = min(datetime),
  end_time   = max(datetime),
  duration_h = .N * 0.5,                     # 0.5 hours per 30-min timestep
  depth_mm   = sum(precip_30min * 2),        # convert mm/hr → mm per 30min
  peak_mmhr  = max(precip_30min)
), by = .(lat, lon, year, event_id)]

#pixel level summary

pixel_stats <- events[, .(
  n_events = .N,
  mean_depth = mean(depth_mm),
  max_depth = max(depth_mm),
  mean_duration = mean(duration_h),
  max_peak = max(peak_mmhr)
), by = .(lat, lon, year)]

## Plots
#Plot ACF + Running Parameter for one pixel
p <- dt[lat == dt$lat[1] & lon == dt$lon[1] & year == 2001]

acf_vals <- acf(p$precip_30min, lag.max = 48*15, plot=FALSE)$acf[-1]
r <- p$run_param_steps[1]

png("~/R_projects/ptstorm/projects/examples/fig/xx_acf.png",
    width = 8.5, height = 8.3, units = "in", res = 600)

plot(acf_vals, type = "l", main = "Autocorrelation with Running Parameter")
abline(v = r, col = "red", lwd = 2)

dev.off()


#Storm Duration vs Total Depth
library(ggplot2)

p1 <- ggplot(events, aes(x = duration_h, y = depth_mm)) +
  geom_point(alpha = 0.6, size = 2, color = "steelblue") +
  theme_minimal() +
  labs(
    title = "Storm Duration vs Total Depth",
    x = "Event Duration (hours)",
    y = "Event Total Depth (mm)"
  )

ggsave("~/R_projects/ptstorm/projects/examples/fig/xx_storm_duration_totaldepth.png",
       p1, width = 8.5, height = 5.3, units = "in", dpi = 600)


# Histogram of Running Parameters
rp_vals <- dt[, unique(run_param_steps)]
rp_df <- data.frame(run_param_steps = rp_vals)

p2 <- ggplot(rp_df, aes(x = run_param_steps)) +
  geom_histogram(bins = 40, fill = "skyblue", color = "black") +
  theme_minimal() +
  labs(
    title = "Distribution of Running Parameters (Steps)",
    x = "Steps (30 min)",
    y = "Count"
  )

ggsave("~/R_projects/ptstorm/projects/examples/fig/xx_runningparam_histogram.png",
       p2, width = 8.5, height = 5.3, units = "in", dpi = 600)


## Illustration of Event Segmentation (single pixel)

p3 <- ggplot(p, aes(x = datetime, y = precip_30min)) +
  geom_col(aes(fill = factor(event_id)), width = 0.03) +  # thin bars (similar to type="h")
  scale_fill_manual(values = c("0" = "gray70", "1" = "steelblue", "2" = "blue3", "3" = "navy"),
                    guide = "none") +
  theme_minimal() +
  labs(
    title = "Storm Event Segmentation (Example Pixel)",
    x = "Time",
    y = "Precip (mm/hr)"
  )

ggsave("~/R_projects/ptstorm/projects/examples/fig/xx_event_timeseries.png",
       p3, width = 8.5, height = 5.3, units = "in", dpi = 600)


