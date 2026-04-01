# EUR-Lex EN/DA Dataset Builder

Build a refreshed EUR-Lex dataset (English + Danish) from CELEX IDs using the R `eurlex` package.

## What this project does

1. Generate CELEX ID CSV files per resource type.
2. Download title/text in English and Danish for each CELEX ID.
3. Write one JSONL file per resource type.
4. Merge all resource JSONL files into one final JSONL.
5. Keep **only** records with both English and Danish text in the final merged file.
6. Cache per-CELEX fetches to avoid re-downloading documents on repeated runs.

## Files

- `extract_celex_ids.r` – fetches CELEX IDs and writes CSV files.
- `build_eurlex_jsonl.R` – converts one CELEX CSV into EN/DA JSONL.
- `build_all_eurlex_jsonl.R` – runs JSONL conversion for all `celex_ids_*.csv` files.
- `merge_all_jsonl.R` – merges all `*_en_da.jsonl` files and filters to bilingual-complete rows.
- `build_everything.R` – one-command orchestration script for the full pipeline.

## Prerequisites

- R installed (`Rscript` available in PATH)
- Package `eurlex` installed in your R environment

If needed:

```bash
Rscript -e 'install.packages("eurlex", repos="https://cloud.r-project.org")'
```

## Recommended folder layout

This repo uses:

- `data/celex_csv/` for CELEX CSV files
- `data/jsonl/` for JSONL files
- `data/cache/` for per-CELEX cached fetch results

Expected CELEX CSV files:

- `data/celex_csv/celex_ids_caselaw.csv`
- `data/celex_csv/celex_ids_decision.csv`
- `data/celex_csv/celex_ids_directive.csv`
- `data/celex_csv/celex_ids_intagr.csv`
- `data/celex_csv/celex_ids_recommendation.csv`
- `data/celex_csv/celex_ids_regulation.csv`

## Run the full pipeline (one command)

From project root:

```bash
Rscript build_everything.R
```

This will:

- run `extract_celex_ids.r` to refresh CELEX CSVs,
- build per-resource EN/DA JSONL files,
- create `data/jsonl/all_en_da.jsonl`.

## Quick test run

Use a small limit per resource to verify pipeline quickly:

```bash
Rscript build_everything.R extract_celex_ids.r data/celex_csv data/jsonl data/jsonl/all_en_da.jsonl 1 0 false false
```

Meaning of the last args:

- `1` = limit to first 1 CELEX ID per resource
- `0` = no sleep between requests
- `false` = do not rerun CELEX generation step
- `false` = not a dry run

## Run scripts individually

### 1) Build one resource JSONL

```bash
Rscript build_eurlex_jsonl.R data/celex_csv/celex_ids_directive.csv data/jsonl/directive_en_da.jsonl
```

Optional args:

```bash
Rscript build_eurlex_jsonl.R <input_celex_csv> [output_jsonl] [limit] [sleep_seconds] [cache_dir] [use_cache]
```

Caching notes:

- Default cache directory: `data/cache/<resource_type>/`
- `use_cache` defaults to `true`
- Set `use_cache` to `false` to force re-download

### 2) Build all resource JSONL files

```bash
Rscript build_all_eurlex_jsonl.R data/celex_csv data/jsonl
```

Optional args:

```bash
Rscript build_all_eurlex_jsonl.R <input_dir> <output_dir> [limit] [sleep_seconds]
```

### 3) Merge to final dataset (bilingual-only)

```bash
Rscript merge_all_jsonl.R data/jsonl data/jsonl/all_en_da.jsonl
```

`merge_all_jsonl.R` keeps only rows where both `text_en` and `text_da` are present and non-empty.

## Output

Per-resource files:

- `data/jsonl/caselaw_en_da.jsonl`
- `data/jsonl/decision_en_da.jsonl`
- `data/jsonl/directive_en_da.jsonl`
- `data/jsonl/intagr_en_da.jsonl`
- `data/jsonl/recommendation_en_da.jsonl`
- `data/jsonl/regulation_en_da.jsonl`

Final merged file:

- `data/jsonl/all_en_da.jsonl`

## Validate final merged dataset

```bash
Rscript -e 'library(jsonlite); x <- stream_in(file("data/jsonl/all_en_da.jsonl"), verbose=FALSE); miss <- sum(is.na(x$text_en)|trimws(x$text_en)==""|is.na(x$text_da)|trimws(x$text_da)==""); cat("rows=", nrow(x), "\n", sep=""); cat("missing_either=", miss, "\n", sep="")'
```

Expected: `missing_either=0`.
