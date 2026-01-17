library(getPass)
library(dplyr)
library(stringr)
library(xml2)
library(RCurl)
library(XML)
library(stringr)
library(plyr)
library(rvest)
library(curl)


#'GPM_IMERG data downloader_download IMERG_F hourly data ------------------------------------------------------------------
#' 
#'
#' Function for downloading GPM IMERG-F HDF5 files.
#'
#' @param destination a character string with the path where the downloaded file is saved.
#' @param start_year numeric. Start year should be between 2000-2020.
#' @param end_year numeric. End year should be between 2000-2020, and should be greater or equal to start year.
#' @note user must \href{"https://wiki.earthdata.nasa.gov/display/EL/How+To+Register+For+an+EarthData+Login+Profile"}{Create an Earthdata account} and \href{https://disc.gsfc.nasa.gov/earthdata-login}{Link GES DISC}

# download IMERG half_hourly products in HDF5 -----------------------------

download_imerghh <- function(destination, start_year, end_year){
  if (!is.character(destination)) stop ("destination should be a character string.")
  if (!(is.numeric(start_year) & is.numeric(end_year))) stop ("start_year and end_year should be numeric.")
  if ((!any(start_year == 2000:2020)) | (!any(end_year == 2000:2020)) | !(end_year >= start_year)){
    stop("Error: start_year and end_year should be between 2000-2020, and end_year should be greater or equal to start_year")
  }
  username <- getPass("Enter the username: ") %>% URLencode(reserved = TRUE)
  password <- getPass("Enter the password: ") %>% URLencode(reserved = TRUE)
  for (year in start_year:end_year){
    if (year == 2000){
      start_day <- 153
      end_day <- 366
    } else if (year == 2004|2008|2012|2016|2020){
      start_day <- 1
      end_day <- 366 
    } else { 
      start_day <- 1
      end_day <- 365
    }
    for (day in start_day:end_day){
      base_url <- paste0("https://gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/", year, "/", str_pad(day, 3, pad = "0"), "/")
      page <- read_html(base_url)
      raw_list <- page
      links <- html_nodes(raw_list, "a") %>% 
        html_attr("href") %>% 
        str_subset("\\.HDF5$")
      #username <- getPass("Enter the username: ") %>% URLencode(reserved = TRUE)
      #password <- getPass("Enter the password: ") %>% URLencode(reserved = TRUE)
      file_url_base <- paste0("https://", username, ":", password, "@", "gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/", year, "/", str_pad(day, 3, pad = "0"), "/")
      
      url_download <- str_c(file_url_base, links)
      for (i in seq_along(url_download)) {
        fname <- str_c(destination, links[i])
        if (!file.exists(fname)) {
          #download.file(url_download[i], fname, mode = "wb")
          curl_download(url_download[i], fname, mode = "wb") #fo linux
          #Sys.sleep(1)
        }
      }
    }
  }
}


# Test the function -------------------------------------------------------

#destin <- "C:/Users/rkpra/OneDrive/Documents/R_projects/GPM_IMERG/data/raw/"#
destin <- "~/shared/data_downloads/imergv07_hourly/"#
destin <- "~/shared/data_downloads/imerg07_2015_20/"

download_imerghh(destin, 2001, 2001)


###################

#destin <- "~/shared/data_downloads/imergv07_hourly/"
#download_imerghh_parallel(destin, 2011, 2019, 9)

destin <- "~/R_projects/ptstorm/database/raw/download_trial/"
download_imerghh_parallel(destin, 2011, 2019, 9)





ailed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S093000-E095959.0570.V07B.HDF5
Failed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S100000-E102959.0600.V07B.HDF5
Failed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S100000-E102959.0600.V07B.HDF5
Failed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S103000-E105959.0630.V07B.HDF5
Failed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S103000-E105959.0630.V07B.HDF5
Failed to download: https://rkpradhan462:Rkpradhan462@gpm1.gesdisc.eosdis.nasa.gov/data/GPM_L3/GPM_3IMERGHH.07/2011/001/3B-HHR.MS.MRG.3IMERG.20110101-S110000-E112959.0660.V07B.HDF5