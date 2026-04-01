args <- commandArgs(trailingOnly = TRUE)

input_dir <- if (length(args) >= 1) args[[1]] else "data/celex_csv"
output_dir <- if (length(args) >= 2) args[[2]] else "data/jsonl"
limit <- if (length(args) >= 3) as.integer(args[[3]]) else NA_integer_
sleep_seconds <- if (length(args) >= 4) as.numeric(args[[4]]) else 0.1

builder_script <- "build_eurlex_jsonl.R"

if (!file.exists(builder_script)) {
  stop("Cannot find builder script: ", builder_script)
}

if (!dir.exists(input_dir)) {
  stop("Input directory does not exist: ", input_dir)
}

dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

csv_files <- list.files(
  path = input_dir,
  pattern = "^celex_ids_.*\\.csv$",
  full.names = TRUE
)

if (length(csv_files) == 0) {
  stop("No CELEX CSV files found in: ", input_dir)
}

csv_files <- sort(csv_files)

for (csv_file in csv_files) {
  resource <- sub("^celex_ids_", "", basename(csv_file))
  resource <- sub("\\.csv$", "", resource)
  output_file <- file.path(output_dir, paste0(resource, "_en_da.jsonl"))

  message("Building: ", basename(csv_file), " -> ", basename(output_file))

  limit_arg <- if (is.na(limit)) "NA" else as.character(limit)
  cmd_args <- c(builder_script, csv_file, output_file, limit_arg, as.character(sleep_seconds))

  status <- system2("Rscript", args = cmd_args)

  if (!identical(status, 0L)) {
    warning("Builder failed for ", csv_file, " (exit code: ", status, ")")
  }
}

message("Finished. Output directory: ", normalizePath(output_dir))
