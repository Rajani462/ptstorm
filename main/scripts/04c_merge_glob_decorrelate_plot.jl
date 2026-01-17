# for all tiles/global Map
using Parquet2
using DataFrames
using Statistics
using Plots, HTTP, JSON
using Glob

# Load Parquet Data ----------------------------
#global_parquet = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/global_decorrelation_2000_2024.parquet"
global_parquet = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/global_decorrelation_2000_2024.parquet"
df = DataFrame(Parquet2.Dataset(global_parquet))

# BUILD GLOBAL GRID----------------------------
lat_vals = sort(unique(df.lat))
lon_vals = sort(unique(df.lon))

n_lat = length(lat_vals)
n_lon = length(lon_vals)

println("Global grid size = $n_lat × $n_lon")

lat_index = Dict(lat_vals[i] => i for i in 1:n_lat)
lon_index = Dict(lon_vals[j] => j for j in 1:n_lon)

grid = fill(NaN, n_lat, n_lon)

for row in eachrow(df)
    i = lat_index[row.lat]
    j = lon_index[row.lon]
    grid[i, j] = row.decorrelation_hr
end

# PLOT  ----------------------------
p = heatmap(
    lon_vals,
    lat_vals,
    grid;
    #xlabel = "Longitude",
    #ylabel = "Latitude",
    #color = :viridis,
    title = "Quantile-Based Decorrelation Time (hours)",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    xlims = (minimum(lon_vals), maximum(lon_vals)), 
    ylims = (minimum(lat_vals), maximum(lat_vals)),
    dpi = 300, 
    size = (1000, 500)
)

display(p)


# --- 3. Create Base Heatmap ---
# p = heatmap(lon_vals, lat_vals, grid', 
#             aspect_ratio = :equal, 
#             color = :balance,           # Good for temperature (Blue/White/Red)
#             clims = (-50, 50),          # Keeps 0°C at the center (white)
#             xlims = (minimum(lon), maximum(lon)),
#             ylims = (minimum(lat_sorted), maximum(lat_sorted)),
#             title = "ERA5 Temperature (2000)",
#             xlabel = "Longitude", 
#             ylabel = "Latitude",
#             colorbar_title = "°C",
#             size = (1000, 500))

# --- 4. Overlay Coastlines (The "Reliable" Way) ---
url = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_coastline.geojson"
resp = HTTP.get(url)
coast_data = JSON.parse(String(resp.body))

for feature in coast_data["features"]
    geom = feature["geometry"]
    coords = geom["coordinates"]
    
    if geom["type"] == "LineString"
        plot!(p, [c[1] for c in coords], [c[2] for c in coords], color=:White, lw=0.1, label="")
    elseif geom["type"] == "MultiLineString"
        for line in coords
            # Filter to ensure we are plotting coordinate pairs
            if line[1] isa AbstractVector
                plot!(p, [c[1] for c in line], [c[2] for c in line], color=:black, lw=0.7, label="")
            end
        end
    end
end

# --- 5. Display and Save ---
display(p)
savefig("fig/global_decorrelation_map_2000_2024.png")

######################################################################


# for all tiles/global Map
using Parquet2
using DataFrames
using Statistics
using Plots, HTTP, JSON
using Glob

# Load Parquet Data ----------------------------
#global_parquet = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/global_decorrelation_2000_2024.parquet"
# global_parquet = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/global_decorrelation_2000_2024.parquet"
# df = DataFrame(Parquet2.Dataset(global_parquet))

# 1. Define the directory path
#path = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/decorrel_tiles_thres_0.1_2000_2024/"
#path = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/decorrel_tiles_thres_0.2_2000_2024/"
#path = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/decorrel_tiles_thres_0.01_2000_2024/"
path = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm/results/decorrel_tiles_thres_0.2_2000_2024/"

# 2. Get a list of all parquet files in that folder
# 'glob' is great for pattern matching (e.g., all files ending in .parquet)
files = glob("*.parquet", path)

