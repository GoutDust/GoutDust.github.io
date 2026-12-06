# Step 12: Format corrected duration table
# Requires updated duration_group_counts
# and duration_category_results from Step 8.

library(dplyr)

if (!exists("duration_group_counts") ||
    !exists("duration_category_results")) {
  stop("Run the updated Step 8 first.")
}

if (!exists("results_dir")) results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

duration_results_for_table <- duration_category_results %>%
  dplyr::mutate(
    duration_group = dplyr::case_when(
      category == "Never exposed (reference)" ~ "Never exposed",
      TRUE ~ category
    )
  ) %>%
  dplyr::select(
    duration_group,
    adjusted_OR,
    CI_lower,
    CI_upper,
    p_value
  )

table_s1_duration <- duration_group_counts %>%
  dplyr::mutate(
    duration_group = as.character(duration_group)
  ) %>%
  dplyr::left_join(
    duration_results_for_table,
    by = "duration_group"
  ) %>%
  dplyr::mutate(
    adjusted_OR_CI = dplyr::case_when(
      duration_group == "Never exposed" ~ "1.00 (Reference)",
      !is.na(adjusted_OR) ~ sprintf(
        "%.2f (%.2f-%.2f)",
        adjusted_OR,
        CI_lower,
        CI_upper
      ),
      TRUE ~ NA_character_
    ),
    p_value_formatted = dplyr::case_when(
      is.na(p_value) ~ "-",
      p_value < 0.001 ~ "<0.001",
      TRUE ~ sprintf("%.3f", p_value)
    ),
    unweighted_prevalence_formatted = sprintf(
      "%.1f%%",
      100 * unweighted_gout_prevalence
    )
  ) %>%
  dplyr::transmute(
    `Exposure duration` = duration_group,
    Participants = participants,
    `Gout cases` = gout_cases,
    `Unweighted gout prevalence` =
      unweighted_prevalence_formatted,
    `Adjusted OR (95% CI)` = adjusted_OR_CI,
    `P value` = p_value_formatted
  )

cat("\nUpdated Supplementary Table S1:\n")
print(table_s1_duration, row.names = FALSE)

write.csv(
  table_s1_duration,
  file.path(results_dir, "step12_table_s1_duration_domain.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)

cat("\nOverall duration Wald test:\n")
print(duration_wald_test)
