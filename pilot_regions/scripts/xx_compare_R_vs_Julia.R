library(arrow)
library(data.table)

# Turn off timezone conversion globally for Arrow
options(arrow.use_tz = FALSE)

# df_all <- read_feather("D:/IMERG/kenya_storm_summary_2001.feather")
# df_all <- read_feather("D:/IMERG/kenya_storm_summary_2001_2.feather")
df_all <- read_feather("D:/IMERG/kenya_storm_summary_2001_3.feather")


# Force timestamps to be interpreted as UTC without changing clock time
attr(df_all$start, "tzone") <- "UTC"
attr(df_all$stop,  "tzone") <- "UTC"

setDT(df_all)
str(df_all)

dt_jan <- dt[month(start) == 1]

df_all[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1, .N]
df_all[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1]


#calulated in R
dt <- readRDS("./projects/kenya/data/pre_processed/storms.RDS")
str(dt)
dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1, .N]

dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1]


###############################

library(arrow)

meta <- read_feather("D:/IMERG/kenya_storm_summary_2001_3.feather", as_data_frame = FALSE)
meta
# 
# df_all[, start := as.POSIXct(format(start, "%Y-%m-%d %H:%M:%S"), tz = "")]
# df_all[, stop  := as.POSIXct(format(stop,  "%Y-%m-%d %H:%M:%S"), tz = "")]
df_all[, start := as.POSIXct(as.character(start), tz = "UTC")]
df_all[, stop  := as.POSIXct(as.character(stop),  tz = "UTC")]

df_all[, start := as.POSIXct(format(start, "%Y-%m-%d %H:%M:%S"), tz = "")]
df_all[, stop  := as.POSIXct(format(stop, "%Y-%m-%d %H:%M:%S"), tz = "")]

df_all$start[1]
df_all

library(arrow)
df_all <- read_feather("D:/IMERG/kenya_storm_summary_2001_3.feather")

#########################


source("./source/R/ptstorm_setup.R")  # adjust path relative to your script
set_region("kenya")

run_par_R <- readRDS(file.path(PATH_DATA$pre, "running_param_200101.rds"))
summary(run_par_R)


#/mnt/projects/digeo/dgx/u0145/Rajani/Timeseries



D:\IMERG\tiles_parquet
library(arrow)
library(data.table)

dat <- read_parquet("D:/IMERG/tiles_parquet/tile_lat-60.0_-50.0_lon-170.0_-160.0.parquet")
dat

setDT(dat)
summary(dat)
