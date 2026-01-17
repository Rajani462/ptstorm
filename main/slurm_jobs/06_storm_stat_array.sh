#!/bin/bash
#SBATCH --job-name=decorrelation_tile
#SBATCH --partition=pcpu_digeo
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=6
#SBATCH --mem=32G
#SBATCH --time=02:00:00
#SBATCH --array=1-432%2
#SBATCH --output=/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm/logs/06_storm_tile_%A_%a.out
#SBATCH --error=/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm/logs/06_storm_tile_%A_%a.err

module load singularity

# 1. Clean up any "ghost" locks left over from the previous crash
# This file in your home directory can block all tasks if it persists.
rm -f /home/u0145/.julia/logs/manifest_usage.toml.pid

# 2. SAFE PREPARATION LOGIC
# Task 1 is responsible for the shared environment setup.
if [ "$SLURM_ARRAY_TASK_ID" -eq 1 ]; then
    echo "Task 1: Pre-baking environment..."
    singularity exec \
      --bind /mnt/projects/digeo/dgx/u0145:/mnt/projects/digeo/dgx/u0145 \
      /mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm/ptstorm.sif \
      julia --project=/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm \
      -e 'using Pkg; Pkg.instantiate(); Pkg.precompile()'
else
    # Give Task 1 time to lock and update the Manifest.
    sleep 45 
fi

# 3. THE CRITICAL EXPORTS FOR HPC
# These prevent "Stale File Handle" errors on parallel filesystems.
export JULIA_PKG_OFFLINE=true            
export JULIA_PKG_PRECOMPILE_AUTO=0       
export JULIA_NUM_THREADS=${SLURM_CPUS_PER_TASK}
export TILE_ID=${SLURM_ARRAY_TASK_ID}

# 4. RUN ANALYSIS
# Using 'julia' directly as it is standard in the container's PATH.
singularity exec \
  --bind /mnt/projects/digeo/dgx/u0145:/mnt/projects/digeo/dgx/u0145 \
  /mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm/ptstorm.sif \
  julia --project=/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm \
  /mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm/main/scripts/06_global_storm_stats.jl