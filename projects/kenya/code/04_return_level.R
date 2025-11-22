# install if needed:
# install.packages(c("extRemes","data.table","ggplot2","scales"))

#install.packages("extRemes")
library(data.table)
library(extRemes)   # for GEV fitting
library(ggplot2)
library(scales)

# storms must exist (lat, lon, storm_id, total_rain_mm, duration_hours, start, end, max_intensity)
storms <- readRDS("./projects/examples/data/storms.RDS")
#setDT(storms)
# Remove zero or negative storms (if any)
storms <- storms[total_rain_mm > 0]

## Pooled regional GEV fit (all storms together) — fast, often useful
# pooled data vector
y <- storms$total_rain_mm

# fit GEV using L-moments / maximum likelihood (extRemes::fevd)
fit_pooled <- fevd(y, type = "GEV", method = "MLE")   # or method="Lmoments"
summary(fit_pooled)


## Return levels from pooled fit
# compute return levels for given return periods (years)
# here storms are event counts per month per grid => interpret return period in events
# we compute return levels for RP = 2,5,10,20,50,100 (in event units)
rps <- c(2,5,10,20,50,100)
# extRemes::ci for return level:
rl <- return.level(fit_pooled, return.period = rps)
rl_df <- data.frame(RP = rps, ReturnLevel = rl)
print(rl_df)

## Plot pooled return level curve
ggplot(rl_df, aes(x = RP, y = ReturnLevel)) +
  geom_line() + geom_point() +
  scale_x_log10(breaks = rps) +
  labs(title = "Pooled Return Level Curve (total storm rainfall)",
       x = "Return period (events, log scale)", y = "Return level (mm)") +
  theme_minimal()


ggsave("~/R_projects/ptstorm/projects/examples/fig/04_peak_prec.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)

## Per-grid-cell GEV fits (slow) — with sampling / parallel option

# Note: Fitting a GEV at every grid cell can be very slow and unstable where few storms exist. Below I show a robust approach:
#   
#   Fit only where a minimum number of storms exist (e.g., >= 30)
# 
# Optionally sample grid cells for inspection


library(parallel)

min_events = 30   # require at least 30 storms to fit reliably
cells = storms[, .N, by = .(lat, lon)][N >= min_events]

# function to fit one cell
fit_cell <- function(lat0, lon0){
  s = storms[lat==lat0 & lon==lon0]
  if (nrow(s) < min_events) return(NULL)
  fit = tryCatch(fevd(s$total_rain_mm, type="GEV", method="MLE"), error = function(e) NULL)
  if (is.null(fit)) return(NULL)
  rl10 = tryCatch(return.level(fit, return.period = 10), error=function(e) NA)
  list(lat=lat0, lon=lon0, n = nrow(s), rl10 = as.numeric(rl10))
}

# run sequentially or with mclapply on Unix (use parLapply on Windows)
res = lapply(1:nrow(cells), function(i){
  fit_cell(cells$lat[i], cells$lon[i])
})
res = Filter(Negate(is.null), res)
res_df = rbindlist(res)

# Plot map of 10-event return level:
ggplot(res_df, aes(lon, lat, fill = rl10)) +
  geom_raster() + coord_fixed() +
  scale_fill_viridis_c(na.value="transparent") +
  labs(title = "10-event Return Level (per grid cell)", fill = "mm") +
  theme_minimal()

ggsave("~/R_projects/ptstorm/projects/examples/fig/04_10_event_returnlevel.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)
# Bootstrapped confidence intervals for pooled RL (optional)
# bootstrap RL for pooled fit
set.seed(1)
B = 200
rl_boot = sapply(1:B, function(i){
  yb = sample(y, length(y), replace=TRUE)
  fitb = tryCatch(fevd(yb, type="GEV", method="MLE"), error=function(e) NULL)
  if (is.null(fitb)) return(rep(NA, length(rps)))
  as.numeric(return.level(fitb, return.period = rps))
})
rl_ci = apply(rl_boot, 1, function(x) quantile(x, probs=c(0.025,0.5,0.975), na.rm=TRUE))
rl_ci_df = data.frame(RP=rps, lower=rl_ci[1,], median=rl_ci[2,], upper=rl_ci[3,])
ggplot(rl_ci_df, aes(x=RP, y=median)) +
  geom_line() +
  geom_ribbon(aes(ymin=lower, ymax=upper), alpha=0.2) +
  scale_x_log10(breaks=rps) +
  labs(title="Pooled Return Level with 95% CI", x="Return period (events)", y="Return level (mm)") +
  theme_minimal()

ggsave("~/R_projects/ptstorm/projects/examples/fig/04_pooled_returnlevel.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)

## depth duration frequency curve
library(zoo)

durations_min = c(30,60,90,120)  # minutes
# convert to number of steps (30-min steps)
steps = durations_min / 30

# compute rolling sums per cell across the month, then summarise quantiles
ddf_list = lapply(steps, function(k){
  # compute rolling sum per grid using by-group
  tmp = dt[, .(rs = rollapply(precip_30min, width = k, FUN = sum, align="left", fill=NA)), by=.(lat,lon)]
  # take 95th/99th quantiles across month
  q95 = tmp[, .(q95 = quantile(rs, 0.95, na.rm=TRUE), q99 = quantile(rs, 0.99, na.rm=TRUE)), by=.(lat,lon)]
  q95[, duration_min := k*30]
  q95
})
ddf = rbindlist(ddf_list)

# Plot DDF (e.g., map for each duration):

ggplot(ddf[duration_min==60], aes(lon, lat, fill = q99)) +
  geom_raster() + coord_fixed() +
  scale_fill_viridis_c() + labs(title="DDF: 60-min 99th percentile (mm)") + theme_minimal()

ggsave("~/R_projects/ptstorm/projects/examples/fig/04_PDF.png", width = 8.5, height = 5.3, 
       units = "in", dpi = 600)


# durations in minutes and corresponding number of 30-min steps
durations_min <- c(30, 60, 90, 120)
steps <- durations_min / 30          # 1,2,3,4

# quantiles to compute
probs <- c(0.95, 0.99)

# container for results
ddf_list <- vector("list", length(steps))

for (i in seq_along(steps)) {
  k <- steps[i]
  message("Computing rolling sum for ", durations_min[i], " min (", k, " steps) ...")
  
  # compute rolling sums (left-aligned) per grid cell
  # frollsum returns NA for windows that extend beyond data; align="left" keeps window starting at current index
  dt[, rs := frollsum(precip_30min, n = k, align = "left"), by = .(lat, lon)]
  
  # Now compute quantiles per cell
  qdt <- dt[, .(q95 = quantile(rs, probs = 0.95, na.rm = TRUE),
                q99 = quantile(rs, probs = 0.99, na.rm = TRUE)),
            by = .(lat, lon)]
  qdt[, duration_min := durations_min[i]]
  
  ddf_list[[i]] <- qdt
  
  # remove temporary column to free memory
  dt[, rs := NULL]
}

ddf <- rbindlist(ddf_list)

# Example: plot 60-min 99th percentile map
p <- ggplot(ddf[duration_min == 60], aes(lon, lat, fill = q99)) +
  geom_raster() + coord_fixed() +
  scale_fill_viridis(option = "plasma", na.value = "transparent") +
  labs(title = "DDF: 60-min 99th percentile (mm)", fill = "mm") +
  theme_minimal()