# 3. Read all files into an array of DataFrames
dfs = [DataFrame(Parquet2.Dataset(f)) for f in files]

# 4. Combine them into one single DataFrame
df = vcat(dfs..., cols=:union)



# BUILD GLOBAL GRID----------------------------
lat_vals = sort(unique(df.lat))
lon_vals = sort(unique(df.lon))

n_lat = length(lat_vals)
n_lon = length(lon_vals)

println("Global grid size = $n_lat × $n_lon")

lat_index = Dict(lat_vals[i] => i for i in 1:n_lat)
lon_index = Dict(lon_vals[j] => j for j in 1:n_lon)

grid = fill(NaN, n_lat, n_lon)

for row in eachrow(df)
    i = lat_index[row.lat]
    j = lon_index[row.lon]
    grid[i, j] = row.decorrelation_hr
end

# PLOT  ----------------------------
p = heatmap(
    lon_vals,
    lat_vals,
    grid;
    #xlabel = "Longitude",
    #ylabel = "Latitude",
    #color = :viridis,
    title = "Threshold-Based (0.1) Decorrelation Time (2000-2001)",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    xlims = (minimum(lon_vals), maximum(lon_vals)), 
    ylims = (minimum(lat_vals), maximum(lat_vals)),
    dpi = 300, 
    size = (1000, 500)
)

display(p)

p = heatmap(
    lon_vals,
    lat_vals,
    grid;
    #color = :viridis,
    clims = (0, 30), # This forces the color scale to map 24+ to the brightest color
    title = "Threshold-Based (0.1) Decorrelation Time (2000-2024)(Capped at 30h)",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    dpi = 300, 
    size = (1000, 500)
)

display(p)

describe(df, :min, :q25, :mean, :median, :q75, :max)

url = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_coastline.geojson"
resp = HTTP.get(url)
coast_data = JSON.parse(String(resp.body))

for feature in coast_data["features"]
    geom = feature["geometry"]
    coords = geom["coordinates"]
    
    if geom["type"] == "LineString"
        plot!(p, [c[1] for c in coords], [c[2] for c in coords], color=:White, lw=0.5, label="")
    elseif geom["type"] == "MultiLineString"
        for line in coords
            # Filter to ensure we are plotting coordinate pairs
            if line[1] isa AbstractVector
                plot!(p, [c[1] for c in line], [c[2] for c in line], color=:black, lw=0.7, label="")
            end
        end
    end
end

# --- 5. Display and Save ---
display(p)
savefig("fig/global_decorrel_thres_0.1_map_2000_2024.png")
# Save the DataFrame to a CSV
using CSV
Parquet.write_parquet("global_decorrel_thres_0.2_map_2000_2024.parquet", df)
#CSV.write("global_decorrel_thres_0._map_2000_2024.csv", df)
CSV.write("global_decorrel_thres_0.2_map_2000_2024.csv", df)
##################################################

describe(df)
describe(df, :min, :q25, :mean, :median, :q75, :max)
# This returns a new DataFrame with only the low values
df_low = subset(df, :decorrelation_hr => ByRow(x -> !ismissing(x) && x < 4))

# To see the first few rows of the result:
first(df_low, 10)

using Plots

# Plotting the pixels that have decorrelation < 3 hrs
scatter(df_low.lon, df_low.lat, 
        zcolor=df_low.decorrelation_hr, 
        markersize=1, 
        markerstrokewidth=0,
        color=:viridis,
        title="Pixels with Decorrelation < 3 Hours",
        xlabel="Longitude", ylabel="Latitude",
        colorbar_title="Hours")



target_lat = -4.95
target_lon = 34.05
tol = 0.05  # half the grid size

df_pixel = subset(df, 
    #:decorrelation_hr => ByRow(x -> !ismissing(x) && x < 4),
    :lat => ByRow(l -> abs(l - target_lat) <= tol),
    :lon => ByRow(l -> abs(l - target_lon) <= tol)
)


