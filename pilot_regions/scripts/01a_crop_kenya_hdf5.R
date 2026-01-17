library(data.table)


dt <- readRDS("./projects/examples/data/kenya_imerg_200101_30min.rds")
dt


# Create a unique column for each time
dt[, time_id := paste0("t_", gsub("[: -]", "", datetime))]

# Pivot to wide format
dt_wide <- dcast(dt, lat + lon ~ datetime, value.var = "precip_30min")

# Check
head(dt_wide)
str(dt_wide)



# Melt wide format back to long
id_cols <- c("lat", "lon")
time_cols <- setdiff(names(dt_wide), id_cols)

dt_long <- melt(dt_wide, id.vars = id_cols,
                measure.vars = time_cols,
                variable.name = "datetime",
                value.name = "precip_30min")

# Convert datetime column to POSIXct
dt_long[, datetime := as.POSIXct(datetime, format="%Y-%m-%d %H:%M:%S")]


#############################

library(arrow)
library(dplyr)

# Open the dataset
tbl <- open_dataset("E:/IMERG/trial/IMERG_20150114_Kenya.parquet")

# Filter rows using dplyr verbs
subset <- tbl %>%
  filter(lat >= -5, lat <= 5, lon >= 34, lon <= 42) %>%
  collect()   # collect() pulls the data into memory as a data.frame

# Check
head(subset)

######################################

library(R6)
library(hdf5r)

# Open file
file <- H5File$new("E:/IMERG/30min/3B-HHR.MS.MRG.3IMERG.20150101-S000000-E002959.0000.V06B.HDF5", mode = "r")

# Read lat/lon as vectors
lat <- file[["/Grid/lat"]][]
lon <- file[["/Grid/lon"]][]
lon <- ifelse(lon > 180, lon - 360, lon)  # adjust to -180..180

# Find indices for Kenya
lat_idx <- which(lat >= -5 & lat <= 5)
lon_idx <- which(lon >= 34 & lon <= 42)

# Read only Kenya subset from precipitationCal (3D dataset)
precip_kenya <- file[["/Grid/precipitationCal"]][lat_idx, lon_idx, 1]

# Close file
file$close_all()

library(data.table)

# Read lat/lon subset vectors
lat_kenya <- lat[lat_idx]
lon_kenya <- lon[lon_idx]

# Convert precip_kenya matrix to long format
dt_kenya <- as.data.table(expand.grid(
  lat = lat_kenya,
  lon = lon_kenya
))

# Flatten the precip_kenya matrix to a vector (column-major by default in R)
dt_kenya[, precip := as.vector(precip_kenya)]

# Inspect
head(dt_kenya)

###################################################

library(data.table)
library(hdf5r)
library(arrow)
library(parallel)

############################################################
# USER SETTINGS
############################################################

indir  <- "E:/IMERG/30min/"
outdir <- "E:/IMERG/arrow/"
if (!dir.exists(outdir)) dir.create(outdir)

KENYA <- list(
  lat_min = -5,
  lat_max = 5.5,
  lon_min = 34,
  lon_max = 42
)

############################################################
# SCAN FILES
############################################################

files <- list.files(indir,
                    pattern = "\\.HDF5$",
                    full.names = TRUE)

cat("Found", length(files), "IMERG files\n")


############################################################
# WORKER FUNCTION (robust)
############################################################

read_imerg_kenya <- function(hdf_file) {
  
  tryCatch({
    
    f <- H5File$new(hdf_file, "r")
    
    # ---------- Read coordinate datasets ----------
    lat <- f[["Grid/lat"]]$read()
    lon <- f[["Grid/lon"]]$read()
    
    # Fix longitude 0–360 → −180–180 (IMERG convention)
    lon <- ifelse(lon > 180, lon - 360, lon)
    
    # ---------- Index for Kenya ----------
    lat_idx <- which(lat >= KENYA$lat_min & lat <= KENYA$lat_max)
    lon_idx <- which(lon >= KENYA$lon_min & lon <= KENYA$lon_max)
    
    if (length(lat_idx) == 0 || length(lon_idx) == 0)
      stop("No Kenya indices found")
    
    # ---------- Read precipitation block ----------
    pr_raw <- f[["Grid/precipitationCal"]]$read()
    f$close_all()
    
    pr <- pr_raw[lat_idx, lon_idx, 1]
    pr[pr == -9999.9] <- NA_real_
    
    # ---------- Parse timestamp ----------
    fname <- basename(hdf_file)
    date_str <- substr(fname, 24, 31)       # "20150101"
    time_str <- substr(fname, 34, 39)       # "S000000"
    datetime <- as.POSIXct(paste0(date_str, substr(time_str, 2, 7)),
                           format = "%Y%m%d%H%M%S",
                           tz = "UTC")
    
    # ---------- Build long table ----------
    dt <- data.table(
      lat = rep(lat[lat_idx], times = length(lon_idx)),
      lon = rep(lon[lon_idx], each = length(lat_idx)),
      precip = as.vector(pr),
      datetime = datetime,
      file = fname
    )
    
    list(data = dt, error = NA_character_)
    
  }, error = function(e) {
    list(data = NULL, error = paste("FAILED:", e$message))
  })
}

############################################################
# PARALLEL EXECUTION (Windows-safe)
############################################################

# Create PSOCK cluster
cores <- max(1, detectCores() - 1)
cl <- makeCluster(cores)

# Export objects to workers
clusterExport(cl, c("KENYA", "read_imerg_kenya"))

# Load required libraries in workers
clusterEvalQ(cl, {
  library(data.table)
  library(hdf5r)
})

cat("Cluster started with", cores, "workers\n")

# Run processing
results <- parLapply(cl, files, read_imerg_kenya)

stopCluster(cl)

############################################################
# MERGE RESULTS + REPORT
############################################################

# Extract error list
errors <- sapply(results, function(x) x$error)
ok     <- which(is.na(errors))
bad    <- which(!is.na(errors))

cat("--------------- SUMMARY -----------------\n")
cat("Total files :", length(files), "\n")
cat("Successful  :", length(ok), "\n")
cat("Failed      :", length(bad), "\n")
cat("-----------------------------------------\n")

if (length(bad) > 0) {
  cat("Failed examples:\n")
  print(data.table(file = files[bad], error = errors[bad]))
}

# Merge data.tables
dt_all <- rbindlist(lapply(results[ok], `[[`, "data"))

cat("Final rows:", nrow(dt_all), "\n")

############################################################
# SAVE TO ARROW (ultra fast)
############################################################

outfile <- file.path(outdir, "IMERG_Kenya.arrow")
write_dataset(dt_all, outfile, format = "arrow")

cat("Saved Arrow dataset:", outfile, "\n")

