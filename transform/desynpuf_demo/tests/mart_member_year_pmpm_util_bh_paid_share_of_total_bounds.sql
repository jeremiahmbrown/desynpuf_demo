-- Fails if `bh_paid_share_of_total` is outside [0, 1] when present.
--
-- dbt "data tests" (singular tests) work by returning the rows that violate the
-- expectation. If this query returns any rows, the test fails.

select
  beneficiary_id,
  year,
  beneficiary_year_id,
  bh_paid_share_of_total
from {{ ref('mart_member_year_pmpm_util') }}
where bh_paid_share_of_total is not null
  and (
    bh_paid_share_of_total < -1e-12
    or bh_paid_share_of_total > 1 + 1e-12
  )
