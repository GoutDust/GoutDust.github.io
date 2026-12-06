# Step 5: Create the participant flow diagram
# Figure contract: trace the primary sample from 30,442 to 13,798 participants.
# One flow diagram; counts are unweighted and exclusions are adjacent differences.
# Export matching 8 x 8 inch PNG/PDF files. The manuscript legend supplies the
# figure title, so no title is drawn outside the plotting area.

if (!exists("results_dir")) results_dir <- "results"

if (!exists("flow_counts")) {
  flow_file <- file.path(results_dir, "step1_flow_counts.csv")
  if (!file.exists(flow_file)) {
    stop("Run Step 1 first to create results/step1_flow_counts.csv.")
  }
  flow_counts <- read.csv(flow_file, stringsAsFactors = FALSE)
}

flow_counts <- flow_counts[order(match(
  flow_counts$step,
  c(
    "Merged NHANES cycles",
    "Age 20-79 years",
    "Gout outcome available",
    "Organic dust exposure available",
    "Complete cases for primary model"
  )
)), ]

n <- flow_counts$n

if (length(n) != 5 || anyNA(n) || any(!is.finite(n)) ||
    any(n < 0) || any(n != floor(n)) || any(diff(n) > 0)) {
  stop("The flow_counts object does not have the expected five sequential counts.")
}

box_labels <- c(
  paste0("NHANES 2007-2012 merged sample\nN = ", n[1]),
  paste0("Adults aged 20-79 years\nN = ", n[2]),
  paste0("Gout status available\nN = ", n[3]),
  paste0("Organic dust exposure available\nN = ", n[4]),
  paste0("Complete cases for primary model\nN = ", n[5])
)

exclusion_labels <- c(
  paste0("Excluded: outside age range\nn = ", n[1] - n[2]),
  paste0("Excluded: gout status missing\nn = ", n[2] - n[3]),
  paste0("Excluded: exposure status missing\nn = ", n[3] - n[4]),
  paste0("Excluded: missing primary-model data\nn = ", n[4] - n[5])
)

draw_flowchart <- function() {
  par(mar = c(0, 0, 0, 0), family = "sans")
  plot.new()
  # Explicit plot bounds leave safe space around every label and box.
  plot.window(
    xlim = c(0, 12.8), ylim = c(0.7, 11.5),
    xaxs = "i", yaxs = "i"
  )

  centers <- c(10.5, 8.3, 6.1, 3.9, 1.7)
  box_left <- 0.8
  box_right <- 7.2
  box_height <- 1.15

  for (i in seq_along(centers)) {
    rect(
      xleft = box_left,
      ybottom = centers[i] - box_height / 2,
      xright = box_right,
      ytop = centers[i] + box_height / 2,
      col = "white",
      border = "#2F5597",
      lwd = 2
    )

    text(
      x = (box_left + box_right) / 2,
      y = centers[i],
      labels = box_labels[i],
      cex = 1.05
    )
  }

  for (i in 1:4) {
    arrows(
      x0 = 4,
      y0 = centers[i] - box_height / 2,
      x1 = 4,
      y1 = centers[i + 1] + box_height / 2,
      length = 0.12,
      angle = 20,
      code = 2,
      lwd = 1.5
    )

    mid_y <- (centers[i] + centers[i + 1]) / 2

    segments(
      x0 = 4,
      y0 = mid_y,
      x1 = 7.8,
      y1 = mid_y,
      lwd = 1.2,
      col = "gray40"
    )

    text(
      x = 9.9,
      y = mid_y,
      labels = exclusion_labels[i],
      cex = 0.9
    )
  }

  # Deliberately omit an in-image title. A title() call with zero top margin
  # previously placed "Participant selection" partly outside the device.
}

png(
  filename = file.path(results_dir, "figure1_flowchart.png"),
  width = 2400,
  height = 2400,
  res = 300
)
draw_flowchart()
dev.off()

pdf(
  file = file.path(results_dir, "figure1_flowchart.pdf"),
  width = 8,
  height = 8
)
draw_flowchart()
dev.off()
