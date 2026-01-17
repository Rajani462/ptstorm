############################################################
# Global Storm Extraction (SLURM Array Ready)
# Each array task processes one tile
# Years-based slicing included
# Robust Zarr handling + RP clipping (3-24 hr)
############################################################

using Zarr, Dates, DataFrames, Parquet2, Statistics
using Base.Threads, ProgressMeter, Glob, Logging

# =========================================================
# 1. PATHS & SETTINGS
# =========================================================

base_dir      = "/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm"
tiles_dir     = joinpath(base_dir, "data/pre_processed/precip/imergv07/tiles_2000_2024_zarr")
decorrel_dir  = joinpath(base_dir, "results/decorrel_tiles_thres_0.2_2000_2024")
output_base   = joinpath(base_dir, "results/global_storm_tiles_2023_2024_3")

SCALE_FACTOR  = 0.5     # mm/hr → mm per 30 min
RAIN_THRESHOLD= 0.1     # mm per 30 min
FILL_VALUE    = -4999.95
timestep_hr   = 0.5

# =========================================================
# 2. YEARS TO PROCESS
# =========================================================

start_year = 2000
end_year   = 2024
daysinyear(y) = isleapyear(y) ? 366 : 365

years_before = 2000:(start_year-1)
days_before_start = isempty(years_before) ? 0 : sum(daysinyear.(years_before))

days_in_chunk = sum(daysinyear.(start_year:end_year))
steps_per_day = Int(24 / timestep_hr)

t_start = days_before_start * steps_per_day + 1
t_end   = t_start + days_in_chunk * steps_per_day - 1

# =========================================================
# 3. HELPER FUNCTIONS
# =========================================================

# Robust Zarr opener
function safe_open_zarray(path)
    store = DirectoryStore(path)
    arr = ZArray(store)
    if arr === nothing || isempty(arr)
        error("Zarr array at $path is empty or missing")
    end
    return arr
end

# =========================================================
# 4. LOAD GLOBAL DECORRELATION PARAMETERS
# =========================================================

println("📥 Loading decorrelation parameters...")

param_files = glob("tile_*.parquet", decorrel_dir)
df_params = DataFrame()
for f in param_files
    append!(df_params, DataFrame(Parquet2.Dataset(f)))
end

println("Loaded $(nrow(df_params)) pixels with decorrelation estimates.")

# Build lookup table: (lat,lon) => RP steps (clipped 3–24 hr)
rp_lookup = Dict{Tuple{Float64,Float64}, Int}()
for r in eachrow(df_params)
    if !isnan(r.decorrelation_hr)
        rp_clipped = clamp(r.decorrelation_hr, 3.0, 24.0)
        rp_steps   = max(1, round(Int, rp_clipped / timestep_hr))
        rp_lookup[(round(r.lat,digits=4), round(r.lon,digits=4))] = rp_steps
    end
end

df_params = nothing
GC.gc()

# =========================================================
# 5. CORE TILE PROCESSOR
# =========================================================

