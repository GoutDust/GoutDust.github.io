# Step 1: Import and merge NHANES 2007-2012 data
# Creates:
#   nhanes_all
#   full_design
#   make_domain_design()
#   analysis_data
#   results/step1_flow_counts.csv
#   results/step1_exposure_counts.csv

# Working directory is the repository root (see run_analysis.R).

library(haven)
library(dplyr)
library(survey)

options(survey.lonely.psu = "adjust")

if (!exists("data_dir")) data_dir <- "data"
if (!exists("results_dir")) results_dir <- "results"

dir.create(results_dir, showWarnings = FALSE)

# Check that all required XPT files are present
cycles <- c("E", "F", "G")
modules <- c("DEMO", "OCQ", "MCQ", "BMX", "SMQ")

required_files <- unlist(
  lapply(cycles, function(cycle) {
    paste0(modules, "_", cycle, ".xpt")
  })
)

missing_files <- required_files[
  !file.exists(file.path(data_dir, required_files))
]

if (length(missing_files) > 0) {
  stop(
    "Missing XPT files in the data folder: ",
    paste(missing_files, collapse = ", ")
  )
}

# Read and merge one NHANES cycle
read_cycle <- function(cycle) {
  demo <- haven::read_xpt(
    file.path(data_dir, paste0("DEMO_", cycle, ".xpt"))
  ) %>%
    dplyr::select(
      SEQN, RIDAGEYR, RIAGENDR, RIDRETH1, DMDEDUC2,
      INDFMPIR, WTMEC2YR, SDMVSTRA, SDMVPSU
    )

  ocq <- haven::read_xpt(
    file.path(data_dir, paste0("OCQ_", cycle, ".xpt"))
  ) %>%
    dplyr::select(
      SEQN,
      OCD390G, OCD231, OCD241, OCD391, OCD392,
      OCQ510, OCQ530, OCQ540, OCQ550, OCQ570
    )

  mcq <- haven::read_xpt(
    file.path(data_dir, paste0("MCQ_", cycle, ".xpt"))
  ) %>%
    dplyr::select(SEQN, MCQ160N)

  bmx <- haven::read_xpt(
    file.path(data_dir, paste0("BMX_", cycle, ".xpt"))
  ) %>%
    dplyr::select(SEQN, BMXBMI)

  smq <- haven::read_xpt(
    file.path(data_dir, paste0("SMQ_", cycle, ".xpt"))
  ) %>%
    dplyr::select(SEQN, SMQ020)

  dat <- Reduce(
    function(x, y) dplyr::full_join(x, y, by = "SEQN"),
    list(demo, ocq, mcq, bmx, smq)
  )

  dat$cycle <- cycle
  dat
}

# Pool the three cycles
nhanes_all <- dplyr::bind_rows(
  read_cycle("E"),
  read_cycle("F"),
  read_cycle("G")
)

# Recode variables while retaining the full pooled sample
nhanes_all <- nhanes_all %>%
  dplyr::mutate(
    gout = dplyr::case_when(
      MCQ160N == 1 ~ 1L,
      MCQ160N == 2 ~ 0L,
      TRUE ~ NA_integer_
    ),

    organic_dust = dplyr::case_when(
      OCQ530 == 1 ~ 1L,
      OCQ530 == 2 ~ 0L,
      TRUE ~ NA_integer_
    ),

    mineral_dust = dplyr::case_when(
      OCQ510 == 1 ~ 1L,
      OCQ510 == 2 ~ 0L,
      TRUE ~ NA_integer_
    ),

    occupational_exhaust = dplyr::case_when(
      OCQ550 == 1 ~ 1L,
      OCQ550 == 2 ~ 0L,
      TRUE ~ NA_integer_
    ),

    other_fumes = dplyr::case_when(
      OCQ570 == 1 ~ 1L,
      OCQ570 == 2 ~ 0L,
      TRUE ~ NA_integer_
    ),

    sex = factor(
      RIAGENDR,
      levels = c(1, 2),
      labels = c("Male", "Female")
    ),

    race = factor(RIDRETH1),

    # Retain the five substantive education categories.
    # NHANES codes 7 (refused) and 9 (don't know) become missing.
    edu_code = dplyr::case_when(
      as.numeric(DMDEDUC2) %in% 1:5 ~ as.numeric(DMDEDUC2),
      TRUE ~ NA_real_
    ),
    edu = factor(edu_code, levels = 1:5),

    # SMQ020: ever smoked at least 100 cigarettes
    smoke = dplyr::case_when(
      SMQ020 == 1 ~ 1,
      SMQ020 == 2 ~ 0,
      TRUE ~ NA_real_
    ),

    # Reconstruct longest-held occupation and industry categories
    # using the NHANES questionnaire skip pattern.
    longest_industry_code = dplyr::case_when(
      as.numeric(OCD390G) == 2 ~ as.numeric(OCD231),
      as.numeric(OCD390G) %in% c(1, 3) ~ as.numeric(OCD391),
      TRUE ~ NA_real_
    ),

    longest_occupation_code = dplyr::case_when(
      as.numeric(OCD390G) == 2 ~ as.numeric(OCD241),
      as.numeric(OCD390G) %in% c(1, 3) ~ as.numeric(OCD392),
      TRUE ~ NA_real_
    ),

    longest_industry_code = dplyr::if_else(
      longest_industry_code %in% c(98, 99),
      NA_real_,
      longest_industry_code
    ),

    longest_occupation_code = dplyr::if_else(
      longest_occupation_code %in% c(98, 99),
      NA_real_,
      longest_occupation_code
    ),

    longest_industry = factor(longest_industry_code),
    longest_occupation = factor(longest_occupation_code),

    # Analysis identifiers and pooled MEC weight
    case_id = paste(cycle, SEQN, sep = "_"),
    weight = WTMEC2YR / 3,

    # Retain the original NHANES masked variance variables
    stratum = SDMVSTRA,
    psu = SDMVPSU
  )

