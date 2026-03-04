{{ config(materialized='view') }}

select
  op.*,

  op.DESYNPUF_ID as beneficiary_id,
  op.CLM_ID as claim_id,
  'outpatient' as claim_type,

  try_strptime(op.CLM_FROM_DT, '%Y%m%d')::date as service_from_date,
  try_strptime(op.CLM_THRU_DT, '%Y%m%d')::date as service_thru_date,

  try_cast(op.CLM_PMT_AMT as decimal(18,2)) as paid_amount,

  (
    {{ is_bh_icd9("op.ICD9_DGNS_CD_1") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_2") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_3") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_4") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_5") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_6") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_7") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_8") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_9") }} or
    {{ is_bh_icd9("op.ICD9_DGNS_CD_10") }}
  ) as has_bh_dx

from {{ source('desynpuf_raw', 'outpatient_claims_2008_2010') }} as op
