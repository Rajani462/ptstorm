library(data.table)
library(raster)
library(rnaturalearth)
#library(parallel)
library(ggplot2)
library(viridis)
library(dplyr)
#library(reshape)
#library(terra)
library(RColorBrewer)
library(sf)
library(arrow)

#dt <- fread("./data/global_decorrel_thres_0.1_map_2000_2024.csv")
#dt <-  read_parquet("~/R_projects/ptstorm/data/precip_global_stat_2000_2005.parquet")
# dt <-  read_parquet("~/R_projects/ptstorm/data/diag_dual_tile_lat0.0_10.0_lon60.0_70.0.parquet")
# dt <-  read_parquet("C:/Users/rkpra/Downloads/diag_dual_tile_lat0.0_10.0_lon60.0_70.0.parquet")
dt <-  read_parquet("C:/Users/rkpra/Downloads/storms_2000_2001_India_IO.parquet")

setDT(dt)
summary(dt)

dt_unique <- unique(dt, by = c("lat", "lon"))
dt[lat == "-9.95" & lon == "60.05"]


world <- ne_coastline(scale = "medium", returnclass = "sf")

# 2. Create the spatial plot
ggplot() +
  geom_tile(data = dt_unique, aes(x = lon, y = lat, fill = total_rain_mm)) +
  geom_sf(data = world, color = "white", size = 0.15, fill = NA) +
  scale_fill_viridis_c(option = "plasma") +
  coord_sf(xlim = c(60, 100), ylim = c(-10, 40), expand = FALSE) +  # use coord_sf
  theme_minimal() +
  labs(
    title = "Spatial Distribution of Features",
    x = "Longitude",
    y = "Latitude",
    fill = "Total Rain (mm)"
  ) +
  theme(
    strip.text = element_text(size = 8, face = "bold"),
    axis.text = element_text(size = 6)
  )







# Assuming your data table is named 'dt'
# 1. Convert to long format (keeping lat and lon as dimensions)
dt_long <- dt %>%
  pivot_longer(
    cols = -c(lat, lon), 
    names_to = "feature", 
    values_to = "value"
  )

setDT(dt_long)

world <- ne_coastline(scale = "medium", returnclass = "sf")

# 2. Create the spatial plot
ggplot(dt, aes(x = lon, y = lat, fill = max_intensity)) +
  geom_tile() +  # geom_raster is faster than geom_tile for regular grids
  #facet_wrap(~feature, scales = "free") +  # 'free' allows each feature to have its own color scale range
  scale_fill_viridis_c(option = "plasma") + # High-contrast color scale
  coord_equal() + # Ensures spatial aspect ratio is 1:1
  geom_sf(data = world, color = "white", size = 0.15, fill = NA) +
  coord_sf(xlim = c(-180, 180), ylim = c(-60, 60)) + 
  theme_minimal() +
  labs(
    title = "Spatial Distribution of Features",
    x = "Longitude",
    y = "Latitude",
    fill = "Value") + 
  theme(strip.text = element_text(size = 8, face = "bold"),
    axis.text = element_text(size = 6))



world <- ne_coastline(scale = "medium", returnclass = "sf")

ggplot(dt, aes(x = lon, y = lat, fill = max_intensity)) +
  geom_tile() +   # safer for irregular grids
  scale_fill_viridis_c(option = "plasma") +
  
  geom_sf(data = world, inherit.aes = FALSE,
          color = "black", size = 0.15, fill = NA) +
  
  coord_sf(xlim = c(-180, 180), ylim = c(-60, 60), expand = FALSE) +
  
  theme_minimal() +
  labs(
    title = "Spatial Distribution of Features",
    x = "Longitude",
    y = "Latitude",
    fill = "Value"
  ) +
  theme(
    strip.text = element_text(size = 8, face = "bold"),
    axis.text = element_text(size = 6)
  )










# Normalize data to 0-1 range within each feature
dt_norm <- dt_long[, value_norm := (value - min(value)) / (max(value) - min(value)), by = feature]

ggplot(dt_norm, aes(x = lon, y = lat, fill = value_norm)) +
  geom_tile() +
  facet_wrap(~feature) + 
  scale_fill_viridis_c(option = "plasma", labels = scales::label_percent()) +
  coord_fixed() + # This will work now because scales are "fixed"
  theme_minimal() +
  labs(
    title = "Spatial Distribution (Normalized 0-100%)",
    fill = "Relative Value"
  )



















