{{ config(materialized='view') }}

select
  beneficiary_id,
  claim_id,
  claim_type,

  min(service_from_date) as service_from_date,
  max(service_thru_date) as service_thru_date,

  min(admit_date) as admit_date,
  max(discharge_date) as discharge_date,

  max(utilization_day_count) as utilization_day_count,

  max(paid_amount) as paid_amount,
  count(*) as segment_row_count,

  bool_or(has_bh_dx) as has_bh_dx

from {{ ref('stg_inpatient_segments') }}
group by 1, 2, 3
