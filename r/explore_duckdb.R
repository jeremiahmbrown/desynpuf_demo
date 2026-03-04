#!/usr/bin/env Rscript

suppressPackageStartupMessages({
  library(DBI)
  library(duckdb)
  library(tidyverse)
})

default_db_path <- file.path(
  Sys.getenv("HOME"),
  "code", "dbt", "desynpuf_demo", "warehouse", "desynpuf.duckdb"
)

db_path <- Sys.getenv("DESYNPUF_DUCKDB_PATH", unset = default_db_path)
db_path <- normalizePath(db_path, mustWork = TRUE)

con <- dbConnect(duckdb::duckdb(), dbdir = db_path, read_only = TRUE)
on.exit({
  try(dbDisconnect(con, shutdown = TRUE), silent = TRUE)
}, add = TRUE)

q <- function(sql) dbGetQuery(con, sql)

cat("DuckDB file:\n  ", db_path, "\n\n", sep = "")

cat("Schemas:\n")
print(q("select schema_name from information_schema.schemata order by schema_name"))
cat("\n")

cat("Relations matching '%outpatient%':\n")
print(q("
  select table_schema, table_name, table_type
  from information_schema.tables
  where lower(table_name) like '%outpatient%'
  order by table_schema, table_type, table_name
"))
cat("\n")

loc <- q("
  select table_schema
  from information_schema.tables
  where table_name = 'int_outpatient_claims'
  order by table_schema
  limit 1
")

if (nrow(loc) == 0) {
  stop("Could not find a relation named 'int_outpatient_claims' in this DuckDB file.")
}

schema <- loc$table_schema[[1]]
rel <- sprintf('"%s"."%s"', schema, "int_outpatient_claims")

cat("Using int_outpatient_claims at:\n  ", rel, "\n\n", sep = "")

cat("Row counts + distinct keys:\n")
print(q(sprintf("
  select
    count(*) as rows,
    count(distinct beneficiary_id) as distinct_beneficiaries,
    count(distinct claim_id) as distinct_claims
  from %s
", rel)))
cat("\n")

cat("Line count distribution (if present):\n")
res <- try(q(sprintf("
  select line_count, count(*) as claims
  from %s
  group by 1
  order by line_count desc
", rel)), silent = TRUE)
if (inherits(res, "try-error")) {
  cat("  (No line_count column found; skipping.)\n")
} else {
  print(res)
}

## Query pmpm mart

pmpm <- dbGetQuery(
  con,
  "select * from raw_mart.mart_member_year_pmpm_util
  limit 10000"
)

dbGetQuery(
  con,
  "select count(*) as rows from raw_mart.mart_member_year_pmpm_util"
)

pmpm |> 
  group_by(year) |> 
  summarize(
    year_total_paid = sum(total_paid, na.rm = TRUE)
  )
