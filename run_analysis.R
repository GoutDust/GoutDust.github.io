# Run from any directory: Rscript run_analysis.R --data-dir=/path/to/data
args <- commandArgs(trailingOnly = FALSE)
entry <- sub("^--file=", "", args[grepl("^--file=", args)])
root <- if (length(entry)) dirname(normalizePath(entry)) else getwd()
setwd(root)
user_args <- commandArgs(trailingOnly = TRUE)
data_arg <- sub("^--data-dir=", "", user_args[grepl("^--data-dir=", user_args)])
data_dir <- if (length(data_arg)) normalizePath(data_arg, mustWork = TRUE) else file.path(root, "data")
results_dir <- file.path(root, "results")
dir.create(results_dir, recursive = TRUE, showWarnings = FALSE)
packages <- c("haven", "dplyr", "survey", "ggplot2")
missing <- packages[!vapply(packages, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing)) stop("Install missing R packages: ", paste(missing, collapse = ", "))
scripts <- c(
  "Step1_Import and merge NHANES 2007-2012 data.R",
  "Step 2_Survey-weighted logistic regression for the primary exposure.R",
  "Step 3_Fit models for all four occupational exposures.R", "step3a.R",
  "Step 4_Estimate adjusted prevalence ratio and prevalence difference.R",
  "Step 5_Create the participant flow diagram.R",
  "Step 6_Create the forest plot for the four occupational exposures.R",
  "Step 7_Sensitivity analyses with alcohol and serum creatinine.R",
  "Step 8_Analyze organic dust exposure duration.R",
  "Step 9_Create a survey-weighted Table 1.R",
  "Step 10_Format Table 2 for the manuscript.R",
  "Step 11_Format updated sensitivity-analysis table.R", "step12_table_s1.R",
  "Step 13_Occupational and industry sensitivity analyses.R"
)
for (script in scripts) {
  message("Running: ", script)
  source(file.path(root, script), local = .GlobalEnv, encoding = "UTF-8")
}
writeLines(capture.output(sessionInfo()), file.path(results_dir, "session_info.txt"))
message("Finished. Results: ", results_dir)