function process_tile_global(tile_path, rp_lookup)
    # Load Zarr arrays
    z_precip = safe_open_zarray(tile_path)
    lats     = safe_open_zarray(joinpath(tile_path, "lat"))[:]
    lons     = safe_open_zarray(joinpath(tile_path, "lon"))[:]
    raw_times = safe_open_zarray(joinpath(tile_path, "time"))[:]

    # Adjust t_end if needed
    global t_end = min(t_end, length(raw_times))
    times = unix2datetime.(raw_times[t_start:t_end])

    results_threads = [Vector{NamedTuple}() for _ in 1:nthreads()]
    p = Progress(length(lats), desc="Tile $(basename(tile_path))")

    for i in 1:length(lats)
        lat_val = round(lats[i], digits=4)

        # Read full row as Array to avoid Zarr internal indexing issues
        row_data = try
            Array(z_precip[i, :, t_start:t_end])
        catch e
            @warn "Skipping lat=$i due to Zarr read error: $e"
            continue
        end

        @threads for j in 1:length(lons)
            lon_val = round(lons[j], digits=4)
            rp = get(rp_lookup, (lat_val, lon_val), nothing)
            isnothing(rp) && continue

            ts = Float64.(row_data[j, :])
            ts[(ts .== FILL_VALUE) .| (ts .< 0) .| isnan.(ts)] .= 0.0

            depth_30min = ts .* SCALE_FACTOR
            wet = depth_30min .>= RAIN_THRESHOLD
            !any(wet) && continue

            # --- Storm Identification ---
            wet_idx = findall(wet)
            gaps = vcat(Inf, diff(wet_idx))
            storm_ids = cumsum(gaps .>= rp)

            for sid in 1:maximum(storm_ids)
                mask = storm_ids .== sid
                idxs = wet_idx[mask]
                pvals = depth_30min[idxs]
                tvals = times[idxs]

                push!(results_threads[threadid()], (
                    start_time        = tvals[1],
                    end_time          = tvals[end],
                    duration_hr       = length(pvals) * timestep_hr,
                    total_rain_mm     = sum(pvals),
                    max_depth_30min   = maximum(pvals),
                    mean_intensity_hr = sum(pvals) / (length(pvals) * timestep_hr),
                    lat               = lat_val,
                    lon               = lon_val,
                    RP_used_steps     = rp
                ))
            end
        end
        next!(p)
    end

    return DataFrame(vcat(results_threads...))
end

# =========================================================
# 6. SLURM ARRAY TILE SELECTION
# =========================================================

if !haskey(ENV, "TILE_ID")
    error("TILE_ID not set. Run this script as a SLURM array job with --array=1-N")
end

tile_id = parse(Int, ENV["TILE_ID"])
tiles   = sort(filter(isdir, glob("tile_*", tiles_dir)))
@assert tile_id ≤ length(tiles) "TILE_ID=$tile_id exceeds number of tiles ($(length(tiles)))"

tile_path = tiles[tile_id]
tile_name = splitpath(tile_path)[end]

println("\n===== Processing Tile $tile_id / $(length(tiles)) : $tile_name =====")
start_time = time()

# =========================================================
# 7. PROCESS TILE
# =========================================================

df_tile = process_tile_global(tile_path, rp_lookup)
# Add human-readable RP in hours
df_tile.RP_hours = df_tile.RP_used_steps .* timestep_hr   # 

# =========================================================
# 8. SAVE OUTPUT
# =========================================================

mkpath(output_base)
output_file = joinpath(output_base, "$tile_name.storms.parquet")
Parquet2.writefile(output_file, df_tile)

println("✅ Finished $tile_name in $(round(time() - start_time, digits=2)) s")
println("💾 Saved to: $output_file")
println("Storms detected: $(nrow(df_tile))")
















# ############################################################
# # Global Storm Extraction (SLURM Array Ready)
# # Each array task processes one tile
# # Years-based slicing included
# # Robust Zarr handling + RP clipping (3-24 hr)
# ############################################################

# using Zarr, Dates, DataFrames, Parquet2, Statistics
# using Base.Threads, ProgressMeter, Glob, Logging

# # =========================================================
# # 3. HELPER FUNCTIONS
# # =========================================================

# # Robust Zarr opener
# function safe_open_zarray(path)
#     store = DirectoryStore(path)
#     arr = ZArray(store)
#     if arr === nothing || isempty(arr)
#         error("Zarr array at $path is empty or missing")
#     end
#     return arr
# end

# # =========================================================
# # 1. PATHS & SETTINGS
# # =========================================================

# base_dir      = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm"
# tiles_dir     = joinpath(base_dir, "data/pre_processed/precip/imergv07/tiles_2000_2024_zarr")
# decorrel_dir  = joinpath(base_dir, "results/decorrel_tiles_thres_0.2_2000_2024")
# output_base   = joinpath(base_dir, "results/global_storm_tiles_2023_2024_2")

# SCALE_FACTOR  = 0.5     # mm/hr → mm per 30 min
# RAIN_THRESHOLD= 0.1     # mm per 30 min
# FILL_VALUE    = -4999.95
# timestep_hr   = 0.5

# # =========================================================
# # 2. YEARS TO PROCESS
# # =========================================================

# # 2. YEARS TO PROCESS
# start_year = 2023
# end_year   = 2024
# daysinyear(y) = isleapyear(y) ? 366 : 365

