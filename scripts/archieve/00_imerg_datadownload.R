library(dplyr)
library(stringr)
library(xml2)
library(RCurl)
library(XML)
library(rvest)
library(curl)
library(foreach)
library(doParallel)

# Read username and password from environment variables
username <- Sys.getenv("IMERG_USER")
password <- Sys.getenv("IMERG_PASS")

if (username == "" || password == "") {
  stop("IMERG_USER and IMERG_PASS environment variables must be set before running the script.")
}

# Encode for URL
username <- URLencode(username, reserved = TRUE)
password <- URLencode(password, reserved = TRUE)

download_imerghh_parallel <- function(destination, start_year, end_year, num_cores = detectCores() - 1) {
  if (!is.character(destination)) stop("destination should be a character string.")
  if (!(is.numeric(start_year) & is.numeric(end_year))) stop("start_year and end_year should be numeric.")
  if ((!any(start_year == 2000:2024)) | (!any(end_year == 2000:2024)) | !(end_year >= start_year)) {
    stop("Error: start_year and end_year should be between 2000-2024, and end_year should be greater or equal to start_year")
  }
  
  # Register parallel backend
  registerDoParallel(num_cores)
  
  # Parallel loop over years
  foreach(year = start_year:end_year, .combine = 'c', .packages = c("stringr", "xml2", "rvest", "curl", "dplyr")) %dopar% {
    if (year == 2000) {
      start_day <- 153
      end_day <- 366
    } else if (year %in% c(2004, 2008, 2012, 2016, 2020, 2024)) {
      start_day <- 1
      end_day <- 366
    } else {
      start_day <- 1
      end_day <- 365
    }
    
    foreach(day = start_day:end_day) %do% {
      base_url <- paste0(
        "https://gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/", 
        year, "/", str_pad(day, 3, pad = "0"), "/"
      )
      
      page <- tryCatch(
        read_html(base_url), 
        error = function(e) { message("Error accessing: ", base_url); return(NULL) }
      )
      if (is.null(page)) next
      
      links <- html_nodes(page, "a") %>% 
        html_attr("href") %>% 
        str_subset("\\.HDF5$")
      
      file_url_base <- paste0(
        "https://", username, ":", password, "@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/", 
        year, "/", str_pad(day, 3, pad = "0"), "/"
      )
      
      url_download <- str_c(file_url_base, links)
      foreach(i = seq_along(url_download)) %do% {
        fname <- file.path(destination, links[i])
        if (!file.exists(fname)) {
          tryCatch({
            curl_download(url_download[i], fname, mode = "wb")
          }, error = function(e) {
            message("Failed to download: ", url_download[i])
          })
        }
      }
    }
  }
  
  stopImplicitCluster()
}

destin <- "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/data/raw/imergv07/"
download_imerghh_parallel(destin, 2023, 2024, 120)
