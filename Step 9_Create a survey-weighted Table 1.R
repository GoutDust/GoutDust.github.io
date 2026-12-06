# Step 9: Create a survey-weighted Table 1
# Run the revised Step 1 first.

library(survey)
library(dplyr)

options(survey.lonely.psu = "adjust")

if (!exists("analysis_data") ||
    !exists("make_domain_design")) {
  stop("Run the revised Step 1 first.")
}

if (!exists("results_dir")) results_dir <- "results"
dir.create(results_dir, showWarnings = FALSE)

# Prepare labels for Table 1
table_data <- analysis_data %>%
  dplyr::mutate(
    exposure_group = factor(
      organic_dust,
      levels = c(0, 1),
      labels = c("Unexposed", "Exposed")
    ),

    sex_group = factor(sex),

    race_group = factor(
      as.character(race),
      levels = c("1", "2", "3", "4", "5"),
      labels = c(
        "Mexican American",
        "Other Hispanic",
        "Non-Hispanic White",
        "Non-Hispanic Black",
        "Other race"
      )
    ),

    # Education now contains only NHANES categories 1-5.
    # Refused/don't know responses were treated as missing in Step 1.
    education_group = factor(
      as.character(edu),
      levels = c("1", "2", "3", "4", "5"),
      labels = c(
        "Less than 9th grade",
        "9th-11th grade",
        "High school graduate",
        "Some college or associate degree",
        "College graduate or above"
      )
    ),

    smoking_history = factor(
      smoke,
      levels = c(0, 1),
      labels = c("No", "Yes")
    ),

    gout_status = factor(
      gout,
      levels = c(0, 1),
      labels = c("No gout", "Gout")
    )
  )

# Create the survey-domain design for the primary analytic sample
table_design <- make_domain_design(table_data)

continuous_variables <- c(
  "RIDAGEYR",
  "INDFMPIR",
  "BMXBMI"
)

categorical_variables <- c(
  "sex_group",
  "race_group",
  "education_group",
  "smoking_history",
  "gout_status"
)

variable_labels <- c(
  RIDAGEYR = "Age, years",
  INDFMPIR = "Poverty income ratio",
  BMXBMI = "Body mass index",
  sex_group = "Sex",
  race_group = "Race and ethnicity",
  education_group = "Education",
  smoking_history = "Ever smoked at least 100 cigarettes",
  gout_status = "Self-reported physician-diagnosed gout"
)

# Survey-adjusted P value for each characteristic
get_p_value <- function(variable, variable_type) {
  if (variable_type == "continuous") {
    test_formula <- stats::as.formula(
      paste(variable, "~ exposure_group")
    )

    return(
      survey::svyttest(
        test_formula,
        design = table_design
      )$p.value
    )
  }

  test_formula <- stats::as.formula(
    paste("~", variable, "+ exposure_group")
  )

  survey::svychisq(
    test_formula,
    design = table_design,
    statistic = "F"
  )$p.value
}

# Survey-weighted mean and standard error within exposure group
get_weighted_mean <- function(variable, group_name) {
  group_design <- subset(
    table_design,
    exposure_group == group_name
  )

  result <- survey::svymean(
    stats::as.formula(paste("~", variable)),
    design = group_design
  )

  c(
    estimate = as.numeric(stats::coef(result)[1]),
    se = as.numeric(survey::SE(result)[1])
  )
}

table1_rows <- list()
row_number <- 1

# Continuous characteristics
for (variable in continuous_variables) {
  p_value <- get_p_value(variable, "continuous")

  unexposed <- get_weighted_mean(
    variable,
    "Unexposed"
  )

  exposed <- get_weighted_mean(
    variable,
    "Exposed"
  )

  table1_rows[[row_number]] <- data.frame(
    characteristic = variable_labels[[variable]],
    category = "",
    unexposed_n = sum(
      table_data$exposure_group == "Unexposed"
    ),
    unexposed_weighted = sprintf(
      "%.2f (SE %.2f)",
      unexposed["estimate"],
      unexposed["se"]
    ),
    exposed_n = sum(
      table_data$exposure_group == "Exposed"
    ),
    exposed_weighted = sprintf(
      "%.2f (SE %.2f)",
      exposed["estimate"],
      exposed["se"]
    ),
    p_value = p_value,
    stringsAsFactors = FALSE
  )

  row_number <- row_number + 1
}

# Create indicator variables for weighted categorical percentages
indicator_map <- list()

for (variable in categorical_variables) {
  levels_in_variable <- levels(table_data[[variable]])

  for (level in levels_in_variable) {
    indicator_name <- paste0(
      "indicator_",
      make.names(paste(variable, level, sep = "_"))
    )

    table_data[[indicator_name]] <- as.numeric(
      table_data[[variable]] == level
    )

    indicator_map[[paste(variable, level, sep = "___")]] <-
      indicator_name
  }
}

# Rebuild the survey-domain design so it includes the indicator variables
table_design <- make_domain_design(table_data)

# Categorical characteristics
for (variable in categorical_variables) {
  p_value <- get_p_value(variable, "categorical")
  levels_in_variable <- levels(table_data[[variable]])

  unexposed_design <- subset(
    table_design,
    exposure_group == "Unexposed"
  )

  exposed_design <- subset(
    table_design,
    exposure_group == "Exposed"
  )

  for (i in seq_along(levels_in_variable)) {
    level <- levels_in_variable[i]

    indicator_name <- indicator_map[[paste(variable, level, sep = "___")]]

    unexposed_prop <- survey::svymean(
      stats::as.formula(paste("~", indicator_name)),
      design = unexposed_design
    )

    exposed_prop <- survey::svymean(
      stats::as.formula(paste("~", indicator_name)),
      design = exposed_design
    )

    unexposed_n <- sum(
      table_data$exposure_group == "Unexposed" &
        table_data[[variable]] == level
    )

    exposed_n <- sum(
      table_data$exposure_group == "Exposed" &
        table_data[[variable]] == level
    )

    table1_rows[[row_number]] <- data.frame(
      characteristic = if (i == 1) {
        variable_labels[[variable]]
      } else {
        ""
      },
      category = level,
      unexposed_n = unexposed_n,
      unexposed_weighted = sprintf(
        "%.1f%%",
        100 * as.numeric(stats::coef(unexposed_prop)[1])
      ),
      exposed_n = exposed_n,
      exposed_weighted = sprintf(
        "%.1f%%",
        100 * as.numeric(stats::coef(exposed_prop)[1])
      ),
      p_value = if (i == 1) p_value else NA_real_,
      stringsAsFactors = FALSE
    )

    row_number <- row_number + 1
  }
}

table1 <- dplyr::bind_rows(table1_rows)

cat("\nUpdated survey-weighted Table 1:\n")
print(table1, row.names = FALSE)

write.csv(
  table1,
  file.path(results_dir, "step9_table1_weighted_domain.csv"),
  row.names = FALSE,
  fileEncoding = "UTF-8"
)