# years_before = 2000:(start_year-1)
# days_before_start = isempty(years_before) ? 0 : sum(daysinyear.(years_before))

# days_in_chunk = sum(daysinyear.(start_year:end_year))
# steps_per_day = Int(24 / timestep_hr)

# t_start = days_before_start * steps_per_day + 1
# t_end   = t_start + days_in_chunk * steps_per_day - 1

# # =========================================================
# # 6. SLURM ARRAY TILE SELECTION
# # =========================================================
# tile_id = parse(Int, ENV["TILE_ID"])
# tiles   = sort(filter(isdir, glob("tile_*", tiles_dir)))
# @assert tile_id ≤ length(tiles) "TILE_ID=$tile_id exceeds number of tiles ($(length(tiles)))"

# tile_path = tiles[tile_id]
# tile_name = splitpath(tile_path)[end]

# # =========================================================
# # Now it's safe to open the tile's time array
# # =========================================================
# z_time = safe_open_zarray(joinpath(tile_path, "time"))
# tile_timesteps = length(z_time)

# # Adjust t_end so we don't exceed actual tile length
# t_end = min(t_end, tile_timesteps)

# # Final slice
# T_SLICE = t_start:t_end
# println("Processing years $(start_year)-$(end_year) → timesteps $t_start:$t_end")


# # =========================================================
# # 4. LOAD GLOBAL DECORRELATION PARAMETERS
# # =========================================================

# println("📥 Loading decorrelation parameters...")

# param_files = glob("tile_*.parquet", decorrel_dir)
# df_params = DataFrame()
# for f in param_files
#     append!(df_params, DataFrame(Parquet2.Dataset(f)))
# end

# println("Loaded $(nrow(df_params)) pixels with decorrelation estimates.")

# # Build lookup table: (lat,lon) => RP steps (clipped 3-24 hr)
# rp_lookup = Dict{Tuple{Float64,Float64}, Int}()
# for r in eachrow(df_params)
#     if !isnan(r.decorrelation_hr)
#         rp_clipped = clamp(r.decorrelation_hr, 3.0, 24.0)
#         rp_steps   = max(1, round(Int, rp_clipped / timestep_hr))
#         rp_lookup[(round(r.lat,digits=4), round(r.lon,digits=4))] = rp_steps
#     end
# end

# # Free memory
# df_params = nothing
# GC.gc()

# # =========================================================
# # 5. CORE TILE PROCESSOR
# # =========================================================

# function process_tile_global(tile_path, rp_lookup)
#     # Load Zarr arrays
#     z_precip = safe_open_zarray(tile_path)
#     lats     = safe_open_zarray(joinpath(tile_path, "lat"))[:]
#     lons     = safe_open_zarray(joinpath(tile_path, "lon"))[:]

#     raw_times = safe_open_zarray(joinpath(tile_path, "time"))[:]
#     if maximum(T_SLICE) > length(raw_times)
#         error("T_SLICE $(maximum(T_SLICE)) exceeds time length $(length(raw_times)) for tile $tile_path")
#     end
#     times = unix2datetime.(raw_times[T_SLICE])

#     results_threads = [Vector{NamedTuple}() for _ in 1:nthreads()]
#     p = Progress(length(lats), desc="Tile $(basename(tile_path))")

#     for i in 1:length(lats)
#         lat_val = round(lats[i], digits=4)

#         # Safe view: may skip if error
#         row_data = try
#             view(z_precip, i, :, T_SLICE)
#         catch e
#             @warn "Skipping lat=$i due to Zarr read error: $e"
#             continue
#         end

#         @threads for j in 1:length(lons)
#             lon_val = round(lons[j], digits=4)
#             rp = get(rp_lookup, (lat_val, lon_val), nothing)
#             isnothing(rp) && continue

#             ts = Float64.(view(row_data, j, :))
#             ts[(ts .== FILL_VALUE) .| (ts .< 0) .| isnan.(ts)] .= 0.0

#             depth_30min = ts .* SCALE_FACTOR
#             wet = depth_30min .>= RAIN_THRESHOLD
#             !any(wet) && continue