# Create custom bins
dt <- dt %>%
  mutate(hour_bins = cut(decorrelation_hr, 
                         breaks = c(0, 5, 10, 15, 20, 24, 50, 100, 300, 350, Inf),
                         labels = c("0-5", "5-10", "10-15", "15-20", "20-24", 
                                    "24-50", "50-100", "100-300", "300-350", ">350"),
                         include.lowest = TRUE))


world <- ne_coastline(scale = "medium", returnclass = "sf")

ggplot(dt) +
  geom_raster(aes(x = lon, y = lat, fill = hour_bins)) +
  scale_fill_manual(
    values = c(
      "0-5" = "#440154", "5-10" = "#3b528b", "10-15" = "#21908c", 
      "15-20" = "#5dc963", "20-24" = "#fde725", "24-50" = "#febd2a", 
      "50-100" = "#f48849", "100-300" = "#db5c68", "300-350" = "#9b179f", 
      ">350" = "#ff0000"
    ),
    na.value = "transparent"
  ) +
  geom_sf(data = world, color = "black", size = 0.2, fill = NA) +
  coord_sf(xlim = c(-180, 180), ylim = c(-60, 60)) +
  theme_minimal() +
  labs(fill = "Hours", x = "", y = "") +
  
  # --- THIS PART FORCES THE SINGLE ROW ---
  guides(fill = guide_legend(
    nrow = 1, 
    label.position = "bottom",
    title.position = "left",
    keywidth = unit(1.2, "cm") # Adjust this if the labels overlap
  )) +
  
  theme(
    legend.position = "bottom",
    legend.text = element_text(size = 8),
    legend.title = element_text(size = 9, face = "bold")
  )



# Define more granular breaks for the 0-15h range
dt <- dt %>%
  mutate(hour_bins = cut(decorrelation_hr, 
                         breaks = c(0, 0.5, 1, 3, 6, 9, 12, 15, 24, 50, 100, 300, 360),
                         labels = c("0-0.5", "0.5-1", "1-3", "3-6", "6-9", "9-12", 
                                    "12-15", "15-24", "24-50", "50-100", "100-300", ">300"),
                         include.lowest = TRUE))

# 2. Update color palette (12 colors total now)
# We use a very dark/muted color for the <1 hour pixels to show contrast
my_colors <- c(
  "0-0.5"   = "#1a1a1a", # Near black
  "0.5-1"   = "#440154", # Darkest Purple
  "1-3"     = "#482878", 
  "3-6"     = "#3e4989", 
  "6-9"     = "#31688e", 
  "9-12"    = "#26828e", 
  "12-15"   = "#1f9e89", 
  "15-24"   = "#35b779", 
  "24-50"   = "#b5de2b", 
  "50-100"  = "#fde725", 
  "100-300" = "#f89441", 
  ">300"    = "#e5243b"
)

# 3. Plot
world <- ne_coastline(scale = "medium", returnclass = "sf")

ggplot(dt) +
  geom_raster(aes(x = lon, y = lat, fill = hour_bins)) +
  scale_fill_manual(values = my_colors, na.value = "transparent") +
  geom_sf(data = world, color = "white", size = 0.15, fill = NA) +
  coord_sf(xlim = c(-180, 180), ylim = c(-60, 60)) +
  theme_minimal() +
  labs(fill = "Hours", x = "", y = "") +
  guides(fill = guide_legend(
    nrow = 1, 
    label.position = "bottom",
    title.position = "top",
    keywidth = unit(0.7, "cm"), # Slightly narrower to fit 12 bins
    keyheight = unit(0.3, "cm")
  )) +
  theme(
    legend.position = "bottom",
    legend.text = element_text(size = 6.5), # Smaller text to prevent overlap
    legend.title = element_text(size = 8, face = "bold", hjust = 0.5),
    panel.grid = element_blank()
  )


ggsave("~/R_projects/ptstorm/projects/global/fig/plot_spat_decorre_hour_0.01_thres.png", width = 12.5, height = 6.9, 
       units = "in", dpi = 600)


library(viridis)

# Filter the data correctly
plot_data <- dt[dt$decorrelation_hr >= 100 & !is.na(dt$decorrelation_hr), ]

