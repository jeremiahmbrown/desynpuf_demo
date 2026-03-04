{{ config(materialized='view') }}

with carrier as (
  select * from {{ source('desynpuf_raw', 'carrier_claims_a_2008_2010') }}
  union all
  select * from {{ source('desynpuf_raw', 'carrier_claims_b_2008_2010') }}
)

select
  c.*,

  c.DESYNPUF_ID as beneficiary_id,
  c.CLM_ID as claim_id,
  'carrier' as claim_type,

  try_strptime(c.CLM_FROM_DT, '%Y%m%d')::date as service_from_date,
  try_strptime(c.CLM_THRU_DT, '%Y%m%d')::date as service_thru_date,

  (
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_1 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_2 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_3 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_4 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_5 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_6 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_7 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_8 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_9 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_10 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_11 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_12 as decimal(18, 2)), 0) +
    coalesce(try_cast(c.LINE_NCH_PMT_AMT_13 as decimal(18, 2)), 0)
  ) as paid_amount,

  (
    {{ is_bh_icd9("c.ICD9_DGNS_CD_1") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_2") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_3") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_4") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_5") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_6") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_7") }} or
    {{ is_bh_icd9("c.ICD9_DGNS_CD_8") }}
  ) as has_bh_dx

from carrier as c

  
