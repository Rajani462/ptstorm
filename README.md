# PTSTORM Project Structure

This project contains modular workflows for Kenya, Europe, and Global analyses.

## Folders
- `source/` – reusable functions in R and Julia
- `projects/` – region-specific analyses
- `data_shared/` – boundaries, masks, metadata
- `notebooks/` – Rmd/Qmd/Jupyter notebooks
- `results_shared/` – global summary results

Generated automatically.


PTSTORM Project Structure & Workflow Guide
🧩 Principles Behind the PTSTORM Project Structure
1. Shared resources stay global

Datasets or assets used by multiple regions belong in data_shared/ to avoid duplication and keep regional workflows lightweight.

2. Region workflows remain independent

Each region (kenya/, europe/, global/) has its own self-contained workflow:

code/ – scripts and pipelines

data/raw/ – untouched downloaded inputs

data/pre_processed/ – cleaned datasets created by scripts

fig/ – plots generated for that region

results/ – tables, summaries, models, or outputs

Nothing leaks across regions.

3. Reusable functions live in one place

Shared helper functions in R and Julia go to source/, and all regions import from there.

4. Notebooks are for exploration

Store exploratory work (Rmd, Qmd, Jupyter) in notebooks/.
Final workflows should be in region-specific code/.

5. Shared results are clearly separated

Global or cross-regional summaries go into results_shared/, not in a single region’s folder.

6. Everything is reproducible

Raw data is read-only.
Pre-processed data is generated only through scripts.