# Step 13: Occupational/industry sensitivity analyses
# and mutually adjusted occupational-exposure model.
# Run the revised Step 1 first.

library(dplyr)
library(survey)

if (!exists("analysis_data") ||
    !exists("make_domain_design")) {
  stop("Run the revised Step 1 first.")
}

options(survey.lonely.psu = "adjust")

if (!exists("results_dir")) results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

# Recode the four exposure variables from the Step 1 questionnaire data
analysis_data <- analysis_data %>%
  dplyr::mutate(
    mineral_dust = dplyr::case_when(
      OCQ510 == 1 ~ 1,
      OCQ510 == 2 ~ 0,
      TRUE ~ NA_real_
    ),
    diesel_exhaust = dplyr::case_when(
      OCQ550 == 1 ~ 1,
      OCQ550 == 2 ~ 0,
      TRUE ~ NA_real_
    ),
    other_fumes = dplyr::case_when(
      OCQ570 == 1 ~ 1,
      OCQ570 == 2 ~ 0,
      TRUE ~ NA_real_
    )
  )

covariates <- c(
  "RIDAGEYR", "sex", "race", "edu",
  "INDFMPIR", "BMXBMI", "smoke"
)

required_variables <- c(
  "case_id", "gout", "organic_dust",
  "mineral_dust", "diesel_exhaust", "other_fumes",
  covariates, "weight", "stratum", "psu",
  "longest_occupation", "longest_industry"
)

missing_variables <- setdiff(
  required_variables,
  names(analysis_data)
)

if (length(missing_variables) > 0) {
  stop(
    "Missing required variables: ",
    paste(missing_variables, collapse = ", ")
  )
}

fit_organic_model <- function(data, extra_terms = character()) {
  model_formula <- stats::reformulate(
    c("organic_dust", covariates, extra_terms),
    response = "gout"
  )

  survey::svyglm(
    model_formula,
    design = make_domain_design(data),
    family = quasibinomial()
  )
}

extract_organic_result <- function(fit, data, model_name) {
  coefficient_table <- summary(fit)$coefficients
  confidence_intervals <- stats::confint(fit)
  term <- "organic_dust"

  data.frame(
    model = model_name,
    N = nrow(data),
    gout_cases = sum(data$gout == 1),
    adjusted_OR = exp(stats::coef(fit)[term]),
    CI_lower = exp(confidence_intervals[term, 1]),
    CI_upper = exp(confidence_intervals[term, 2]),
    p_value = coefficient_table[term, "Pr(>|t|)"],
    row.names = NULL
  )
}

run_job_sensitivity <- function(data, job_variable, job_label) {
  sensitivity_data <- data %>%
    dplyr::filter(!is.na(.data[[job_variable]]))

  core_fit_same_sample <- fit_organic_model(sensitivity_data)

  job_adjusted_fit <- fit_organic_model(
    sensitivity_data,
    extra_terms = job_variable
  )

  dplyr::bind_rows(
    extract_organic_result(
      core_fit_same_sample,
      sensitivity_data,
      paste0("Core model, same sample: ", job_label)
    ),
    extract_organic_result(
      job_adjusted_fit,
      sensitivity_data,
      paste0("Adjusted for ", job_label)
    )
  )
}

# Sensitivity models adjusted for longest-held occupation and industry
occupation_sensitivity <- run_job_sensitivity(
  analysis_data,
  "longest_occupation",
  "longest occupation"
)

industry_sensitivity <- run_job_sensitivity(
  analysis_data,
  "longest_industry",
  "longest industry proxy"
)

cat("\nOccupation sensitivity results:\n")
print(occupation_sensitivity, row.names = FALSE)

cat("\nIndustry sensitivity results:\n")
print(industry_sensitivity, row.names = FALSE)

write.csv(
  occupation_sensitivity,
  file.path(results_dir, "step13_occupation_sensitivity_domain.csv"),
  row.names = FALSE
)

write.csv(
  industry_sensitivity,
  file.path(results_dir, "step13_industry_sensitivity_domain.csv"),
  row.names = FALSE
)

# Mutually adjusted model including all four occupational exposures
joint_exposure_variables <- c(
  "case_id", "gout",
  "organic_dust", "mineral_dust",
  "diesel_exhaust", "other_fumes",
  covariates, "weight", "stratum", "psu"
)

joint_data <- analysis_data %>%
  dplyr::filter(
    dplyr::if_all(
      dplyr::all_of(joint_exposure_variables),
      ~ !is.na(.x)
    )
  )

joint_terms <- c(
  "organic_dust",
  "mineral_dust",
  "diesel_exhaust",
  "other_fumes"
)

joint_formula <- stats::reformulate(
  c(joint_terms, covariates),
  response = "gout"
)

joint_fit <- survey::svyglm(
  joint_formula,
  design = make_domain_design(joint_data),
  family = quasibinomial()
)

joint_ci <- stats::confint(joint_fit)
joint_coef <- stats::coef(joint_fit)
joint_coef_table <- summary(joint_fit)$coefficients

joint_exposure_results <- data.frame(
  exposure = joint_terms,
  N = nrow(joint_data),
  gout_cases = sum(joint_data$gout == 1),
  adjusted_OR = exp(joint_coef[joint_terms]),
  CI_lower = exp(joint_ci[joint_terms, 1]),
  CI_upper = exp(joint_ci[joint_terms, 2]),
  p_value = joint_coef_table[
    joint_terms, "Pr(>|t|)"
  ],
  row.names = NULL
)

cat("\nUpdated mutually adjusted exposure model:\n")
print(joint_exposure_results, row.names = FALSE)

write.csv(
  joint_exposure_results,
  file.path(results_dir, "step13_joint_exposure_model_domain.csv"),
  row.names = FALSE
)

# Compare the organic-dust-only and mutually adjusted models
# in the same joint-complete analytic sample.
joint_core_fit <- fit_organic_model(joint_data)

joint_core_result <- extract_organic_result(
  joint_core_fit,
  joint_data,
  "Core model, same joint-complete sample"
)

joint_organic_result <- joint_exposure_results %>%
  dplyr::filter(exposure == "organic_dust") %>%
  dplyr::transmute(
    model = "Joint exposure model",
    N,
    gout_cases,
    adjusted_OR,
    CI_lower,
    CI_upper,
    p_value
  )

joint_same_sample_comparison <- dplyr::bind_rows(
  joint_core_result,
  joint_organic_result
)

cat("\nSame-sample comparison:\n")
print(joint_same_sample_comparison, row.names = FALSE)

write.csv(
  joint_same_sample_comparison,
  file.path(
    results_dir,
    "step13_joint_model_same_sample_comparison_domain.csv"
  ),
  row.names = FALSE
)
