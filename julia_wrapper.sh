#!/bin/bash

set -e

PROJECT_ROOT="/mnt/projects/digeo/dgx/u0145/rajani/projects/ptstorm"

export JULIA_DEPOT_PATH="$PROJECT_ROOT/.julia_depot"
export JULIA_PROJECT="$PROJECT_ROOT"

exec julia "$@"

