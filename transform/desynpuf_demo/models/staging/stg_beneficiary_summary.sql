{{ config(materialized='view') }}

with unioned as (
  select
    2008 as year,
    *
  from {{ source('desynpuf_raw', 'beneficiary_summary_2008') }}

  union all

  select
    2009 as year,
    *
  from {{ source('desynpuf_raw', 'beneficiary_summary_2009') }}

  union all

  select
    2010 as year,
    *
  from {{ source('desynpuf_raw', 'beneficiary_summary_2010') }}
)

select
  unioned.*,

  -- canonical keys
  DESYNPUF_ID as beneficiary_id,
  DESYNPUF_ID || '-' || cast(year as varchar) as beneficiary_year_id,

  -- denominators for PMPM/utilization (months covered in the year)
  try_cast(BENE_HI_CVRAGE_TOT_MONS as integer) as part_a_coverage_months,
  try_cast(BENE_SMI_CVRAGE_TOT_MONS as integer) as part_b_coverage_months,
  try_cast(BENE_HMO_CVRAGE_TOT_MONS as integer) as hmo_coverage_months
from unioned
