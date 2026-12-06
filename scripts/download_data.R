# Download the 21 public NHANES XPT files needed for the full analysis.
# Run from repository root: Rscript scripts/download_data.R
dir.create("data", showWarnings = FALSE)
modules <- c("DEMO", "OCQ", "MCQ", "BMX", "SMQ", "ALQ", "BIOPRO")
for (i in seq_along(c("E", "F", "G"))) {
  cycle <- c("E", "F", "G")[i]
  year <- c(2007, 2009, 2011)[i]
  for (module in modules) {
    name <- paste0(module, "_", cycle, ".xpt")
    path <- file.path("data", name)
    if (file.exists(path)) {
      haven::read_xpt(path, n_max = 1)
      next
    }
    url <- paste0("https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/", year, "/DataFiles/", name)
    message("Downloading ", name)
    tmp <- tempfile(fileext = ".xpt")
    tryCatch({
      download.file(url, tmp, mode = "wb", quiet = TRUE)
      haven::read_xpt(tmp, n_max = 1) # Reject HTML error pages before saving.
      if (!file.copy(tmp, path)) stop("Cannot save ", path)
    }, finally = unlink(tmp))
  }
}
