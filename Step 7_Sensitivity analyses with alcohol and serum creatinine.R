# Step 7: Sensitivity analyses for alcohol history and serum creatinine
# Run the revised Step 1 first.

library(haven)
library(dplyr)
library(survey)

if (!exists("analysis_data") ||
    !exists("make_domain_design")) {
  stop("Run the revised Step 1 first.")
}

options(survey.lonely.psu = "adjust")

if (!exists("data_dir")) data_dir <- "data"
if (!exists("results_dir")) results_dir <- "results"

dir.create(results_dir, showWarnings = FALSE)

# Read ALQ101 and serum creatinine for each NHANES cycle
read_sensitivity_variables <- function(cycle) {
  alq <- haven::read_xpt(
    file.path(data_dir, paste0("ALQ_", cycle, ".xpt"))
  ) %>%
    dplyr::select(SEQN, ALQ101)

  biopro <- haven::read_xpt(
    file.path(data_dir, paste0("BIOPRO_", cycle, ".xpt"))
  ) %>%
    dplyr::select(SEQN, LBXSCR)

  dplyr::full_join(alq, biopro, by = "SEQN") %>%
    dplyr::mutate(cycle = cycle)
}

sensitivity_variables <- dplyr::bind_rows(
  read_sensitivity_variables("E"),
  read_sensitivity_variables("F"),
  read_sensitivity_variables("G")
)

sensitivity_data <- analysis_data %>%
  dplyr::left_join(
    sensitivity_variables,
    by = c("SEQN", "cycle")
  ) %>%
  dplyr::mutate(
    # ALQ101: at least 12 alcoholic drinks in any one year
    alcohol_history = dplyr::case_when(
      ALQ101 == 1 ~ 1,
      ALQ101 == 2 ~ 0,
      TRUE ~ NA_real_
    )
  )

covariates <- c(
  "RIDAGEYR", "sex", "race", "edu",
  "INDFMPIR", "BMXBMI", "smoke"
)

fit_sensitivity_model <- function(extra_variables, model_name) {
  model_variables <- c(
    "case_id", "gout", "organic_dust", covariates,
    "weight", "stratum", "psu", extra_variables
  )

  model_data <- sensitivity_data %>%
    dplyr::filter(
      dplyr::if_all(
        dplyr::all_of(model_variables),
        ~ !is.na(.x)
      )
    )

  design <- make_domain_design(model_data)

  model_formula <- stats::reformulate(
    c("organic_dust", covariates, extra_variables),
    response = "gout"
  )

  fit <- survey::svyglm(
    model_formula,
    design = design,
    family = quasibinomial()
  )

  model_summary <- summary(fit)
  beta <- stats::coef(fit)["organic_dust"]
  ci <- stats::confint(fit)["organic_dust", ]

  data.frame(
    model = model_name,
    N = nrow(model_data),
    gout_cases = sum(model_data$gout == 1),
    adjusted_OR = exp(beta),
    CI_lower = exp(ci[1]),
    CI_upper = exp(ci[2]),
    p_value = model_summary$coefficients[
      "organic_dust", "Pr(>|t|)"
    ]
  )
}

step7_results <- dplyr::bind_rows(
  fit_sensitivity_model(
    extra_variables = "alcohol_history",
    model_name = "Add alcohol consumption history"
  ),
  fit_sensitivity_model(
    extra_variables = c("alcohol_history", "LBXSCR"),
    model_name = "Add alcohol history and serum creatinine"
  )
)

cat("\nUpdated sensitivity analyses:\n")
print(step7_results, row.names = FALSE)

write.csv(
  step7_results,
  file.path(results_dir, "step7_sensitivity_models_domain.csv"),
  row.names = FALSE
)
