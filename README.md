# How Fast Does Chicago Approve New Business Licenses?

**PA 446: Coding for Civic Technology, Final Project**
Author: Gulshan Mastonova | December 2026

## Project overview
New businesses in Chicago can't open until the city approves their license. The city's
performance target is about 15 days. This project asks: **Can the type and location of a 
new business license application predict if it's approved within 15 days, and are
quick approvals shared equitably across Chicago neighborhood?**

**Key findings**
- Most licenses are usually approved in 2 days (the median), but **36.5%** take more than 15 days. 
- **License type drives delays:** only 19% of Retail Food and 1% of Tobacco licenses are 
approved within 15 days, compared to the 95% + for Limited Business and Pop-Up Retail licenses.
- The decision tree using license type showed **84.8% test accuracy**; a location-only model
  did no better than guessing (63.1%).
- Low-income neighborhoods look slower overall, but this comes from their **higher share of
  slow license types**, not from different treatment of the same licenses.

## Data
The first dataset (Business Licenses (r5kz-chrr)) was obtained from the City of Chicago Data Portal through Socrata API. 
The second dataset ACS 5-year estimates, 2023 (median income, poverty), by ZIP code was obtained from
the U.S. Census Bureau using the Census API method. 
The scope: new license applications (application type "ISSUE") that were created between January 2023
through December 2025. After cleaning: 17,192 licenses were approved in Chicago.

## Repository structure

```
data/
  raw/                 raw downloads from the APIs
  clean/               cleaned data, cleaning log, missing-value summary
scripts/
  01_get_data.R        download data (Chicago Data Portal + Census APIs)
  02_clean_data.R      clean data, build target, join Census data
  03_analysis.R        exploratory charts and decision trees
  render_reports.R     generate parameterized reports
reports/
  report.Rmd / .html   main report (findings, decision tree, ethics)
  area_report.Rmd      parameterized report template
  area_reports/        generated reports for 5 community areas
  figures/             saved charts
```
 
## How to produce
1. Clone this repo and open the `.Rproj` file in RStudio.
2. Install the required packages: 
```r
   install.packages(c("jsonlite", "dplyr", "readr", "janitor", "lubridate", "stringr",
                      "forcats", "tidyr", "ggplot2", "rpart", "rpart.plot", "knitr",
                      "rmarkdown", "here", "scales"))
   ```
3. Get a free Census API key at https://api.census.gov/data/key_signup.html and save it
in your `.Renviron` file as `CENSUS KEY API=your key` then restart R.
4. Run the scripts in the order:
    a. `scripts/01_get_data.R`: downloads the raw data
    b. `scripts/02_clean_data.R`: creates `data/clean/licenses_clean.rds`
    c. `scripts/03_analysis.R` (optional): exploratory charts and models
    d. Knit `reports/report.Rmd`: the main report
    e. `scripts/render_reports.R`: generates the 5 community area reports
Note: the data portal is updated daily, so re-downloading may give slightly different 
numbers. The data I used in this analysis is included in `data/raw`.

## Use of AI tools
I used AI, when I did the topic research for this project. AI offered few options, which 
I wasn't interested in, then I wrote my own ideas and AI helped me to figure out the
research question. Once, I was at the process of writing codes, I wasn't heavily relying 
on AI, instead I referred back to my notes, class presentations, in-class exercises,
and weekly assignments. I referred to Claude, once I was stuck and couldn't find the
coding error. Though, it was not always hundred percent correct. Sometimes, I had to refer
to RStudio help center. 












