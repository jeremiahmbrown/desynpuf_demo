#!/usr/bin/env Rscript

# =============================================================================
# DE-SynPUF PMPM + Utilization Analysis (from dbt mart)
# =============================================================================
#
# PURPOSE
# - This script reads the dbt-built mart `mart_member_year_pmpm_util` from the
#   local DuckDB warehouse file and runs a set of "starter" claims analytics:
#     1) PMPM cost summary by year (paid dollars)
#     2) Service mix by year (inpatient vs outpatient vs carrier/professional)
#     3) Utilization rates by year (claims per 1,000 member-months)
#     4) Distribution checks (quantiles, top-cost members) on a sampled subset
#
# WHY THIS SCRIPT EXISTS (analytics engineering mindset)
# - dbt produces durable, documented datasets (marts) in the warehouse.
# - R is then used for analysis and visualization without re-implementing the
#   transformation logic in notebooks/scripts.
#
# WHAT THIS SCRIPT ASSUMES
# - You have already run dbt to build the mart.
# - The mart grain is one row per beneficiary-year (member-year):
#     beneficiary_id + year is the logical key.
# - Coverage months are year-level totals (0–12), so this script focuses on
#   year-level PMPM/utilization (not monthly time series).
#
# INPUTS
# - DuckDB file: ~/code/dbt/desynpuf_demo/warehouse/desynpuf.duckdb
#   Override via env var: DESYNPUF_DUCKDB_PATH
#
# OUTPUTS
# - Prints summary tables to the console.
# - (Optional) You can write CSVs by uncommenting the write.csv lines.
#
# RUN
#   cd ~/code/dbt/desynpuf_demo
#   Rscript r/analyze_pmpm_mart.R
#
# NOTE ON LOCKING
# - This script uses read_only=TRUE to avoid write-lock conflicts with dbt.
#   If you keep a DuckDB connection open in an IDE and run dbt at the same time,
#   DuckDB may report a file lock conflict.

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(dplyr)
  library(readr)
  library(tibble)
})

# -----------------------------
# Configuration
# -----------------------------
default_db_path <- file.path(
  Sys.getenv("HOME"),
  "code", "dbt", "desynpuf_demo", "warehouse", "desynpuf.duckdb"
)

db_path <- Sys.getenv("DESYNPUF_DUCKDB_PATH", unset = default_db_path)
db_path <- normalizePath(db_path, mustWork = TRUE)

# Distribution/EDA can be done on the full mart because the mart is typically
# much smaller than the raw claims tables. If your mart grows large, you can
# control sampling via env var:
#   DESYNPUF_SAMPLE_N=100000  (sample ~100k rows)
#   DESYNPUF_SAMPLE_N=0       (disable sampling; pull all rows)
sample_n_env <- Sys.getenv("DESYNPUF_SAMPLE_N", unset = "")
sample_n <- suppressWarnings(as.integer(sample_n_env))
if (!nzchar(sample_n_env) || is.na(sample_n)) sample_n <- NA_integer_

# -----------------------------
# Helpers
# -----------------------------
q <- function(con, sql) {
  dbGetQuery(con, sql) %>% as_tibble()
}

sql_ident <- function(x) {
  # Minimal quoting for DuckDB identifiers
  paste0('"', gsub('"', '""', x, fixed = TRUE), '"')
}

cat("\nDuckDB file:\n  ", db_path, "\n", sep = "")

drv <- duckdb::duckdb()
con <- dbConnect(drv, dbdir = db_path, read_only = TRUE)
if (!dbIsValid(con)) {
  stop(
    "DuckDB connection is not valid.\n",
    "Common causes:\n",
    "- Another process holds an exclusive lock on the DuckDB file (close IDE/extension connections).\n",
    "- The DuckDB file path is wrong or the file is missing.\n",
    "- The current R session has a stale DuckDB driver/connection (restart R and try again)."
  )
}

