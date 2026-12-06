# Step 4: Survey-weighted PR and standardized prevalence estimates
# Run the revised Step 1 first.

library(survey)

if (!exists("analysis_data") ||
    !exists("make_domain_design")) {
  stop("Run the revised Step 1 first.")
}

options(survey.lonely.psu = "adjust")

nhanes_design <- make_domain_design(analysis_data)

# Adjusted prevalence ratio using survey-weighted modified Poisson regression
fit_pr <- survey::svyglm(
  gout ~ organic_dust + RIDAGEYR + sex + race + edu +
    INDFMPIR + BMXBMI + smoke,
  design = nhanes_design,
  family = quasipoisson(link = "log")
)

pr_term <- "organic_dust"
pr_beta <- stats::coef(fit_pr)[pr_term]
pr_ci <- stats::confint(fit_pr)[pr_term, ]
pr_p <- summary(fit_pr)$coefficients[
  pr_term, "Pr(>|t|)"
]

# Predictive margins, standardized to the same analytic sample
fit_for_margins <- survey::svyglm(
  gout ~ RIDAGEYR + sex + race + edu +
    INDFMPIR + BMXBMI + smoke,
  design = nhanes_design,
  family = quasibinomial()
)

standardized_prevalence <- survey::svypredmeans(
  fit_for_margins,
  groupfactor = ~organic_dust,
  predictat = c(0, 1)
)

prevalence_ci <- stats::confint(standardized_prevalence)

# Difference: exposed minus unexposed
prevalence_difference <- survey::svycontrast(
  standardized_prevalence,
  quote(`1` - `0`)
)

difference_estimate <- as.numeric(prevalence_difference)
difference_se <- as.numeric(survey::SE(prevalence_difference))
difference_ci <- stats::confint(prevalence_difference)

difference_p <- 2 * stats::pt(
  abs(difference_estimate / difference_se),
  df = survey::degf(nhanes_design),
  lower.tail = FALSE
)

step4_results <- data.frame(
  measure = c(
    "Adjusted prevalence ratio",
    "Standardized prevalence, unexposed",
    "Standardized prevalence, exposed",
    "Standardized prevalence difference"
  ),
  estimate = c(
    exp(pr_beta),
    stats::coef(standardized_prevalence)["0"],
    stats::coef(standardized_prevalence)["1"],
    difference_estimate
  ),
  CI_lower = c(
    exp(pr_ci[1]),
    prevalence_ci["0", 1],
    prevalence_ci["1", 1],
    difference_ci[1]
  ),
  CI_upper = c(
    exp(pr_ci[2]),
    prevalence_ci["0", 2],
    prevalence_ci["1", 2],
    difference_ci[2]
  ),
  p_value = c(
    pr_p,
    NA,
    NA,
    difference_p
  )
)

cat("\nUpdated prevalence estimates:\n")
print(step4_results, row.names = FALSE)

write.csv(
  step4_results,
  file.path(results_dir, "step4_prevalence_estimates_domain.csv"),
  row.names = FALSE
)
