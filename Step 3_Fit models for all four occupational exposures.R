# Step 3: Survey-weighted models for all four occupational exposures
# Run the revised Step 1 first.

library(dplyr)
library(survey)

if (!exists("analysis_data") ||
    !exists("full_design") ||
    !exists("make_domain_design")) {
  stop("Run the revised Step 1 first.")
}

options(survey.lonely.psu = "adjust")

# Recode exposures from the variables already merged in Step 1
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

exposure_map <- c(
  mineral_dust = "mineral_dust",
  organic_dust = "organic_dust",
  diesel_exhaust = "diesel_exhaust",
  other_fumes = "other_fumes"
)

covariates <- c(
  "RIDAGEYR", "sex", "race", "edu",
  "INDFMPIR", "BMXBMI", "smoke"
)

fit_exposure_model <- function(exposure_name, exposure_variable) {
  model_variables <- c(
    "case_id", "gout", exposure_variable,
    covariates, "weight", "stratum", "psu"
  )

  model_data <- analysis_data %>%
    dplyr::filter(
      dplyr::if_all(
        dplyr::all_of(model_variables),
        ~ !is.na(.x)
      )
    )

  design <- make_domain_design(model_data)

  model_formula <- stats::reformulate(
    c(exposure_variable, covariates),
    response = "gout"
  )

  fit <- survey::svyglm(
    model_formula,
    design = design,
    family = quasibinomial()
  )

  model_summary <- summary(fit)
  beta <- stats::coef(fit)[exposure_variable]
  ci <- stats::confint(fit)[exposure_variable, ]
  p_value <- model_summary$coefficients[
    exposure_variable, "Pr(>|t|)"
  ]

  data.frame(
    exposure = exposure_name,
    N = nrow(model_data),
    gout_cases = sum(model_data$gout == 1),
    exposed_n = sum(model_data[[exposure_variable]] == 1),
    exposed_gout_cases = sum(
      model_data$gout == 1 &
        model_data[[exposure_variable]] == 1
    ),
    adjusted_OR = exp(beta),
    CI_lower = exp(ci[1]),
    CI_upper = exp(ci[2]),
    p_value = p_value
  )
}

exposure_results <- dplyr::bind_rows(
  lapply(names(exposure_map), function(exposure_name) {
    fit_exposure_model(
      exposure_name,
      unname(exposure_map[exposure_name])
    )
  })
)

exposure_results$p_holm <- stats::p.adjust(
  exposure_results$p_value,
  method = "holm"
)

cat("\nFour occupational exposure models:\n")
print(exposure_results, row.names = FALSE)

write.csv(
  exposure_results,
  file.path(results_dir, "step3_four_exposure_models_domain.csv"),
  row.names = FALSE
)
