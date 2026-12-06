# Step 10: Format updated Table 2
# Requires the updated exposure_results object from Step 3.

library(dplyr)

if (!exists("exposure_results")) {
  stop("Run the updated Step 3 first.")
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

table2 <- exposure_results %>%
  dplyr::mutate(
    exposure_label = dplyr::recode(
      exposure,
      mineral_dust = "Mineral dust",
      organic_dust = "Organic dust",
      diesel_exhaust = "Occupational exhaust fumes",
      other_fumes = "Other gases, vapors, or fumes"
    ),
    adjusted_OR_95CI = sprintf(
      "%.2f (%.2f-%.2f)",
      adjusted_OR,
      CI_lower,
      CI_upper
    ),
    p_value_formatted = format_p(p_value),
    p_holm_formatted = format_p(p_holm)
  ) %>%
  dplyr::select(
    exposure_label,
    N,
    gout_cases,
    exposed_n,
    exposed_gout_cases,
    adjusted_OR_95CI,
    p_value_formatted,
    p_holm_formatted
  ) %>%
  dplyr::rename(
    Exposure = exposure_label,
    `Gout cases` = gout_cases,
    `Exposed participants` = exposed_n,
    `Gout cases among exposed` = exposed_gout_cases,
    `Adjusted OR (95% CI)` = adjusted_OR_95CI,
    `P value` = p_value_formatted,
    `Holm-adjusted P value` = p_holm_formatted
  )

cat("\nUpdated Table 2:\n")
print(table2, row.names = FALSE)

write.csv(
  table2,
  file.path(results_dir, "step10_table2_exposure_models_domain.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
