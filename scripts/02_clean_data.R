install.packages(c("janitor", "lubridate", "stringr", "forcats", "tidyr"))

# =====================================
# 02_clean_data.R
# Purpose: Clean license data, check quality, build the target 
#          (quick approval), join Census data, save clean file
# Input: data/raw/business_licenses_raw.csv
#        data/raw/census_zcta_raw.csv
# Output: data/clean/licenses_clean.rds (and .csv)
# Run after 01_get_data.R
=======================================

# =====================================
# Part 1. Load packages and raw data
# =====================================

library(dplyr)
library(readr)
library(janitor)
library(lubridate)
library(stringr)
library(forcats)
library(tidyr)

dir.create("data/clean", recursive = TRUE, showWarnings = FALSE)

# Read everything as text first, then convert types ourselves
licenses_raw <- read_csv("data/raw/business_licenses_raw.csv",
                         col_types = cols(.default = col_character())) |>
  clean_names()

# ======================================
# Part 2. Convert date text ("2025-03-10T00:00:000") to dates 
# ======================================

to_date <- function(x) as.Date(substr(x, 1, 10))

licenses <- licenses_raw |>
  distinct(id, .keep_all = TRUE) |>
  mutate(across(c(application_created_date,
                  application_requirements_complete,
                  payment_date,
                  license_approved_for_issuance,
                  date_issued), to_date))


# ======================================
# Part 3. Quality check - missing values in each column
# ======================================

missing_summary <- licenses |>
  summarise(across(everything(), ~ sum(is.na(.)))) |>
  pivot_longer(everything(), names_to = "column", values_to = "n_missing") |>
  mutate(pct_missing = round(100 * n_missing / nrow(licenses), 1)) |>
  arrange(desc(n_missing))

print(missing_summary, n = Inf)


# ======================================
# Part 4. Cleaning decisions (row counts after each step)
# ======================================

n0 <- nrow(licenses)

# Decision 1. keep only businesses located in Chicago
# (businesses outside the city have no community area)

licenses <- licenses |> filter(!is.na(community_area))
n1 <- nrow(licenses)

# Decision 2. keep applications with both dates we need
# Clock starts when requirements are complete, stops at approval.
# (Pending or denied applications have no approval date).

licenses <- licenses |>
  filter(!is.na(application_requirements_complete),
         !is.na(license_approved_for_issuance))

n2 <- nrow(licenses)

# Decision 3. Calculate days to approval; drop negative values (errors)

licenses <- licenses |>
  mutate(days_to_approve = as.numeric(license_approved_for_issuance - 
                                        application_requirements_complete)) |>
  filter(days_to_approve >= 0)

n3 <- nrow(licenses)

cleaning_log <- tibble(
  step = c("Raw new applications (2023-2025)",
           "Located in Chicago (has community area)",
           "Has requirements-complete AND approval dates",
           "Non-negative approval time"),
  rows_remaining = c(n0, n1, n2, n3)
)

cleaning_log

# ===================================
# Part 5. Target variable + predictors
# quick_approval = 1 if approved within 15 days (the city's own
#                  permormance target), 0 otherwise
#=====================================

licenses <- licenses |>
  mutate(
    quick_approval = if_else(days_to_approve <= 15, 1, 0),
    
    # license type: 8 most common, the rest grouped as Other
    license_type = fct_lump_n(factor(license_description), n = 8,
                              other_level = "Other"),
    
    # number of business activites on the application
    n_activities = if_else(is.na(business_activity), 0,
                           str_count(business_activity, "\\|") + 1),
    
    # conditional approval (liquor licenses), Y/N
    conditional_approval = coalesce(conditional_approval, "N"),
    
    # when the clock started (month and year)
    start_month = month(application_requirements_complete, label = TRUE),
    start_year = factor(year(application_requirements_complete)),
    
    # location
    ward = factor(as.numeric(ward)),
    community_area_name = str_to_title(community_area_name),
    
    # 5 digit ZIP for the Census join 
    zip5 = str_sub(zip_code, 1, 5)
  )

#============================================
# Part 6. Clean Census data and join by ZIP code
# -666666666 is the Census code for "no estimate" -> NA
#============================================

census_clean <- census_raw |>
  transmute(
    zip5          = zip_code_tabulation_area,
    median_income = as.numeric(b19013_001e),
    pov_universe  = as.numeric(b17001_001e),
    pov_below     = as.numeric(b17001_002e)
  ) |>
  mutate(
    median_income = if_else(median_income < 0, NA_real_, median_income),
    poverty_rate = if_else(pov_universe > 0, pov_below / pov_universe, NA_real_)
  ) |>
  select(zip5, median_income, poverty_rate)

licenses <- licenses |>
  left_join(census_clean, by = "zip5") |>
  mutate(
    income_group = case_when(
      median_income < 50000 ~ "Low (<$50k)",
      median_income < 100000 ~ "Middle ($50k-$100k)",
      median_income >= 100000 ~ "High ($100k+)",
      TRUE ~ NA_character_
    ),
    income_group = factor(income_group,
                          levels = c("Low (<$50k)", "Middle ($50k-$100k)",
                                     "High ($100k+)"))
  )

# Share of licenses that matched a Census ZIP
mean(!is.na(licenses$median_income))


#==================================
# Part 7. Check the target and representativeness
#==================================

# Share of each outcome 
licenses |> count(quick_approval) |> mutate(share = round(n / sum(n), 3))

# How long do approvals take?
summary(licenses$days_to_approve)

# Community areas with the fewest applications
licenses |> count(community_area_name, sort = TRUE) |> tail(10)

# Quick approval rate by income group
licenses |>
  group_by(income_group) |>
  summarise(n = n(), quick_rate = round(mean(quick_approval), 3))

#======================================
# Part 8. Save the clean data
# LEAKAGE NOTE: approval date, issue date, payment date, license
# status and days to approve must NOT be used as predictors
#======================================

licenses_clean <- licenses |>
  select(id, quick_approval, days_to_approve,
         license_type, n_activities, conditional_approval,
         start_month, start_year,
         ward, community_area, community_area_name, zip5,
         median_income, poverty_rate, income_group,
         latitude, longitude)

write_rds(licenses_clean, "data/clean/licenses_clean.rds")
write_csv(licenses_clean, "data/clean/licenses_clean.csv")
write_csv(cleaning_log, "data/clean/cleaning_log.csv")
write_csv(missing_summary, "data/clean/missing_summary.csv")

message("Step 3 Done! Clean data saved in data/clean/")










