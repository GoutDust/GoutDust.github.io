# GoutDust analysis code

Occupational organic dust exposure and prevalent gout in US adults, NHANES 2007–2012.

Project website: https://goutdust.github.io/

Repository: https://github.com/GoutDust/GoutDust.github.io

Current code release: [v1.0.1](https://github.com/GoutDust/GoutDust.github.io/tree/v1.0.1).
This patch removes a clipped in-image title from Figure 1, improves label margins,
and connects the exclusion branches to the main flow. Sample counts and statistical
results are unchanged. The original v1.0.0 tag remains available.

## Reproduce the analysis

The code archive contains all R analysis scripts, the workflow entry point, the NHANES downloader, and this README. Extract the archive and open a terminal in the extracted project directory. Alternatively, clone the repository.

The verified environment was R 4.6.1 with survey 4.5, dplyr 1.2.1, and haven 2.5.5. The workflow also requires ggplot2. Exact session information for the original run is retained in results/session_info.txt in the GitHub repository. Dependencies are not version-locked.

Install the packages in an R console:

```r
install.packages(c("haven", "dplyr", "survey", "ggplot2"), repos = "https://cloud.r-project.org")
```

Then run from the project directory:

```sh
Rscript scripts/download_data.R
Rscript run_analysis.R
```

For an existing data directory:

```sh
Rscript run_analysis.R "--data-dir=D:/your-data/nhanes"
```

The downloader retrieves 21 public NHANES XPT files from CDC: DEMO, OCQ, MCQ, BMX, SMQ, ALQ, and BIOPRO for cycles E, F, and G (2007–2008, 2009–2010, and 2011–2012). It checks the XPT format before saving. Individual-level data are not redistributed.

The entry point runs Steps 1–13 and step3a sequentially in one R session. Outputs are created in results/, including summary CSV files, participant flow and forest plots, and session information. The archive does not need pre-existing result files.

Verify the primary model in results/step2_primary_model_domain.csv: N = 13798, gout_cases = 572, and adjusted_OR approximately 1.4170955.

## Code map

| Steps | Purpose |
| --- | --- |
| 1 | Merge data, recode variables, and construct the complete survey design |
| 2–4 and 3a | Primary model, exposure comparisons, expanded-cohort sensitivity analyses, PR, and standardized prevalence |
| 5–6 | Participant flow and forest plot |
| 7–8 | Alcohol/creatinine sensitivity analyses and exposure duration |
| 9–12 | Descriptive and formatted result tables |
| 13 | Occupation, industry, and mutually adjusted exposure models |

All models use the revised survey-domain workflow. The code variable diesel_exhaust corresponds to OCQ550 and is described on the website as occupational exhaust fumes.

## Supporting outputs

Detailed summary results and figures remain in the repository's results/ directory. The landing page presents a study overview and the primary finding. Removing detailed outputs from the landing page does not make the public repository or its history private.

## Website maintenance

The following commands are for a full repository checkout; they are not needed to run the analysis from the code archive.

```sh
python scripts/build_site.py
python -m http.server 8000
```

The build script updates the primary result, packages the R scripts into downloads/GoutDust-analysis-code.zip, and checks local links. GitHub Actions publishes index.html, assets/, and downloads/ on pushes to main. The website address remains https://goutdust.github.io/.

## Data and access

Original data: https://wwwn.cdc.gov/nchs/nhanes/search/datapage.aspx

Exposure documentation: https://wwwn.cdc.gov/Nchs/Data/Nhanes/Public/2007/DataFiles/OCQ_E.htm

This repository has no code licence specified. Public availability does not by itself grant an open-source licence. No DOI archive has been assigned. The website does not claim that the study has been published or peer reviewed.
