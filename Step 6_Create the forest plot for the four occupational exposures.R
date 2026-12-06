# Step 6: Create the forest plot for the four occupational exposures
# Run after Step 3 has created:
# results/step3_four_exposure_models_domain.csv

if (!requireNamespace("ggplot2", quietly = TRUE)) {
  install.packages("ggplot2")
}

library(ggplot2)

if (!exists("results_dir")) results_dir <- "results"

input_file <- file.path(
  results_dir,
  "step3_four_exposure_models_domain.csv"
)

if (!file.exists(input_file)) {
  stop(
    "Cannot find the updated Step 3 results file: ",
    input_file,
    "\nRun the updated Step 3 code first."
  )
}

plot_data <- read.csv(
  input_file,
  stringsAsFactors = FALSE
)

required_columns <- c(
  "exposure", "adjusted_OR", "CI_lower", "CI_upper"
)

missing_columns <- setdiff(required_columns, names(plot_data))

if (length(missing_columns) > 0) {
  stop(
    "Missing required columns in Step 3 results: ",
    paste(missing_columns, collapse = ", ")
  )
}

plot_data$exposure_label <- factor(
  plot_data$exposure,
  levels = c(
    "other_fumes",
    "diesel_exhaust",
    "mineral_dust",
    "organic_dust"
  ),
  labels = c(
    "Other gases, vapors, or fumes",
    "Occupational exhaust fumes",
    "Mineral dust",
    "Organic dust"
  )
)

if (anyNA(plot_data$exposure_label)) {
  stop("Unexpected exposure name found in the Step 3 results file.")
}

figure2 <- ggplot(
  plot_data,
  aes(x = adjusted_OR, y = exposure_label)
) +
  geom_vline(
    xintercept = 1,
    linetype = "dashed",
    linewidth = 0.5,
    color = "gray50"
  ) +
  geom_segment(
    aes(
      x = CI_lower,
      xend = CI_upper,
      yend = exposure_label
    ),
    linewidth = 0.7,
    color = "#315A7D"
  ) +
  geom_point(
    size = 2.8,
    color = "#315A7D"
  ) +
  scale_x_log10(
    breaks = c(0.75, 1, 1.25, 1.5, 2),
    limits = c(0.75, 2)
  ) +
  labs(
    x = "Adjusted odds ratio (95% CI)",
    y = NULL
  ) +
  theme_classic(base_size = 11) +
  theme(
    axis.text = element_text(color = "black"),
    axis.title.x = element_text(margin = margin(t = 8)),
    axis.line.y = element_blank(),
    axis.ticks.y = element_blank()
  )

print(figure2)

ggsave(
  filename = file.path(results_dir, "figure2_exposure_forest.pdf"),
  plot = figure2,
  width = 7,
  height = 4.5,
  device = "pdf"
)

ggsave(
  filename = file.path(results_dir, "figure2_exposure_forest.png"),
  plot = figure2,
  width = 7,
  height = 4.5,
  dpi = 600
)
