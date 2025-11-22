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
dt <- readRDS("./projects/examples/data/storms.RDS")
str(dt)
dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1, .N]

dt[round(lat, 2) == -4.95 & round(lon, 2) == 34.05 & month(start) == 1]



£££££££££££££££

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