ggplot(plot_data) +
  # Fixed the fill = mapping here
  geom_raster(aes(x = lon, y = lat, fill = decorrelation_hr)) + 
  scale_fill_viridis(option = "magma") + # Using 'magma' to make the red/yellow spikes pop
  geom_sf(data = world, color = "green", linewidth = 0.15, fill = NA) +
  coord_sf(xlim = c(-180, 180), ylim = c(-60, 60)) +
  theme_minimal() +
  labs(title = "Regions with Decorrelation > 300 Hours",
       fill = "Hours", x = "", y = "") +
  theme(
    legend.position = "bottom",
    panel.background = element_rect(fill = "white"), # Dark background helps see small points
    panel.grid = element_blank()
  )


# Function to find closest pixel
find_pixel <- function(target_lat, target_lon) {
  dt %>% 
    mutate(dist = (lat - target_lat)^2 + (lon - target_lon)^2) %>%
    slice_min(dist, n = 1)
}

library(dplyr)
library(purrr)

# 1. Your defined list of locations
target_pixels <- list(
  c(20.00, 90.00, "Northern_Bay_of_Bengal"),
  c(7.00, -80.00, "Panama_Bight_ITCZ"),
  c(-45.00, -75.00, "Southern_Chile_Coast"),
  c(-3.00, -60.00, "Central_Amazon"),
  c(0.00, 25.00, "Congo_Basin"),
  c(50.00, -30.00, "N_Atlantic_Storm_Track"),
  c(15.00, 105.00, "Indochina_Peninsula"),
  c(-25.00, 125.00, "W_Australian_Desert"),
  c(20.00, 10.00, "Central_Sahara"),
  c(-55.00, -10.00, "Southern_Ocean_Open"),
  c(-25.00, -100.00, "SE_Pacific_Dry_Zone"),
  c(-15.00, 150.00, "South_Pacific_Artifact")
)

# 2. Function to find the value at the closest grid point
extract_point_data <- function(px_info, dataframe) {
  target_lat <- as.numeric(px_info[1])
  target_lon <- as.numeric(px_info[2])
  name       <- px_info[3]
  
  # Find the row with the minimum Euclidean distance to target lat/lon
  # This handles the case where the grid isn't exactly at the round numbers
  match <- dataframe %>%
    mutate(dist = (lat - target_lat)^2 + (lon - target_lon)^2) %>%
    slice_min(dist, n = 1) %>%
    mutate(location_name = name, 
           target_lat = target_lat, 
           target_lon = target_lon) %>%
    select(location_name, target_lat, target_lon, actual_lat = lat, actual_lon = lon, decorrelation_hr)
  
  return(match)
}

# 3. Execute extraction and view results
extracted_summary <- map_dfr(target_pixels, ~extract_point_data(.x, dt))

print(extracted_summary)


library(dplyr)

# We will create a list of locations based on the ACTUAL data values
target_summary <- rbind(
  # 1. Extreme Hotspot (The highest value in the Bay of Bengal region)
  dt %>% filter(lat > 10, lat < 25, lon > 80, lon < 100) %>% 
    slice_max(decorrelation_hr, n = 1) %>% mutate(Label = "Peak_Bay_of_Bengal"),
  
  # 2. High Persistence (Something in the 100-300 range)
  dt %>% filter(decorrelation_hr > 100, decorrelation_hr < 300) %>% 
    head(1) %>% mutate(Label = "High_Persistence_Zone"),
  
  # 3. Daily Cycle (Exactly 24 hours)
  dt %>% filter(decorrelation_hr == 24) %>% 
    head(1) %>% mutate(Label = "Exact_24h_Cycle"),
  
  # 4. Moderate (12-15 range)
  dt %>% filter(decorrelation_hr >= 12, decorrelation_hr <= 15) %>% 
    head(1) %>% mutate(Label = "Moderate_Persistence"),
  
  # 5. The "Fast" range (3-6 range)
  dt %>% filter(decorrelation_hr >= 3, decorrelation_hr <= 6) %>% 
    head(1) %>% mutate(Label = "Fast_Decay_Storms"),
  
  # 6. The "Ultra-Fast" range (0.5-1 range)
  dt %>% filter(decorrelation_hr >= 0.5, decorrelation_hr <= 1.0) %>% 
    head(1) %>% mutate(Label = "Ultra_Fast_Decay"),
  
  # 7. The Artifact (The 360h limit)
  dt %>% filter(decorrelation_hr == 360) %>% 
    head(1) %>% mutate(Label = "Max_Limit_Artifact")
) %>% select(Label, lat, lon, decorrelation_hr)

print(target_summary)




dt[dt$decorrelation_hr >= 350 & !is.na(dt$decorrelation_hr), ]