#             # --- Storm Identification ---
#             wet_idx = findall(wet)
#             gaps = vcat(Inf, diff(wet_idx))
#             storm_ids = cumsum(gaps .>= rp)

#             for sid in 1:maximum(storm_ids)
#                 mask = storm_ids .== sid
#                 idxs = wet_idx[mask]
#                 pvals = depth_30min[idxs]
#                 tvals = times[idxs]

#                 push!(results_threads[threadid()], (
#                     start_time        = tvals[1],
#                     end_time          = tvals[end],
#                     duration_hr       = length(pvals) * timestep_hr,
#                     total_rain_mm     = sum(pvals),
#                     max_depth_30min   = maximum(pvals),
#                     mean_intensity_hr = sum(pvals) / (length(pvals) * timestep_hr),
#                     lat               = lat_val,
#                     lon               = lon_val,
#                     RP_used_steps     = rp
#                 ))
#             end
#         end
#         next!(p)
#     end
#     return DataFrame(vcat(results_threads...))
# end

# # =========================================================
# # 6. SLURM ARRAY TILE SELECTION
# # =========================================================

# if !haskey(ENV, "TILE_ID")
#     error("TILE_ID not set. Run this script as a SLURM array job with --array=1-N")
# end

# tile_id = parse(Int, ENV["TILE_ID"])
# tiles   = sort(filter(isdir, glob("tile_*", tiles_dir)))
# @assert tile_id ≤ length(tiles) "TILE_ID=$tile_id exceeds number of tiles ($(length(tiles)))"

# tile_path = tiles[tile_id]
# tile_name = splitpath(tile_path)[end]

# println("\n===== Processing Tile $tile_id / $(length(tiles)) : $tile_name =====")
# start_time = time()

# # =========================================================
# # 7. PROCESS TILE
# # =========================================================

# df_tile = process_tile_global(tile_path, rp_lookup)

# # =========================================================
# # 8. SAVE OUTPUT
# # =========================================================

# mkpath(output_base)
# output_file = joinpath(output_base, "$tile_name.storms.parquet")
# Parquet2.writefile(output_file, df_tile)

# println("✅ Finished $tile_name in $(round(time() - start_time, digits=2)) s")
# println("💾 Saved to: $output_file")
# println("Storms detected: $(nrow(df_tile))")














# ############################################################
# # Global Storm Extraction (SLURM Array Ready)
# # Each array task processes one tile
# # Year-based time slicing included
# # Includes storm_id, grid_id, Ip_mm_hr, RP_used_hr, and year
# ############################################################

# using Zarr, Dates, DataFrames, Parquet2, Statistics
# using Base.Threads, ProgressMeter, Glob

# # =========================================================
# # 1. PATHS & SETTINGS
# # =========================================================

# base_dir      = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm"
# tiles_dir     = joinpath(base_dir, "data/pre_processed/precip/imergv07/tiles_2000_2024_zarr")
# decorrel_dir  = joinpath(base_dir, "results/decorrel_tiles_thres_0.2_2000_2024")
# output_base   = joinpath(base_dir, "results/global_storm_tiles_2023_2024")

# SCALE_FACTOR  = 0.5          # IMERG: mm/hr → mm per 30 min
# RAIN_THRESHOLD= 0.1          # mm per 30 min
# FILL_VALUE    = -4999.95
# timestep_hr   = 0.5

# # =========================================================
# # 2. YEARS TO PROCESS
# # =========================================================

# start_year = 2023
# end_year   = 2024  # adjust per array or test

# daysinyear(y) = isleapyear(y) ? 366 : 365

# years_before = 2000:(start_year-1)
# days_before_start = isempty(years_before) ? 0 : sum(daysinyear.(years_before))

# days_in_chunk = sum(daysinyear.(start_year:end_year))
# steps_per_day  = Int(24 / timestep_hr)

# t_start = days_before_start * steps_per_day + 1
# t_end   = t_start + days_in_chunk * steps_per_day - 1

# T_SLICE = t_start:t_end

# println("Processing years $(start_year)-$(end_year) → timesteps $t_start:$t_end")

# # =========================================================
# # 3. HELPER FUNCTIONS
# # =========================================================

