# Step 8: Corrected organic dust exposure-duration analyses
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

# OCQ540 is the total number of exposure years across jobs.
# NHANES records exposure lasting less than one year as 0.
duration_analysis <- analysis_data %>%
  dplyr::mutate(
    OCQ540_num = as.numeric(haven::zap_labels(OCQ540)),
    duration_years = dplyr::case_when(
      organic_dust == 0 ~ 0,
      organic_dust == 1 &
        !is.na(OCQ540_num) &
        OCQ540_num >= 0 &
        OCQ540_num < 80 ~ OCQ540_num,
      TRUE ~ NA_real_
    ),
    duration_group = dplyr::case_when(
      organic_dust == 0 ~ "Never exposed",
      organic_dust == 1 &
        !is.na(duration_years) &
        duration_years < 5 ~ "<5 years",
      organic_dust == 1 &
        duration_years >= 5 &
        duration_years <= 9 ~ "5-9 years",
      organic_dust == 1 &
        duration_years >= 10 &
        duration_years < 80 ~ "10+ years",
      TRUE ~ NA_character_
    )
  )

# Categorical analysis: never exposed is the reference group
categorical_data <- duration_analysis %>%
  dplyr::filter(!is.na(duration_group)) %>%
  dplyr::mutate(
    duration_group = factor(
      duration_group,
      levels = c(
        "Never exposed",
        "<5 years",
        "5-9 years",
        "10+ years"
      )
    )
  )

duration_group_counts <- categorical_data %>%
  dplyr::group_by(duration_group) %>%
  dplyr::summarise(
    participants = dplyr::n(),
    gout_cases = sum(gout == 1),
    unweighted_gout_prevalence = mean(gout == 1),
    .groups = "drop"
  )

cat("\nUpdated duration-group counts:\n")
print(duration_group_counts)

categorical_design <- make_domain_design(categorical_data)

fit_duration_categorical <- survey::svyglm(
  gout ~ duration_group + RIDAGEYR + sex + race + edu +
    INDFMPIR + BMXBMI + smoke,
  design = categorical_design,
  family = quasibinomial()
)

categorical_summary <- summary(fit_duration_categorical)
categorical_ci <- stats::confint(fit_duration_categorical)

duration_terms <- grep(
  "^duration_group",
  names(stats::coef(fit_duration_categorical)),
  value = TRUE
)

duration_category_results <- data.frame(
  category = c(
    "Never exposed (reference)",
    "<5 years",
    "5-9 years",
    "10+ years"
  ),
  adjusted_OR = c(
    1,
    exp(stats::coef(fit_duration_categorical)[duration_terms])
  ),
  CI_lower = c(
    NA_real_,
    exp(categorical_ci[duration_terms, 1])
  ),
  CI_upper = c(
    NA_real_,
    exp(categorical_ci[duration_terms, 2])
  ),
  p_value = c(
    NA_real_,
    categorical_summary$coefficients[
      duration_terms, "Pr(>|t|)"
    ]
  )
)

cat("\nUpdated categorical duration model:\n")
print(duration_category_results, row.names = FALSE)

cat("\nOverall Wald test for duration group:\n")
duration_wald_test <- survey::regTermTest(
  fit_duration_categorical,
  ~duration_group
)
print(duration_wald_test)

# Continuous duration analysis among exposed participants only
continuous_data <- duration_analysis %>%
  dplyr::filter(
    organic_dust == 1,
    !is.na(duration_years)
  ) %>%
  dplyr::mutate(
    duration_decade = duration_years / 10
  )

continuous_design <- make_domain_design(continuous_data)

fit_duration_continuous <- survey::svyglm(
  gout ~ duration_decade + RIDAGEYR + sex + race + edu +
    INDFMPIR + BMXBMI + smoke,
  design = continuous_design,
  family = quasibinomial()
)

continuous_summary <- summary(fit_duration_continuous)
continuous_ci <- stats::confint(fit_duration_continuous)[
  "duration_decade",
]

duration_continuous_result <- data.frame(
  N = nrow(continuous_data),
  gout_cases = sum(continuous_data$gout == 1),
  adjusted_OR_per_10_years = exp(
    stats::coef(fit_duration_continuous)["duration_decade"]
  ),
  CI_lower = exp(continuous_ci[1]),
  CI_upper = exp(continuous_ci[2]),
  p_value = continuous_summary$coefficients[
    "duration_decade", "Pr(>|t|)"
  ]
)

cat("\nUpdated continuous duration model among exposed participants:\n")
print(duration_continuous_result, row.names = FALSE)

# Save updated outputs
write.csv(
  duration_group_counts,
  file.path(results_dir, "step8_corrected_domain_duration_counts.csv"),
  row.names = FALSE
)

write.csv(
  duration_category_results,
  file.path(results_dir, "step8_corrected_domain_duration_categories.csv"),
  row.names = FALSE
)

write.csv(
  duration_continuous_result,
  file.path(
    results_dir,
    "step8_corrected_domain_duration_continuous_exposed_only.csv"
  ),
  row.names = FALSE
)
