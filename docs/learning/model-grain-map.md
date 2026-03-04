# Model grain map (desynpuf_demo)

The best way to prevent bugs is to keep a stable mental model of **grain**.

## Quick reference

| Model | Layer | Grain (what 1 row is) | Primary key (conceptual) |
|---|---|---|---|
| `raw.beneficiary_summary_20xx` | raw | beneficiary-year | (DESYNPUF_ID, year) |
| `stg_beneficiary_summary` | stg | beneficiary-year | beneficiary_year_id |
| `stg_outpatient_lines` | stg | raw outpatient record (line-ish) | (beneficiary_id, claim_id, …) |
| `int_outpatient_claims` | int | claim-level outpatient | (beneficiary_id, claim_id, claim_type) |
| `stg_inpatient_segments` | stg | raw inpatient segment | (beneficiary_id, claim_id, segment) |
| `int_inpatient_claims` | int | claim-level inpatient | (beneficiary_id, claim_id, claim_type) |
| `stg_carrier_claims` | stg | claim-level carrier | (beneficiary_id, claim_id, claim_type) |
| `int_claims_unified` | int | claim-level unioned fact feed | (beneficiary_id, claim_id, claim_type) |
| `mart_member_year_pmpm_util` | mart | beneficiary-year | beneficiary_year_id |

## How to validate grain with SQL

General pattern:

```sql
select
  count(*) as rows,
  count(distinct <key>) as distinct_key
from <relation>;
```

If `rows != distinct_key`, either:
- your key isn’t actually the key, or
- the model grain is not what you think it is.

