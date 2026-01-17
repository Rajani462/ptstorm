library(terra)
library(parallel)

# Define input and output directories
#input_dir <- "~/shared/data_downloads/hdf5_to_nc/" #test with 48 files
input_dir <- "C:/Users/rkpra/OneDrive/Documents/R_projects/ptstorm/database/raw/imergv07_200509/" #main directory contain files
output_dir <- "C:/Users/rkpra/OneDrive/Documents/R_projects/ptstorm/database/pre_processed/"

# Ensure output directory exists
if (!dir.exists(output_dir)) dir.create(output_dir)

# List all input files
input_files <- list.files(input_dir, pattern = "\\.nc$", full.names = TRUE)

# Define the processing function
process_file <- function(file) {
  tryCatch({
    # Read the specified variable
    dat <- rast(file, subds = "/Grid/precipitation")
    
    # Assign CRS
    crs(dat) <- "EPSG:4326"
    
    # Flip data along the latitude axis
    flip_dat <- rev(dat)
    
    # Generate output file name
    output_file <- file.path(output_dir, basename(file))
    
    # Write the flipped data to NetCDF
    writeCDF(
      t(flip_dat), output_file, overwrite = TRUE, varname = "precip", compression = 4,
      longname = "Complete merged microwave-infrared (gauge-adjusted)", unit = "mm/hr"
    )
    
    return(output_file)
  }, error = function(e) {
    message("Error processing file: ", file, "\n", e)
    return(NULL)
  })
}

# Set up parallel cluster
numCores <- detectCores() - 1  # Leave one core free
cl <- makeCluster(numCores)

# Export necessary variables and libraries to the workers
clusterExport(cl, varlist = c("input_files", "output_dir", "process_file"))
clusterEvalQ(cl, library(terra))

results <- parLapply(cl, input_files, process_file)

# Stop the cluster
stopCluster(cl)

# Check results
cat("Processing complete. Processed files:\n")
print(results)