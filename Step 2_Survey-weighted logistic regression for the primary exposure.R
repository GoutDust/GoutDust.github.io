library(survey)

if (!exists("analysis_data") || !exists("make_domain_design")) {
  stop("Run the revised Step 1 script first.")
}

# Use the primary complete-case sample as a domain
nhanes_design <- make_domain_design(analysis_data)

fit_primary <- survey::svyglm(
  gout ~ organic_dust + RIDAGEYR + sex + race + edu +
    INDFMPIR + BMXBMI + smoke,
  design = nhanes_design,
  family = quasibinomial()
)

model_summary <- summary(fit_primary)
term <- "organic_dust"

beta <- coef(fit_primary)[term]
ci <- confint(fit_primary)[term, ]
p_value <- model_summary$coefficients[
  term, "Pr(>|t|)"
]

primary_result <- data.frame(
  N = nrow(analysis_data),
  gout_cases = sum(analysis_data$gout == 1),
  exposed_n = sum(analysis_data$organic_dust == 1),
  exposed_gout_cases = sum(
    analysis_data$gout == 1 &
      analysis_data$organic_dust == 1
  ),
  adjusted_OR = exp(beta),
  CI_lower = exp(ci[1]),
  CI_upper = exp(ci[2]),
  p_value = p_value
)

cat("Survey-design degrees of freedom:",
    survey::degf(nhanes_design), "\n\n")
print(primary_result, row.names = FALSE)

write.csv(
  primary_result,
  file.path(results_dir, "step2_primary_model_domain.csv"),
  row.names = FALSE
)
