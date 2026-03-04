# desynpuf_demo (dbt + DuckDB)

This repo is a small, local analytics engineering demo project built around the **CMS DE-SynPUF Sample 1** dataset (a *synthetic* claims-like public use file). The goal is to practice **dbt fundamentals** (sources → staging → intermediate → marts, tests, docs, lineage) while also building intuition for **healthcare claims analytics** (PMPM, utilization, service mix).

## Purpose

I built this project to strengthen core **analytics engineering** skills (dbt, SQL, reproducible local workflows) and to develop a better mental model for **Medicaid-style claims data modeling and analysis** (member-month denominators, PMPM, utilization, and service mix).

Even though the source data here is synthetic and Medicare-flavored, the modeling patterns generalize to many real-world payer datasets (including Medicaid) and common downstream analytics questions. This repo is intentionally “small but realistic”: enough complexity to practice engineering habits without needing a full warehouse stack.

## Key lessons / takeaways

This project is intentionally small, but it surfaces a lot of “real” analytics engineering lessons:

- **Always define grain first.** For every dataset: what does one row represent, and what makes it unique?
- **Separate ingestion from transformation.** Load CSVs once into a stable `raw.*` layer, then iterate with dbt models that transform data inside the warehouse.
- **Use layered modeling.** Keep `stg` close to source (standardize names/types), do rollups/unions and domain logic in `int`, and publish analysis-ready marts in `mart`.
- **Claims data requires domain-specific rollups.** “Paid amount” may be line-level, claim-level, or repeated across segments; rollups must be validated to avoid over/under counting.
- **PMPM depends on a denominator contract.** Per-member-per-month metrics only make sense when coverage months are defined and bounded (0–12).
- **Treat tests as data contracts.** Tests like `not_null`, `accepted_values`, and `relationships` encode what must be true for downstream joins and metrics to be trustworthy.
- **dbt is a DAG runner, not a folder of SQL scripts.** `ref()` declares dependencies and lets dbt build in the correct order, generate lineage, and adapt to schema changes.

## About the data (synthetic)

DE-SynPUF is a **synthetic** dataset published by CMS for learning and prototyping. It is designed to *look like* real claims data, but the beneficiaries and claims are not real people.

- This project uses **Part A / Part B** style coverage month variables and claims domains that resemble common healthcare claims workflows.
- Even if your day job is “Medicaid analytics”, the transformation patterns and modeling choices here (member-year denominators, claim rollups, paid dollars, utilization rates) generalize well.

## What this project produces

In DuckDB, dbt builds:

- **`stg.*`**: lightly cleaned/typed “staging” views at (mostly) raw grain
- **`int.*`**: intermediate rollups/unions (e.g., claim-level rollups, unified claims)
- **`mart.*`**: analysis-ready marts, including a **member-year PMPM + utilization** mart

The “headline” mart is:

- `mart.mart_member_year_pmpm_util`
  - **Grain**: one row per beneficiary per year
  - **Measures**: total paid, paid PMPM, utilization rates, and service mix across inpatient/outpatient/carrier claim types

## Repository layout

```
dbt/desynpuf_demo/
  data/                  # local raw inputs (zips/extracted CSVs + docs/codebook)
  warehouse/             # local DuckDB file lives here
    desynpuf.duckdb
  ingest_raw_duckdb.py   # loads raw CSVs into DuckDB schema `raw`
  transform/             # dbt project
    desynpuf_demo/
      models/
        sources/         # dbt sources pointing at raw.* tables
        staging/         # stg_* models
        intermediate/    # int_* models
        marts/           # marts
  r/                     # R scripts for querying/EDA against marts
```

## What is intentionally not committed

To keep this repository portable and safe for public hosting, local runtime/data artifacts are ignored:

- `data/raw/` (downloaded DE-SynPUF zips and extracted CSVs)
- `warehouse/desynpuf.duckdb` (local DuckDB warehouse file)
- `transform/.venv/` (project-local Python environment)
- dbt build artifacts (`target/`, `logs/`, `dbt_packages/`)

## Quickstart (local)

This project runs anywhere you can run Python + dbt:

- **macOS / Linux**: use Terminal
- **Windows**: use **WSL2** (Ubuntu) for a Unix-like shell experience, or run the steps in another Linux environment

1) Place DE-SynPUF Sample 1 extracted CSVs in:

```text
data/raw/desynpuf/sample_1/extracted/
```

2) Load raw CSVs into DuckDB (creates `raw.*` tables):

```bash
cd ~/code/dbt/desynpuf_demo
python ingest_raw_duckdb.py
```

3) Build dbt models into `stg`, `int`, and `mart` schemas:

```bash
cd ~/code/dbt/desynpuf_demo/transform/desynpuf_demo
dbt debug
dbt build
```

4) Generate and browse docs + lineage:

```bash
dbt docs generate
dbt docs serve --port 8080
```

Then open `http://localhost:8080`.
