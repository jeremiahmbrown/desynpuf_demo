{# macros/icd9.sql #}
{# Purpose: helper macros for ICD-9 code parsing + BH classification. #}

{% macro icd9_prefix3(dx_code_expr) -%}
-- Returns the 3-digit numeric ICD-9 prefix as an INTEGER, or NULL if not present.
--
-- Examples:
--   '2963'   -> 296
--   '25012'  -> 250
--   'V5869'  -> NULL
--   ''/NULL  -> NULL
--
-- R analogy: stringr::str_extract(x, '^[0-9]{3}') |> as.integer()
try_cast(
    regexp_extract(
    trim(coalesce({{ dx_code_expr }}, '')),
    '^([0-9]{3})',
    1
    ) as integer
)
{%- endmacro %}

{% macro is_bh_icd9(dx_code_expr) -%}
-- Behavioral health (BH) definition for this demo:
-- ICD-9 Mental Disorders chapter = 290–319 (based on 3-digit prefix).
--
-- Returns TRUE/FALSE (never NULL).
case
    when {{ icd9_prefix3(dx_code_expr) }} between 290 and 319 then true
    else false
end
{%- endmacro %}
