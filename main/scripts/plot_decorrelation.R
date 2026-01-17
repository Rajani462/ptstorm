# ============================================================
# LOAD PACKAGES
# ============================================================

library(data.table)
library(arrow)          # Read Parquet
library(dplyr)
library(ggplot2)
library(viridis)
library(sf)
library(rnaturalearth)
library(rnaturalearthdata)
library(scales)

source('./source/themes.R')
source('./source/palettes.R')
source('./source/graphics.R')

# ============================================================
# READ PARQUET FILE
# ============================================================

file_path <- "C:/Users/rkpra/Downloads/global_decorrelation_2000_2024.parquet"

df <- read_parquet(file_path)
setDT(df)

# ============================================================
# CLEAN DATA FOR LOG SCALE
# ============================================================

# Remove zero / negative / NA values (log scale requirement)
df <- df[!is.na(decorrelation_hr) & decorrelation_hr > 0]

# Optional: cap extreme values if needed
# df <- df[decorrelation_hr < 360]

# ============================================================
# READ WORLD SHAPEFILE
# ============================================================

world <- ne_countries(scale = "medium", returnclass = "sf")

# ============================================================
# PLOT GLOBAL MAP (LOG SCALE)
# ============================================================

ggplot() +
  geom_tile(data = df, aes(x = lon, y = lat, fill = decorrelation_hr)) +
  geom_sf(data = world, fill = NA, color = "white", linewidth = 0.3, inherit.aes = FALSE) +
  scale_fill_viridis_c(option = "magma", trans = "log10",  
    name = "Decorrelation time (hours)", breaks = c(1, 10, 100), labels = c("1", "10", "100")) +
  coord_sf(crs = 4326, expand = FALSE) +
  labs(title = "Global Decorrelation Time (2000–2024)", x = "Longitude", y = "Latitude") +
  theme_small +
  theme(panel.grid = element_blank(), legend.position = "right")


# ============================================================
# SAVE FIGURE
# ============================================================

ggsave("./projects/global/fig/global_decorrelation_map_log.png",width = 10.5, height = 5.1, units = "in", dpi = 300)

