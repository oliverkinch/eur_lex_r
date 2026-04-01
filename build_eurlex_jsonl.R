suppressPackageStartupMessages({
  library(eurlex)
  library(jsonlite)
})

args <- commandArgs(trailingOnly = TRUE)

if (length(args) < 1) {
  stop(
    paste(
      "Usage:",
      "Rscript build_eurlex_jsonl.R <input_celex_csv> [output_jsonl] [limit] [sleep_seconds] [cache_dir] [use_cache]",
      sep = "\n"
    )
  )
}

input_csv <- args[[1]]
output_jsonl <- if (length(args) >= 2) {
  args[[2]]
} else {
  file.path(
    dirname(input_csv),
    sub("\\.csv$", "_en_da.jsonl", basename(input_csv))
  )
}

limit <- if (length(args) >= 3) {
  if (toupper(args[[3]]) %in% c("NA", "")) {
    NA_integer_
  } else {
    as.integer(args[[3]])
  }
} else {
  NA_integer_
}
sleep_seconds <- if (length(args) >= 4) as.numeric(args[[4]]) else 0.1
cache_dir <- if (length(args) >= 5) {
  args[[5]]
} else {
  NA_character_
}
use_cache <- if (length(args) >= 6) tolower(args[[6]]) != "false" else TRUE

if (!file.exists(input_csv)) {
  stop("Input file does not exist: ", input_csv)
}

if (is.na(sleep_seconds) || sleep_seconds < 0) {
  stop("sleep_seconds must be a non-negative number")
}

resource_type <- sub("^celex_ids_", "", basename(input_csv))
resource_type <- sub("\\.csv$", "", resource_type)

if (is.na(cache_dir) || !nzchar(cache_dir)) {
  cache_dir <- file.path("data", "cache", resource_type)
}

celex_df <- read.csv(input_csv, stringsAsFactors = FALSE)
if (!"celex" %in% names(celex_df)) {
  stop("Input CSV must contain a column named 'celex'")
}

celex_ids <- celex_df$celex
celex_ids <- celex_ids[!is.na(celex_ids) & nzchar(celex_ids)]

if (!is.na(limit)) {
  celex_ids <- head(celex_ids, limit)
}

if (length(celex_ids) == 0) {
  stop("No CELEX IDs found in input CSV")
}

safe_fetch_title <- function(url, lang) {
  tryCatch(
    {
      value <- elx_fetch_data(
        url = url,
        type = "title",
        language_1 = lang,
        language_2 = lang,
        language_3 = lang
      )

      if (is.null(value) || length(value) == 0) {
        return(list(value = NA_character_, error = "empty response"))
      }

      list(value = as.character(value[[1]]), error = NA_character_)
    },
    error = function(e) {
      list(value = NA_character_, error = conditionMessage(e))
    }
  )
}

safe_fetch_text <- function(url, lang) {
  tryCatch(
    {
      value <- elx_fetch_data(
        url = url,
        type = "text",
        language_1 = lang,
        language_2 = lang,
        language_3 = lang,
        include_breaks = FALSE,
        html_text = "text2"
      )

      if (is.null(value) || length(value) == 0) {
        return(list(text = NA_character_, source = NA_character_, error = "empty response"))
      }

      text_value <- as.character(value[[1]])
      source_value <- if (length(names(value)) > 0) names(value)[1] else NA_character_

      list(text = text_value, source = source_value, error = NA_character_)
    },
    error = function(e) {
      list(text = NA_character_, source = NA_character_, error = conditionMessage(e))
    }
  )
}

dir.create(dirname(output_jsonl), recursive = TRUE, showWarnings = FALSE)
if (file.exists(output_jsonl)) {
  invisible(file.remove(output_jsonl))
}

if (use_cache) {
  dir.create(cache_dir, recursive = TRUE, showWarnings = FALSE)
}

cache_path_for_celex <- function(celex) {
  safe_name <- gsub("[^A-Za-z0-9._-]", "_", celex)
  file.path(cache_dir, paste0(safe_name, ".json"))
}

load_cached_record <- function(celex) {
  if (!use_cache) {
    return(NULL)
  }

  path <- cache_path_for_celex(celex)
  if (!file.exists(path)) {
    return(NULL)
  }

  tryCatch(
    {
      jsonlite::fromJSON(path, simplifyVector = FALSE)
    },
    error = function(e) {
      NULL
    }
  )
}

save_cached_record <- function(celex, record) {
  if (!use_cache) {
    return(invisible(NULL))
  }

  path <- cache_path_for_celex(celex)
  cache_record <- record
  cache_record$cached_at_utc <- format(Sys.time(), tz = "UTC", usetz = TRUE)

  line <- jsonlite::toJSON(
    cache_record,
    auto_unbox = TRUE,
    na = "null",
    null = "null"
  )

  writeLines(line, con = path, useBytes = TRUE)
  invisible(NULL)
}

n_total <- length(celex_ids)
cache_hits <- 0L
cache_misses <- 0L
for (i in seq_along(celex_ids)) {
  celex <- celex_ids[[i]]
  url <- paste0("http://publications.europa.eu/resource/celex/", celex)

  cached <- load_cached_record(celex)

  if (!is.null(cached)) {
    record <- cached
    cache_hits <- cache_hits + 1L
    record$cache_hit <- TRUE
  } else {
    cache_misses <- cache_misses + 1L

    title_en <- safe_fetch_title(url, "en")
    title_da <- safe_fetch_title(url, "da")
    text_en <- safe_fetch_text(url, "en")
    text_da <- safe_fetch_text(url, "da")

    record <- list(
      celex = celex,
      resource_type = resource_type,
      url = url,
      title_en = title_en$value,
      title_da = title_da$value,
      text_en = text_en$text,
      text_da = text_da$text,
      text_source_en = text_en$source,
      text_source_da = text_da$source,
      chars_en = if (is.na(text_en$text)) NA_integer_ else nchar(text_en$text),
      chars_da = if (is.na(text_da$text)) NA_integer_ else nchar(text_da$text),
      error_title_en = title_en$error,
      error_title_da = title_da$error,
      error_text_en = text_en$error,
      error_text_da = text_da$error,
      fetched_at_utc = format(Sys.time(), tz = "UTC", usetz = TRUE),
      cache_hit = FALSE
    )

    save_cached_record(celex, record)
  }

  record$resource_type <- resource_type
  record$url <- url

  line <- jsonlite::toJSON(
    record,
    auto_unbox = TRUE,
    na = "null",
    null = "null"
  )

  cat(line, "\n", file = output_jsonl, append = TRUE, sep = "")

  if (i %% 25 == 0 || i == n_total) {
    message(
      sprintf(
        "Processed %d/%d (%s) [cache hit=%d, miss=%d]",
        i,
        n_total,
        celex,
        cache_hits,
        cache_misses
      )
    )
  }

  if (sleep_seconds > 0 && (is.null(record$cache_hit) || !isTRUE(record$cache_hit))) {
    Sys.sleep(sleep_seconds)
  }
}

message("Done. Wrote JSONL file: ", output_jsonl)
message("Cache summary - hits: ", cache_hits, ", misses: ", cache_misses)
