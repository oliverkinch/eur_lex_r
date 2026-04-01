args <- commandArgs(trailingOnly = TRUE)

input_dir <- if (length(args) >= 1) args[[1]] else "data/jsonl"
output_file <- if (length(args) >= 2) args[[2]] else file.path(input_dir, "all_en_da.jsonl")

if (!dir.exists(input_dir)) {
  stop("Input directory does not exist: ", input_dir)
}

jsonl_files <- list.files(
  path = input_dir,
  pattern = "_en_da\\.jsonl$",
  full.names = TRUE
)

jsonl_files <- sort(jsonl_files)
jsonl_files <- jsonl_files[basename(jsonl_files) != basename(output_file)]

if (length(jsonl_files) == 0) {
  stop("No *_en_da.jsonl files found in: ", input_dir)
}

dir.create(dirname(output_file), recursive = TRUE, showWarnings = FALSE)

if (file.exists(output_file)) {
  invisible(file.remove(output_file))
}

has_bilingual_text <- function(json_line) {
  rec <- tryCatch(
    jsonlite::fromJSON(json_line),
    error = function(e) NULL
  )

  if (is.null(rec)) {
    return(FALSE)
  }

  has_text_en <- !is.null(rec$text_en) && !is.na(rec$text_en) && nzchar(trimws(rec$text_en))
  has_text_da <- !is.null(rec$text_da) && !is.na(rec$text_da) && nzchar(trimws(rec$text_da))

  has_text_en && has_text_da
}

kept_total <- 0L
dropped_total <- 0L

for (f in jsonl_files) {
  message("Processing: ", basename(f))
  lines <- readLines(f, warn = FALSE, encoding = "UTF-8")
  if (length(lines) > 0) {
    keep_idx <- vapply(lines, has_bilingual_text, logical(1))
    kept_lines <- lines[keep_idx]

    kept_total <- kept_total + sum(keep_idx)
    dropped_total <- dropped_total + sum(!keep_idx)

    con <- file(output_file, open = "a", encoding = "UTF-8")
    writeLines(kept_lines, con = con, useBytes = TRUE, sep = "\n")
    close(con)

    message(
      "  kept=", sum(keep_idx),
      ", dropped=", sum(!keep_idx)
    )
  }
}

message("Done. Wrote merged file: ", normalizePath(output_file))
message("Total kept: ", kept_total, "; total dropped: ", dropped_total)
