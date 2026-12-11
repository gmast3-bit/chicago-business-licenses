# ===========================================
# Part 1.
# 01_get_data.R
# Purpose: Download Chicago business license data (Data Portal API) 
#     and ZIP-code income/poverty data (Census API)
# ============================================

# Load packages
library(jsonlite)       # reads data from APIs  
library(dplyr)          # data wrangling
library(readr)          # saving CSV files

# Creating a folder for the raw data
dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

# ============================================
# Part 2. Build the API Query
# ============================================

# The API address for the Business Licenses dataset
base_url <- "https://data.cityofchicago.org/resource/r5kz-chrr.json"

# The columns we want to keep
select_cols <- c(
  "id", "license_id", "account_number",
  "license_description", "business_activity", "application_type",
  "application_created_date", "application_requirements_complete",
  "payment_date", "conditional_approval", 
  "license_approved_for_issuance", "date_issued", "license_status",
  "ward", "community_area", "community_area_name", "zip_code",
  "latitude", "longitude"
)

# The filter: only new applications created in 2023-2025
where_clause <- paste(
  "application_type = 'ISSUE'",
  "AND application_created_date >= '2023-01-01T00:00:00'",
  "AND application_created_date <  '2026-01-01T00:00:00'"
)

# Helper: retry a download up to 3 times if the server is busy
get_page <- function(url, tries = 3) {
  for (i in 1:tries) {
    result <- tryCatch(fromJSON(url), error = function(e) NULL)
    if (!is.null(result)) return(result)
    message("Server busy, waiting 10 seconds and retrying... (try ", i, ")")
    Sys.sleep(10)
  }
  stop("Server did not respond after ", tries, " tries. Try again later.")
}

# ==========================================
# Part 3. Download all rows, page by page
# ==========================================

page_size <- 10000   
offset    <- 0       
pages     <- list()  

repeat {
  query_url <- paste0(
    base_url, "?",
    "$select=", URLencode(paste(select_cols, collapse = ","), reserved = TRUE),
    "&$where=", URLencode(where_clause, reserved = TRUE),
    "&$order=id",
    "&$limit=", page_size,
    "&$offset=", offset
  )
  
page <- get_page(query_url)
  

if (length(page) == 0 || nrow(page) == 0) break
  

pages[[length(pages) + 1]] <- page
message("Downloaded ", offset + nrow(page), " rows so far...")
  
if (nrow(page) < page_size) break
  
# Otherwise, move to the next page
offset <- offset + page_size
}

licenses_raw <- bind_rows(pages)

nrow(licenses_raw)   
ncol(licenses_raw)   


# ==========================================
# Part 4. Save the raw license data
# ==========================================

write_csv(licenses_raw, "data/raw/business_licenses_raw.csv")

# ==========================================
# Part 5. Census API - ACS 5-year 2023, by ZIP-code (ZCTA)
# B19013_001E = median household income
# B17001_001E = population with poverty status determined
# B17001_002E = population below the poverty line
# B01003_001E = total population
# Note: -666666666 means "no estimate"; it is fixed in cleaning.
# ==========================================

census_key <- Sys.getenv("CENSUS_API_KEY")

if(census_key == "") {
  stop("No Census key found. Run Sys.setenv(CENSUS_API_KEY = 'your key') first.")
}

census_url <- paste0(
  "https://api.census.gov/data/2023/acs/acs5",
  "?get=NAME,B19013_001E,B17001_001E,B17001_002E,B01003_001E",
  "&for=zip%20code%20tabulation%20area:*",
  "&key=", census_key
)

census_matrix <- fromJSON(census_url)   

# The first row holds the column names, so use it as the header
census_raw <- as.data.frame(census_matrix[-1, ], stringAsFactors = FALSE)
names(census_raw) <- census_matrix[1, ]

nrow(census_raw)
ncol(census_raw)

write_csv(census_raw, "data/raw/census_zcta_raw.csv")

message("Done! Both raw files are saved in data/raw")




