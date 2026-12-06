# Sensitivity analysis:
# Fit secondary occupational-exposure models without requiring
# nonmissing organic dust exposure.

library(dplyr)
library(survey)

if (!exists("nhanes_all") ||
    !exists("full_design") ||
    !exists("make_domain_design") ||
    !exists("exposure_results")) {
  stop(
    "Run the revised Step 1 and Step 3 first ",
    "in the current R session."
  )
}

options(survey.lonely.psu = "adjust")

if (!exists("results_dir")) results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

core_covariates <- c(
  "RIDAGEYR", "sex", "race", "edu",
  "INDFMPIR", "BMXBMI", "smoke"
)

exposure_specs <- data.frame(
  exposure_label = c(
    "Mineral dust",
    "Occupational exhaust fumes",
    "Other gases, vapors, or fumes"
  ),
  exposure_variable = c(
    "mineral_dust",
    "occupational_exhaust",
    "other_fumes"
  ),
  primary_model_key = c(
    "mineral_dust",
    "diesel_exhaust",
    "other_fumes"
  ),
  stringsAsFactors = FALSE
)

fit_exposure_without_organic_requirement <- function(
    exposure_label,
    exposure_variable,
    primary_model_key) {

  model_variables <- c(
    "case_id",
    "gout",
    exposure_variable,
    core_covariates,
    "weight",
    "stratum",
    "psu"
  )

  # Use age-eligible participants with complete data for this
  # exposure model, without requiring organic_dust to be observed.
  model_data <- nhanes_all %>%
    dplyr::filter(
      RIDAGEYR >= 20,
      RIDAGEYR <= 79,
      weight > 0
    ) %>%
    dplyr::filter(
      dplyr::if_all(
        dplyr::all_of(model_variables),
        ~ !is.na(.x)
      )
    )

  if (nrow(model_data) == 0) {
    stop("No complete cases for: ", exposure_label)
  }

  design <- make_domain_design(model_data)

  model_formula <- stats::reformulate(
    c(exposure_variable, core_covariates),
    response = "gout"
  )

  fit <- survey::svyglm(
    model_formula,
    design = design,
    family = quasibinomial()
  )

  coefficient_table <- summary(fit)$coefficients
  confidence_intervals <- stats::confint(fit)

  beta <- stats::coef(fit)[exposure_variable]
  ci <- confidence_intervals[exposure_variable, ]
  p_value <- coefficient_table[
    exposure_variable,
    "Pr(>|t|)"
  ]

  primary_result <- exposure_results %>%
    dplyr::filter(exposure == primary_model_key)

  if (nrow(primary_result) != 1) {
    stop(
      "Could not find exactly one primary-cohort result for: ",
      primary_model_key
    )
  }

  data.frame(
    exposure = exposure_label,

    primary_cohort_N = primary_result$N,
    expanded_cohort_N = nrow(model_data),
    participants_with_missing_organic_dust =
      sum(is.na(model_data$organic_dust)),
    gout_cases_among_those_participants = sum(
      model_data$gout == 1 &
        is.na(model_data$organic_dust)
    ),

    primary_cohort_OR = primary_result$adjusted_OR,
    primary_cohort_CI_lower = primary_result$CI_lower,
    primary_cohort_CI_upper = primary_result$CI_upper,
    primary_cohort_p = primary_result$p_value,

    expanded_cohort_OR = exp(beta),
    expanded_cohort_CI_lower = exp(ci[1]),
    expanded_cohort_CI_upper = exp(ci[2]),
    expanded_cohort_p = p_value,

    row.names = NULL
  )
}

organic_completeness_sensitivity <- dplyr::bind_rows(
  lapply(seq_len(nrow(exposure_specs)), function(i) {
    fit_exposure_without_organic_requirement(
      exposure_label = exposure_specs$exposure_label[i],
      exposure_variable = exposure_specs$exposure_variable[i],
      primary_model_key = exposure_specs$primary_model_key[i]
    )
  })
)

cat("\nExposure-specific cohorts without the organic dust completeness requirement:\n")
print(organic_completeness_sensitivity, row.names = FALSE)

write.csv(
  organic_completeness_sensitivity,
  file.path(
    results_dir,
    "step3_sensitivity_without_organic_completeness_requirement.csv"
  ),
  row.names = FALSE
)
