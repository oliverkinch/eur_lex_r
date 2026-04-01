args <- commandArgs(trailingOnly = TRUE)

celex_script <- if (length(args) >= 1) args[[1]] else "extract_celex_ids.r"
celex_dir <- if (length(args) >= 2) args[[2]] else "data/celex_csv"
jsonl_dir <- if (length(args) >= 3) args[[3]] else "data/jsonl"
merged_output <- if (length(args) >= 4) args[[4]] else file.path(jsonl_dir, "all_en_da.jsonl")
limit <- if (length(args) >= 5) as.integer(args[[5]]) else NA_integer_
sleep_seconds <- if (length(args) >= 6) as.numeric(args[[6]]) else 0.1
run_celex_step <- if (length(args) >= 7) tolower(args[[7]]) != "false" else TRUE
dry_run <- if (length(args) >= 8) tolower(args[[8]]) == "true" else FALSE

build_all_script <- "build_all_eurlex_jsonl.R"
merge_script <- "merge_all_jsonl.R"

required_scripts <- c(build_all_script, merge_script)
for (s in required_scripts) {
  if (!file.exists(s)) {
    stop("Missing required script: ", s)
  }
}

if (run_celex_step && !file.exists(celex_script)) {
  stop("CELEX script not found: ", celex_script)
}

if (is.na(sleep_seconds) || sleep_seconds < 0) {
  stop("sleep_seconds must be a non-negative number")
}

dir.create(celex_dir, recursive = TRUE, showWarnings = FALSE)
dir.create(jsonl_dir, recursive = TRUE, showWarnings = FALSE)

run_cmd <- function(command, args_vec) {
  msg <- paste(command, paste(args_vec, collapse = " "))
  message("Running: ", msg)

  if (dry_run) {
    return(invisible(0L))
  }

  status <- system2(command, args = args_vec)
  if (!identical(status, 0L)) {
    stop("Command failed (exit code ", status, "): ", msg)
  }

  invisible(status)
}

move_celex_csv_to_dir <- function(target_dir) {
  csv_files <- list.files(pattern = "^celex_ids_.*\\.csv$", full.names = TRUE)
  if (length(csv_files) == 0) {
    return(invisible(NULL))
  }

  for (src in csv_files) {
    dest <- file.path(target_dir, basename(src))

    if (normalizePath(dirname(src), winslash = "/", mustWork = FALSE) ==
        normalizePath(target_dir, winslash = "/", mustWork = FALSE)) {
      next
    }

    ok <- file.copy(src, dest, overwrite = TRUE)
    if (!ok) {
      stop("Failed to copy CELEX CSV to target dir: ", src)
    }
  }
}

if (run_celex_step) {
  run_cmd("Rscript", c(celex_script))
  move_celex_csv_to_dir(celex_dir)
}

limit_arg <- if (is.na(limit)) "NA" else as.character(limit)
build_args <- c(build_all_script, celex_dir, jsonl_dir, limit_arg, as.character(sleep_seconds))
run_cmd("Rscript", build_args)

run_cmd("Rscript", c(merge_script, jsonl_dir, merged_output))

message("Finished full pipeline.")
message("CELEX CSV dir: ", normalizePath(celex_dir, mustWork = FALSE))
message("JSONL dir: ", normalizePath(jsonl_dir, mustWork = FALSE))
message("Merged JSONL: ", normalizePath(merged_output, mustWork = FALSE))