# function safe_open_zarray(path)
#     store = DirectoryStore(path)
#     return ZArray(store)
# end

# # =========================================================
# # 4. LOAD GLOBAL DECORRELATION PARAMETERS
# # =========================================================

# println("📥 Loading decorrelation parameters...")

# param_files = glob("tile_*.parquet", decorrel_dir)
# df_params = DataFrame()
# for f in param_files
#     append!(df_params, DataFrame(Parquet2.Dataset(f)))
# end

# println("Loaded $(nrow(df_params)) pixels with decorrelation estimates.")

# # Build lookup table: (lat,lon) => RP steps (clipped between 3 and 24 hours)
# rp_lookup = Dict{Tuple{Float64,Float64}, Int}()

# for r in eachrow(df_params)
#     if !isnan(r.decorrelation_hr)
#         # Clip RP between 3 and 24 hours
#         rp_clipped = clamp(r.decorrelation_hr, 3.0, 24.0)
#         rp_steps = max(1, round(Int, rp_clipped / timestep_hr))
#         rp_lookup[(round(r.lat,digits=4), round(r.lon,digits=4))] = rp_steps
#     end
# end

# # Clear memory after creating lookup
# df_params = nothing
# GC.gc()


# # =========================================================
# # 5. CORE TILE PROCESSOR
# # =========================================================

# function process_tile_global(tile_path, rp_lookup)
#     z_precip = safe_open_zarray(tile_path)
#     lats     = safe_open_zarray(joinpath(tile_path, "lat"))[:]
#     lons     = safe_open_zarray(joinpath(tile_path, "lon"))[:]

#     raw_times = safe_open_zarray(joinpath(tile_path, "time"))[T_SLICE]
#     times = unix2datetime.(raw_times)

#     results_threads = [Vector{NamedTuple}() for _ in 1:nthreads()]

#     for i in 1:length(lats)
#         lat_val = round(lats[i], digits=4)
#         row_data = z_precip[i, :, T_SLICE]

#         @threads for j in 1:length(lons)
#             lon_val = round(lons[j], digits=4)
#             rp = get(rp_lookup, (lat_val, lon_val), nothing)
#             isnothing(rp) && continue

#             ts = Float64.(view(row_data, j, :))
#             ts[(ts .== FILL_VALUE) .| (ts .< 0) .| isnan.(ts)] .= 0.0

#             depth_30min = ts .* SCALE_FACTOR
#             wet = depth_30min .>= RAIN_THRESHOLD
#             !any(wet) && continue

#             wet_idx = findall(wet)
#             gaps = vcat(Inf, diff(wet_idx))
#             storm_ids = cumsum(gaps .>= rp)

#             for sid in 1:maximum(storm_ids)
#                 mask = storm_ids .== sid
#                 idxs = wet_idx[mask]
#                 pvals = depth_30min[idxs]
#                 tvals = times[idxs]

#                 # Optional: skip micro-storms
#                 total_rain = sum(pvals)
#                 total_rain < 1.0 && continue  # <1 mm

#                 duration_hr = length(pvals) * timestep_hr

#                 storm_id = hash((lat_val, lon_val, tvals[1], tvals[end]))
#                 grid_id  = string(lat_val,"_",lon_val)

#                 push!(results_threads[threadid()], (
#                     storm_id         = storm_id,
#                     start_time       = tvals[1],
#                     end_time         = tvals[end],
#                     duration_hr      = duration_hr,
#                     total_rain_mm    = total_rain,
#                     max_depth_30min  = maximum(pvals),
#                     Ip_mm_hr         = maximum(pvals) / timestep_hr,
#                     mean_intensity_hr= total_rain / duration_hr,
#                     lat              = lat_val,
#                     lon              = lon_val,
#                     grid_id          = grid_id,
#                     year             = year(tvals[1]),
#                     RP_used_steps    = rp,
#                     RP_used_hr       = rp * timestep_hr
#                     # lightning_flag can be added later
#                 ))
#             end
#         end
#     end

#     return DataFrame(vcat(results_threads...))
# end

# # =========================================================
# # 6. SLURM ARRAY TILE SELECTION
# # =========================================================

