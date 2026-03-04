{{ config(materialized='view') }}

select
  beneficiary_id,
  claim_id,
  claim_type,

  min(service_from_date) as service_from_date,
  max(service_thru_date) as service_thru_date,

  sum(coalesce(paid_amount, 0)) as paid_amount,
  count(*) as line_count,

  bool_or(has_bh_dx) as has_bh_dx

from {{ ref('stg_outpatient_lines') }}
group by 1, 2, 3
