# source("./source/R/ptstorm_setup.R")  # adjust path relative to your script
# set_region("kenya")

# library(data.table)
# library(ggplot2)
# library(viridis)
# library(lubridate)
# library(arrow)

# #===========================================================
# # 1. LOAD DATA
# #===========================================================
# #path <- "D:/IMERG/kenya_paraquet/"
# path <- "~/R_projects/ptstorm/projects/kenya/data/raw/kenya_paraquet/"

# path <- "~/R_projects/ptstorm/projects/kenya/data/raw/kenya_paraquet/"

# #List only the files for a given month (example: January 2001)
# files <- list.files(path, pattern = "200101", full.names = TRUE)
# #Read all parquet files into one data.table
# dt <- rbindlist(lapply(files, function(f) as.data.table(read_parquet(f))), 
#                 use.names = TRUE, fill = TRUE)
# # 4. Convert precipitation rate (mm/hr) → 30-min accumulation
# dt[, precip_30min := precip * 0.5]

# dt[, datetime := as.POSIXct(paste(date, time), tz = "UTC")]
# setorder(dt, lat, lon, datetime)

# #saveRDS(dt, "./projects/examples/data/kenya_imerg_200101_30min.rds")
# saveRDS(dt, file.path(PATH_DATA$pre, "kenya_imerg_200101_30min.rds"))


############################################################################



library(data.table)

dat = readRDS("/mnt/projects/digeo/dgx/u0145/Rajani/Timeseries/ptstorm/kenya_imerg_200101_30min.rds")