# if !haskey(ENV, "TILE_ID")
#     error("TILE_ID not set. Run this script as a SLURM array job with --array=1-N")
# end

# tile_id = parse(Int, ENV["TILE_ID"])
# tiles   = sort(filter(isdir, glob("tile_*", tiles_dir)))
# @assert tile_id ≤ length(tiles) "TILE_ID=$tile_id exceeds number of tiles ($(length(tiles)))"

# tile_path = tiles[tile_id]
# tile_name = splitpath(tile_path)[end]

# println("\n===== Processing Tile $tile_id / $(length(tiles)) : $tile_name =====")
# start_time = time()

# # =========================================================
# # 7. PROCESS TILE
# # =========================================================

# df_tile = process_tile_global(tile_path, rp_lookup)

# # =========================================================
# # 8. SAVE OUTPUT
# # =========================================================

# mkpath(output_base)
# output_file = joinpath(output_base, "$tile_name.storms.parquet")
# Parquet2.writefile(output_file, df_tile)

# println("✅ Finished $tile_name in $(round(time() - start_time, digits=2)) s")
# println("💾 Saved to: $output_file")
# println("Storms detected: $(nrow(df_tile))")












# # ############################################################
# # # Global Storm Extraction (SLURM Array Ready)
# # # Each array task processes one tile
# # # Year-based time slicing included
# # ############################################################

# using Zarr, Dates, DataFrames, Parquet2, Statistics
# using Base.Threads, ProgressMeter, Glob

# # =========================================================
# # 1. PATHS & SETTINGS
# # =========================================================

# base_dir = "/mnt/projects/digeo/dgx/u0145/Rajani/projects/ptstorm"

# tiles_dir      = joinpath(base_dir, "data/pre_processed/precip/imergv07/tiles_2000_2024_zarr")
# #decorrel_dir   = joinpath(base_dir, "results/decorrel_tiles_thres_0.1_2000_2024")
# decorrel_dir   = joinpath(base_dir, "results/decorrel_tiles_thres_0.2_2000_2024")
# output_base    = joinpath(base_dir, "results/global_storm_tiles_2000_2024")

# SCALE_FACTOR   = 0.5                 # IMERG: mm/hr → mm per 30 min
# RAIN_THRESHOLD = 0.1                 # mm per 30 min
# FILL_VALUE     = -4999.95
# timestep_hr    = 0.5

# # =========================================================
# # 2. YEARS TO PROCESS
# # =========================================================

# start_year = 2024
# end_year   = 2024

# daysinyear(y) = isleapyear(y) ? 366 : 365

# years_before = 2000:(start_year-1)
# days_before_start = isempty(years_before) ? 0 : sum(daysinyear.(years_before))

# days_in_chunk = sum(daysinyear.(start_year:end_year))
# steps_per_day = Int(24 / timestep_hr)

# t_start = days_before_start * steps_per_day + 1
# t_end   = t_start + days_in_chunk * steps_per_day - 1

# T_SLICE = t_start:t_end

# println("Processing years $(start_year)-$(end_year) → timesteps $t_start:$t_end")

# # =========================================================
# # 3. HELPER FUNCTIONS
# # =========================================================

# function safe_open_zarray(path)
#     store = DirectoryStore(path)
#     return ZArray(store)
# end

# # =========================================================
# # 4. LOAD GLOBAL DECORRELATION PARAMETERS
# # =========================================================

# println("📥 Loading decorrelation parameters...")

# # PRO-TIP: Better to merge these into one file once, 
# # but if loading from directory, do it efficiently:
# param_files = glob("tile_*.parquet", decorrel_dir)
# df_params = DataFrame()
# for f in param_files
#     # Only load necessary columns to save RAM
#     append!(df_params, DataFrame(Parquet2.Dataset(f)))
# end

# # Optimization: Round lats/lons once in the dataframe to speed up Dict lookup
# df_params.lat_key = round.(df_params.lat, digits=4)
# df_params.lon_key = round.(df_params.lon, digits=4)

# rp_lookup = Dict{Tuple{Float64,Float64}, Int}()
# for r in eachrow(df_params)
#     if !isnan(r.decorrelation_hr)
#         # Pre-calculate RP in steps
#         rp_steps = max(1, round(Int, r.decorrelation_hr / timestep_hr))
#         rp_lookup[(r.lat_key, r.lon_key)] = rp_steps
#     end
# end
# df_params = nothing # Clear memory
# GC.gc()

