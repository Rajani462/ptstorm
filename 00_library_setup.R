# Set user library path
user_lib <- Sys.getenv("R_LIBS_USER", unset = "~/R/library")
dir.create(user_lib, showWarnings = FALSE, recursive = TRUE)
.libPaths(user_lib)

# Function to install and load missing packages
install_if_missing <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    install.packages(pkg, repos = "https://cloud.r-project.org", lib = user_lib)
  }
  library(pkg, character.only = TRUE, lib.loc = user_lib)
}

# List of all packages your scripts need
packages <- c(
  "getPass",
  "dplyr",
  "stringr",
  "xml2",
  "RCurl",
  "XML",
  "rvest",
  "curl",
  "foreach",
  "doParallel"
)

# Install/load all packages
invisible(lapply(packages, install_if_missing))

cat("All required packages are installed and loaded.\n")
