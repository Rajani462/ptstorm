# Create PTSTORM project structure -----------------------------------------

# Root folder
root <- "ptstorm"

# List of directories to create
dirs <- c(
  "source/R",
  "source/Julia",
  
  # Project folders
  "projects/kenya/code",
  "projects/kenya/data/raw",
  "projects/kenya/data/pre_processed",
  "projects/kenya/fig",
  "projects/kenya/results",
  
  "projects/europe/code",
  "projects/europe/data/raw",
  "projects/europe/data/pre_processed",
  "projects/europe/fig",
  "projects/europe/results",
  
  "projects/global/code",
  "projects/global/data/raw",
  "projects/global/data/pre_processed",
  "projects/global/fig",
  "projects/global/results",
  
  # Shared folders
  "data_shared/boundaries",
  "data_shared/masks",
  "data_shared/metadata",
  
  # Other high-level folders
  "notebooks",
  "results_shared"
)

# Create full paths
full_paths <- file.path(root, dirs)

# Create directories
for (d in full_paths) {
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
}

# Create empty .gitignore
file.create(file.path(root, ".gitignore"))

# Create empty R project file
file.create(file.path(root, "ptstorm.Rproj"))

# Optional: Write some default README text
readme_path <- file.path(root, "README.md")
writeLines(
  c(
    "# PTSTORM Project Structure",
    "",
    "This project contains modular workflows for Kenya, Europe, and Global analyses.",
    "",
    "## Folders",
    "- `source/` – reusable functions in R and Julia",
    "- `projects/` – region-specific analyses",
    "- `data_shared/` – boundaries, masks, metadata",
    "- `notebooks/` – Rmd/Qmd/Jupyter notebooks",
    "- `results_shared/` – global summary results",
    "",
    "Generated automatically."
  ),
  con = readme_path
)

cat("✔ PTSTORM folder structure created successfully.\n")



############################################################################
###########################################################################




ptstorm/
  │
├── source/                   # Reusable source code (R + Julia)
  │   ├── R/
  │   └── Julia/
  │
├── projects/
  │   ├── kenya/
  │   │   ├── code/
  │   │   ├── data/
  │   │   │   ├── raw/
  │   │   │   └── pre_processed/
  │   │   ├── fig/
  │   │   └── results/
  │   │
│   ├── europe/
  │   │   ├── code/
  │   │   ├── data/
  │   │   │   ├── raw/
  │   │   │   └── pre_processed/
  │   │   ├── fig/
  │   │   └── results/
  │   │
│   └── global/
  │       ├── code/
  │       ├── data/
  │       │   ├── raw/
  │       │   └── pre_processed/
  │       ├── fig/
  │       └── results/
  │
├── data_shared/              # Items shared across regions
  │   ├── boundaries/
  │   ├── masks/
  │   └── metadata/
  │
├── notebooks/                # Rmd, Qmd, Jupyter
  │
├── results_shared/           # Combined results or global summaries
  │
├── ptstorm.Rproj
└── .gitignore