# -----------------------------
# Locate the mart relation (schema can vary depending on dbt schema naming)
# -----------------------------
mart_name <- "mart_member_year_pmpm_util"
mart_loc <- q(con, sprintf("
  select table_schema, table_name, table_type
  from information_schema.tables
  where table_name = '%s'
  order by table_schema
", mart_name))

if (nrow(mart_loc) == 0) {
  stop(
    "Could not find relation '", mart_name, "' in DuckDB file.\n",
    "Did you run dbt to build the mart?"
  )
}

mart_schema <- mart_loc$table_schema[[1]]
mart_rel <- paste(sql_ident(mart_schema), sql_ident(mart_name), sep = ".")

cat("\nMart relation:\n  ", mart_rel, " (", mart_loc$table_type[[1]], ")\n", sep = "")

# -----------------------------
# Sanity checks: grain + key columns
# -----------------------------
cat("\n=== Sanity checks ===\n")
sanity <- q(con, sprintf("
  select
    count(*) as rows,
    count(distinct beneficiary_id) as distinct_beneficiaries,
    count(distinct cast(year as varchar)) as distinct_years,
    count(distinct beneficiary_id || '-' || cast(year as varchar)) as distinct_beneficiary_years
  from %s
", mart_rel))
print(sanity)

total_rows <- as.numeric(sanity$rows[[1]])
if (is.na(total_rows) || total_rows <= 0) stop("Could not determine mart row count.")

# Show available years (helps interpret time coverage)
years <- q(con, sprintf("
  select year, count(*) as member_year_rows
  from %s
  group by 1
  order by 1
", mart_rel))
print(years)

# -----------------------------
# Core analysis 1: PMPM by year (paid dollars)
# -----------------------------
cat("\n=== PMPM cost by year (paid) ===\n")

# We compute year-level totals in SQL, then compute PMPM and rates in R.
year_totals <- q(con, sprintf("
  select
    year,
    sum(total_paid) as total_paid,
    sum(member_months_any) as member_months_any,
    sum(inpatient_paid) as inpatient_paid,
    sum(outpatient_paid) as outpatient_paid,
    sum(carrier_paid) as carrier_paid,
    sum(inpatient_claims) as inpatient_claims,
    sum(outpatient_claims) as outpatient_claims,
    sum(carrier_claims) as carrier_claims
  from %s
  group by 1
  order by 1
", mart_rel))

year_totals <- year_totals %>%
  mutate(
    total_paid_pmpm = if_else(member_months_any > 0, total_paid / member_months_any, NA_real_),
    inpatient_paid_pmpm = if_else(member_months_any > 0, inpatient_paid / member_months_any, NA_real_),
    outpatient_paid_pmpm = if_else(member_months_any > 0, outpatient_paid / member_months_any, NA_real_),
    carrier_paid_pmpm = if_else(member_months_any > 0, carrier_paid / member_months_any, NA_real_),
    inpatient_claims_per_1000_mm = if_else(member_months_any > 0, 1000 * inpatient_claims / member_months_any, NA_real_),
    outpatient_claims_per_1000_mm = if_else(member_months_any > 0, 1000 * outpatient_claims / member_months_any, NA_real_),
    carrier_claims_per_1000_mm = if_else(member_months_any > 0, 1000 * carrier_claims / member_months_any, NA_real_)
  )

print(year_totals)

# -----------------------------
# Core analysis 2: service mix by year (share of total paid)
# -----------------------------
cat("\n=== Service mix by year (share of paid dollars) ===\n")

mix <- year_totals %>%
  transmute(
    year,
    inpatient_share = if_else(total_paid > 0, inpatient_paid / total_paid, NA_real_),
    outpatient_share = if_else(total_paid > 0, outpatient_paid / total_paid, NA_real_),
    carrier_share = if_else(total_paid > 0, carrier_paid / total_paid, NA_real_)
  )

print(mix)

# -----------------------------
# Distribution checks on a sampled subset
# -----------------------------
cat("\n=== Distribution checks (sampled) ===\n")
if (is.na(sample_n)) {
  sample_n <- if (total_rows <= 1e6) 0L else 100000L
}

if (sample_n <= 0 || sample_n >= total_rows) {
  cat("Pulling all ", format(total_rows, big.mark = ","), " rows from ", mart_rel, "\n", sep = "")
  sample_df <- q(con, sprintf("select * from %s", mart_rel))
} else {
  cat("Sampling N = ", sample_n, " rows from ", mart_rel, "\n", sep = "")
  sample_df <- q(con, sprintf("
    select *
    from %s
    using sample %d rows
  ", mart_rel, sample_n))
}

if (!("total_paid_pmpm" %in% names(sample_df))) {
  warning("Column total_paid_pmpm not found in sample; computing from total_paid/member_months_any.")
  sample_df <- sample_df %>%
    mutate(total_paid_pmpm = if_else(member_months_any > 0, total_paid / member_months_any, NA_real_))
}

quantiles_total_paid_pmpm <- quantile(
  sample_df$total_paid_pmpm,
  probs = c(0, .25, .5, .75, .9, .95, .99, 1),
  na.rm = TRUE
)
cat("\nQuantiles of total_paid_pmpm (sample):\n")
print(quantiles_total_paid_pmpm)

top10 <- sample_df %>%
  arrange(desc(total_paid_pmpm)) %>%
  slice_head(n = 10) %>%
  select(any_of(c(
    "beneficiary_id", "year", "member_months_any", "total_paid", "total_paid_pmpm",
    "inpatient_paid", "outpatient_paid", "carrier_paid",
    "inpatient_claims", "outpatient_claims", "carrier_claims"
  )))

cat("\nTop 10 member-years by total_paid_pmpm (sample):\n")
print(top10)

# Optional: write the sampled dataset for local exploration (commented out by default)
# dir.create("r/outputs", recursive = TRUE, showWarnings = FALSE)
# readr::write_csv(sample_df, file = "r/outputs/mart_member_year_pmpm_util_sample.csv")

cat("\nDone.\n")

# Cleanly release the DuckDB file handle so dbt (writes) or IDE tools can use it.
# We intentionally disconnect at the *end* (not via on.exit), because `source()`
# evaluates expressions one-by-one and an on.exit handler would fire too early.
try(dbDisconnect(con, shutdown = !interactive()), silent = TRUE)
rm(con, drv)