# # =========================================================
# # 5. CORE TILE PROCESSOR
# # =========================================================

# function process_tile_global(tile_path, rp_lookup)
#     z_precip = safe_open_zarray(tile_path)
    
#     # 1. QUICK CHECK: Is there any rain at all?
#     # Checking a sample/max is faster than loading the whole block if empty
#     # This prevents wasting time on "Dry" tiles
    
#     lats = safe_open_zarray(joinpath(tile_path, "lat"))[:]
#     lons = safe_open_zarray(joinpath(tile_path, "lon"))[:]

#     # Use a view for times to save RAM
#     raw_times = safe_open_zarray(joinpath(tile_path, "time"))[T_SLICE]
#     times = unix2datetime.(raw_times)

#     results_threads = [Vector{NamedTuple}() for _ in 1:nthreads()]
    
#     # Process by latitude rows to maximize cache efficiency
#     for i in 1:length(lats)
#         lat_val = round(lats[i], digits=4)
        
#         # Load one latitude row at a time into RAM (Memory Safe)
#         row_data = z_precip[i, :, T_SLICE] 

#         @threads for j in 1:length(lons)
#             lon_val = round(lons[j], digits=4)
#             rp = get(rp_lookup, (lat_val, lon_val), nothing)
            
#             isnothing(rp) && continue

#             ts = Float64.(view(row_data, j, :))
#             # Standardizing NoData
#             ts[(ts .== FILL_VALUE) .| (ts .< 0) .| isnan.(ts)] .= 0.0

#             depth_30min = ts .* SCALE_FACTOR
#             wet = depth_30min .>= RAIN_THRESHOLD
            
#             !any(wet) && continue

#             # --- Storm Identification ---
#             wet_idx = findall(wet)
#             gaps = vcat(Inf, diff(wet_idx))
#             storm_ids = cumsum(gaps .>= rp)

#             for sid in 1:maximum(storm_ids)
#                 mask = storm_ids .== sid
#                 idxs = wet_idx[mask]
                
#                 pvals = depth_30min[idxs]
#                 tvals = times[idxs]

#                 push!(results_threads[threadid()], (
#                     start_time        = tvals[1],
#                     end_time          = tvals[end],
#                     duration_hr       = length(pvals) * timestep_hr,
#                     total_rain_mm     = sum(pvals),
#                     max_depth_30min   = maximum(pvals),
#                     mean_intensity_hr = sum(pvals) / (length(pvals) * timestep_hr),
#                     lat               = lat_val,
#                     lon               = lon_val,
#                     RP_used_steps     = rp
#                 ))
#             end
#         end
#     end
#     return DataFrame(vcat(results_threads...))
# end

# # =========================================================
# # 6. SLURM ARRAY TILE SELECTION
# # =========================================================

# if !haskey(ENV, "TILE_ID")
#     error("TILE_ID not set. Run this script as a SLURM array job with --array=1-N")
# end

# tile_id = parse(Int, ENV["TILE_ID"])
# tiles   = sort(filter(isdir, glob("tile_*", tiles_dir)))
# @assert tile_id ≤ length(tiles) "TILE_ID=$tile_id exceeds number of tiles ($(length(tiles)))"

# tile_path = tiles[tile_id]
# tile_name = splitpath(tile_path)[end]

# println("\n===== Processing Tile $tile_id / $(length(tiles)) : $tile_name =====")
# start_time = time()

# # =========================================================
# # 7. PROCESS TILE
# # =========================================================

# df_tile = process_tile_global(tile_path, rp_lookup)

# # =========================================================
# # 8. SAVE OUTPUT
# # =========================================================

# mkpath(output_base)
# output_file = joinpath(output_base, "$tile_name.storms.parquet")

# Parquet2.writefile(output_file, df_tile)

# println("✅ Finished $tile_name in $(round(time() - start_time, digits=2)) s")
# println("💾 Saved to: $output_file")
# println("Storms detected: $(nrow(df_tile))")