# Build the survey design before restricting the sample to adults
# or complete cases. Keep records with valid positive MEC weights
# and nonmissing design variables.
survey_design_data <- nhanes_all %>%
  dplyr::filter(
    !is.na(weight),
    weight > 0,
    !is.na(SDMVSTRA),
    !is.na(SDMVPSU)
  )

full_design <- survey::svydesign(
  ids = ~SDMVPSU,
  strata = ~SDMVSTRA,
  weights = ~weight,
  data = survey_design_data,
  nest = TRUE
)

# Helper for model-specific survey subpopulations.
# model_data must contain case_id. Variables joined after Step 1,
# such as alcohol or serum creatinine, are added to the subset design.
make_domain_design <- function(model_data) {
  if (!"case_id" %in% names(model_data)) {
    stop("model_data must contain case_id.")
  }

  ids <- unique(model_data$case_id)

  if (any(!ids %in% full_design$variables$case_id)) {
    stop("Some case_id values are not present in full_design.")
  }

  domain_design <- subset(full_design, case_id %in% ids)

  matched_rows <- match(
    domain_design$variables$case_id,
    model_data$case_id
  )

  extra_variables <- setdiff(
    names(model_data),
    names(domain_design$variables)
  )

  for (variable in extra_variables) {
    domain_design$variables[[variable]] <-
      model_data[[variable]][matched_rows]
  }

  domain_design
}

# Define the primary analytic sample for flow counts and descriptive outputs
adults <- nhanes_all %>%
  dplyr::filter(
    RIDAGEYR >= 20,
    RIDAGEYR <= 79
  )

gout_known <- adults %>%
  dplyr::filter(!is.na(gout))

exposure_known <- gout_known %>%
  dplyr::filter(!is.na(organic_dust))

primary_model_variables <- c(
  "gout", "organic_dust", "RIDAGEYR", "sex", "race", "edu",
  "INDFMPIR", "BMXBMI", "smoke", "weight", "stratum", "psu"
)

analysis_data <- exposure_known %>%
  dplyr::filter(
    weight > 0,
    dplyr::if_all(
      dplyr::all_of(primary_model_variables),
      ~ !is.na(.x)
    )
  )

# Participant flow
flow_counts <- data.frame(
  step = c(
    "Merged NHANES cycles",
    "Age 20-79 years",
    "Gout outcome available",
    "Organic dust exposure available",
    "Complete cases for primary model"
  ),
  n = c(
    dplyr::n_distinct(nhanes_all$case_id),
    dplyr::n_distinct(adults$case_id),
    dplyr::n_distinct(gout_known$case_id),
    dplyr::n_distinct(exposure_known$case_id),
    dplyr::n_distinct(analysis_data$case_id)
  )
)

cat("\nParticipant flow counts:\n")
print(flow_counts)

cat("\nFinal primary analytic sample:", nrow(analysis_data), "\n")
cat("Gout cases:", sum(analysis_data$gout == 1), "\n")
cat("Organic dust exposed:",
    sum(analysis_data$organic_dust == 1), "\n")
cat("Organic dust unexposed:",
    sum(analysis_data$organic_dust == 0), "\n")

# Unweighted exposure counts in the primary analytic sample
exposure_counts <- analysis_data %>%
  dplyr::group_by(organic_dust) %>%
  dplyr::summarise(
    participants = dplyr::n(),
    gout_cases = sum(gout == 1),
    .groups = "drop"
  )

cat("\nExposure counts in the primary analytic sample:\n")
print(exposure_counts)

# Save outputs
write.csv(
  flow_counts,
  file.path(results_dir, "step1_flow_counts.csv"),
  row.names = FALSE
)

write.csv(
  exposure_counts,
  file.path(results_dir, "step1_exposure_counts.csv"),
  row.names = FALSE
)