decorr_1_df = filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr < 1, df)
filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr < 2, df)
decorr_360_df = filter(row -> row.decorrelation_hr == 360, df)

filter(row -> row.decorrelation_hr == 0.5, df)

filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr < 0.5, df)

decorr_100_df = filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr >= 100, df)

decorr_300_df = filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr > 300, df)
decorr_350_df = filter(row -> !ismissing(row.decorrelation_hr) && row.decorrelation_hr > 350, df)
decorr_360_df = filter(row -> row.decorrelation_hr == 360, df)

first(decorr_350_df, 38)
first(decorr_300_df, 27)
first(decorr_360_df, 35)
# Create a masked version of the grid
grid_high = [x > 100 ? x : NaN for x in grid]

heatmap(
    lon_vals,
    lat_vals,
    grid_high;
    color = :inferno,           # A high-contrast color palette
    clims = (350, 360),         # Focus the color scale on the 350-360 range
    title = "Extreme Persistence Hotspots (>350h)",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    xlims = (-180, 180),        # Optional: ensure global view
    ylims = (-60, 60),
    dpi = 300, 
    size = (1000, 500)
)



using Plots

# 1. Define your explicit "breakpoints"
my_ticks = [0, 5, 10, 15, 20, 24, 50, 100, 300, 360]

p = heatmap(
    lon_vals,
    lat_vals,
    grid;
    color = :turbo,                 # High contrast palette to see transitions
    clims = (0, 360),               # Map the full range
    
    # 2. Set the colorbar to show exactly your values
    colorbar_ticks = (my_ticks, string.(my_ticks)),
    
    title = "Decorrelation Time (Hours) - Custom Scale",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    dpi = 300, 
    size = (1000, 500)
)
display(p)

using Plots

# 1. Define your explicit boundaries
explicit_values = [1, 5, 10, 15, 24, 50, 100, 200, 360]

# 2. Transform the grid and the ticks using log1p (handles 0 values safely)
using Plots

# 1. Define the specific values you want to see on the bar
explicit_values = [1, 5, 10, 15, 24, 50, 100, 200, 360]

# 2. Transform the grid and the ticks using log1p (handles 0 values safely)
heatmap(
    lon_vals,
    lat_vals,
    log1p.(grid);                # Transform the data
    color = :turbo,
    clims = (log1p(0), log1p(360)),
    
    # 3. Force the labels to show the original hours
    colorbar_ticks = (log1p.(explicit_values), string.(explicit_values)),
    
    title = "Decorrelation Time (Hours) - Log Scaled",
    colorbar_title = "Hours",
    aspect_ratio = :equal,
    size = (1200, 600)
)


# Plot log-transformed data to spread out the 0-24 range
heatmap(
    lon_vals,
    lat_vals,
    log1p.(grid); # log(1 + x) to handle 0s
    color = :viridis,
    
    # Map the log-ticks back to original labels
    colorbar_ticks = (log1p.(my_ticks), string.(my_ticks)),
    
    clims = (log1p(0), log1p(360)),
    title = "Decorrelation Time (Log-Spaced Scale)",
    aspect_ratio = :equal,
    size = (1000, 500)
)
######################################################################

# Assuming 'all_tiles' is the list of 432 coordinates you used to submit the array
# and 'existing_files' is your 430-element vector

function find_missing(all_tiles, existing_files)
    # Convert existing file paths to just the base filename for comparison
    existing_filenames = basename.(existing_files)
    
    missing_indices = Int[]
    
    for (i, tile) in enumerate(all_tiles)
        # Check if any existing filename contains the coordinates for this tile
        # Adjust the search string to match your tile coordinate format
        coord_string = "lat$(tile.latmin)_$(tile.latmax)_lon$(tile.lonmin)_$(tile.lonmax)"
        
        if !any(occursin.(coord_string, existing_filenames))
            push!(missing_indices, i)
        end
    end
    return missing_indices
end

missing_ids = find_missing(your_tile_list, your_430_vector)
println("Missing Slurm Array IDs: ", missing_ids)