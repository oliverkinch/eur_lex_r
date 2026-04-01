# load library
library(eurlex)

output_dir <- "data/celex_csv"
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

types <- c(
  "directive",
  "regulation",
  "decision",
  "recommendation",
  "intagr",
  "caselaw"
)

for (t in types) {
  # create query
  query <- elx_make_query(t, include_date_transpos = FALSE)
  
  # execute query
  results <- elx_run_query(query)
  
  celex_ids <- results$celex
  
  # save csv per type
  write.csv(
    data.frame(celex = celex_ids),
    file.path(output_dir, paste0("celex_ids_", t, ".csv")),
    row.names = FALSE
  )
}
