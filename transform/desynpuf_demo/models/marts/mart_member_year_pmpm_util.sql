{{ config(materialized='view') }}

with members as (
  select
    beneficiary_id,
    year,
    beneficiary_year_id,
    part_a_coverage_months,
    part_b_coverage_months,
    greatest(part_a_coverage_months, part_b_coverage_months) as member_months_any
  from {{ ref('stg_beneficiary_summary') }}
),
claims as (
  select
    beneficiary_id,
    extract(year from service_from_date) as year,
    claim_type,
    paid_amount,
    has_bh_dx
  from {{ ref('int_claims_unified') }}
  where service_from_date is not null
)

select
  m.beneficiary_id,
  m.year,
  m.beneficiary_year_id,

  m.part_a_coverage_months,
  m.part_b_coverage_months,
  m.member_months_any,

  -- utilization: counts of claims
  sum(case when c.claim_type = 'inpatient' then 1 else 0 end) as inpatient_claims,
  sum(case when c.claim_type = 'outpatient' then 1 else 0 end) as outpatient_claims,
  sum(case when c.claim_type = 'carrier' then 1 else 0 end) as carrier_claims,

  -- cost: total paid dollars by claim type
  sum(case when c.claim_type = 'inpatient' then c.paid_amount else 0 end) as inpatient_paid,
  sum(case when c.claim_type = 'outpatient' then c.paid_amount else 0 end) as outpatient_paid,
  sum(case when c.claim_type = 'carrier' then c.paid_amount else 0 end) as carrier_paid,
  sum(coalesce(c.paid_amount, 0)) as total_paid,

  -- PMPM (safe against divide-by-zero)
  case
    when m.member_months_any > 0 then sum(coalesce(c.paid_amount, 0)) / m.member_months_any
    else null
  end as total_paid_pmpm,

  -- BH slice (any dx 290-319 on the claim)
  sum(case when c.has_bh_dx then 1 else 0 end) as bh_claims,
  sum(case when c.has_bh_dx then coalesce(c.paid_amount, 0) else 0 end) as bh_paid,

  case
    when m.member_months_any > 0
      then sum(case when c.has_bh_dx then coalesce(c.paid_amount, 0) else 0 end) / m.member_months_any
    else null
  end as bh_paid_pmpm,

  case
    -- Paid amounts can be negative due to adjustments/reversals. Using a
    -- positive-only denominator makes this share interpretable in [0, 1].
    when sum(case when coalesce(c.paid_amount, 0) > 0 then coalesce(c.paid_amount, 0) else 0 end) > 0
      then
        sum(case when c.has_bh_dx and coalesce(c.paid_amount, 0) > 0 then coalesce(c.paid_amount, 0) else 0 end)
        / sum(case when coalesce(c.paid_amount, 0) > 0 then coalesce(c.paid_amount, 0) else 0 end)
    else null
  end as bh_paid_share_of_total

from members as m
left join claims as c
  on m.beneficiary_id = c.beneficiary_id
 and m.year = c.year
group by 1, 2, 3, 4, 5, 6
