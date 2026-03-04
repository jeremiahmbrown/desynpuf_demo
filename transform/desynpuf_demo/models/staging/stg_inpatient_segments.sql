{{ config(materialized='view') }}

select
  ip.*,

  ip.DESYNPUF_ID as beneficiary_id,
  ip.CLM_ID as claim_id,
  'inpatient' as claim_type,

  try_strptime(ip.CLM_FROM_DT, '%Y%m%d')::date as service_from_date,
  try_strptime(ip.CLM_THRU_DT, '%Y%m%d')::date as service_thru_date,

  try_strptime(ip.CLM_ADMSN_DT, '%Y%m%d')::date as admit_date,
  try_strptime(ip.NCH_BENE_DSCHRG_DT, '%Y%m%d')::date as discharge_date,

  try_cast(ip.CLM_PMT_AMT as decimal(18,2)) as paid_amount,
  try_cast(ip.CLM_UTLZTN_DAY_CNT as integer) as utilization_day_count,

  (
    {{ is_bh_icd9("ip.ADMTNG_ICD9_DGNS_CD") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_1") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_2") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_3") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_4") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_5") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_6") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_7") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_8") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_9") }} or
    {{ is_bh_icd9("ip.ICD9_DGNS_CD_10") }}
  ) as has_bh_dx

from {{ source('desynpuf_raw', 'inpatient_claims_2008_2010') }} as ip
