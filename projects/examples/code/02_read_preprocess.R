library(data.table)
library(ggplot2)
library(viridis)
library(lubridate)
library(arrow)

#===========================================================
# 1. LOAD DATA
#===========================================================
#path <- "D:/IMERG/kenya_paraquet/"
path <- "~/R_projects/ptstorm/projects/examples/data/kenya_paraquet/"

#List only the files for a given month (example: January 2001)
files <- list.files(path, pattern = "200101", full.names = TRUE)
#Read all parquet files into one data.table
dt <- rbindlist(lapply(files, function(f) as.data.table(read_parquet(f))), 
                use.names = TRUE, fill = TRUE)
# 4. Convert precipitation rate (mm/hr) → 30-min accumulation
dt[, precip_30min := precip * 0.5]

dt[, datetime := as.POSIXct(paste(date, time), tz = "UTC")]
setorder(dt, lat, lon, datetime)

saveRDS(dt, "./projects/examples/data/kenya_imerg_200101_30min.rds")



#################################################
#extras--------------

list.files("D:/IMERG/kenya_paraquet/")


dat <- read_parquet("D:/IMERG/kenya_paraquet/IMERG_20010107_000000_Kenya.parquet")
dat
setDT(dat)
str(dat)
summary(dat)


path <- "D:/IMERG/kenya_paraquet/"

#List only the files for a given month (example: January 2001)
files <- list.files(path, pattern = "200101", full.names = TRUE)
#Read all parquet files into one data.table
dt <- rbindlist(lapply(files, function(f) as.data.table(read_parquet(f))), 
                use.names = TRUE, fill = TRUE)

# 4. Convert precipitation rate (mm/hr) → 30-min accumulation
dt[, precip_30min := precip * 0.5]

# Optional: remove original precip column
# dt[, precip := NULL]

print(dt)
summary(dt$precip_30min)


# Storm identification ----------------------------------------------------

# Combine date + time into POSIXct if needed
dt[, datetime := as.POSIXct(paste(date, time), tz = "UTC")]

# Order by grid cell + time
setorder(dt, lat, lon, datetime)

# Identify storms:
# A storm starts when:
#   (1) precip_30min >= 0.1 AND
#   (2) previous step had precip_30min == 0 OR is NA
dt[, storm_start := (precip_30min >= 0.1) &
     (shift(precip_30min, type="lag", fill=0) == 0),
   by = .(lat, lon)]

# Create cumulative storm ID
dt[, storm_id := cumsum(storm_start), by = .(lat, lon)]

storms <- dt[storm_id > 0 & precip_30min >= 0.1]

summary(storms)

#total rainfall per storm
storm_rain <- storms[, .(rain_mm = sum(precip_30min)),
                     by = .(lat, lon, storm_id)]

# Duration
storm_duration <- storms[, .(
  steps = .N,
  duration_hours = .N * 0.5
), by = .(lat, lon, storm_id)]

#Start and end times
storm_times <- storms[, .(
  start = min(datetime),
  end = max(datetime)
), by = .(lat, lon, storm_id)]

#combine everything
storm_stats <- merge(storm_rain, storm_duration, 
                     by = c("lat","lon","storm_id"))
storm_stats <- merge(storm_stats, storm_times, 
                     by = c("lat","lon","storm_id"))
