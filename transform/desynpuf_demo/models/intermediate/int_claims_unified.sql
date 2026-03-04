{{ config(materialized='view') }}

with outpatient as (
  select
    beneficiary_id,
    claim_id,
    claim_type,
    service_from_date,
    service_thru_date,
    paid_amount,
    has_bh_dx
  from {{ ref('int_outpatient_claims') }}
),
carrier as (
  select
    beneficiary_id,
    claim_id,
    claim_type,
    service_from_date,
    service_thru_date,
    paid_amount,
    has_bh_dx
  from {{ ref('stg_carrier_claims') }}
),
inpatient as (
  select
    beneficiary_id,
    claim_id,
    claim_type,
    service_from_date,
    service_thru_date,
    paid_amount,
    has_bh_dx
  from {{ ref('int_inpatient_claims') }}
)

select * from outpatient
union all
select * from carrier
union all
select * from inpatient
