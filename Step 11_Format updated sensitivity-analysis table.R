# Step 11: Format updated sensitivity-analysis table
# Requires updated primary_result from Step 2
# and updated step7_results.

library(dplyr)

if (!exists("primary_result") || !exists("step7_results")) {
  stop("Run the updated Step 2 and Step 7 first.")
}

if (!exists("results_dir")) results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

format_p <- function(p) {
  ifelse(
    is.na(p),
    "-",
    ifelse(p < 0.001, "<0.001", sprintf("%.3f", p))
  )
}

primary_row <- primary_result %>%
  dplyr::transmute(
    Model = "Primary model",
    N = N,
    `Gout cases` = gout_cases,
    `Adjusted OR (95% CI)` = sprintf(
      "%.2f (%.2f-%.2f)",
      adjusted_OR,
      CI_lower,
      CI_upper
    ),
    `P value` = format_p(p_value)
  )

sensitivity_rows <- step7_results %>%
  dplyr::transmute(
    Model = model,
    N = N,
    `Gout cases` = gout_cases,
    `Adjusted OR (95% CI)` = sprintf(
      "%.2f (%.2f-%.2f)",
      adjusted_OR,
      CI_lower,
      CI_upper
    ),
    `P value` = format_p(p_value)
  )

table3 <- dplyr::bind_rows(
  primary_row,
  sensitivity_rows
)

cat("\nUpdated Table 3:\n")
print(table3, row.names = FALSE)

write.csv(
  table3,
  file.path(results_dir, "step11_table3_sensitivity_models_domain.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
