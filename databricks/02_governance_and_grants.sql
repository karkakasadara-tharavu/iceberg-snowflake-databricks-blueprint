-- ============================================================================
-- 02_governance_and_grants.sql
-- Purpose: Enforce Unity Catalog governance on federated Iceberg tables
--          before exposing them to domain teams or AI/BI Genie spaces.
-- Reference: https://docs.databricks.com/en/data-governance/unity-catalog/row-and-column-filters.html
-- ============================================================================

-- 1. Create a curated, governed Gold View in a Unity Catalog domain catalog
--    Why: Never point AI/BI Genie or BI tools directly at raw foreign tables
--    when PII masking, semantic naming, or row-level security is required.
CREATE SCHEMA IF NOT EXISTS analytics_prod.commercial_curated;

CREATE OR REPLACE FUNCTION analytics_prod.commercial_curated.mask_email(val STRING)
RETURNS STRING
RETURN CASE
  WHEN is_account_group_member('grp_pii_authorized') THEN val
  ELSE concat('***@', split(val, '@')[1])
END;

CREATE OR REPLACE VIEW analytics_prod.commercial_curated.vw_order_revenue
COMMENT 'Curated commercial revenue view over Snowflake Iceberg (zero-copy). Safe for BI and Genie.'
AS
SELECT
  order_id,
  order_date,
  fiscal_quarter,
  region_code,
  customer_segment,
  analytics_prod.commercial_curated.mask_email(customer_email) AS customer_email,
  net_revenue_usd,
  gross_margin_usd,
  order_status
FROM sf_gold_commercial.commercial.fct_order_revenue
WHERE
  -- Region-scoped row-level security aligned with Entra ID / Okta groups
  is_account_group_member('grp_global_finance')
  OR (region_code = 'NA'   AND is_account_group_member('grp_region_na'))
  OR (region_code = 'EMEA' AND is_account_group_member('grp_region_emea'))
  OR (region_code = 'APAC' AND is_account_group_member('grp_region_apac'));

-- 2. Grant least-privilege access strictly to the curated view
GRANT USE CATALOG ON CATALOG analytics_prod TO `grp_commercial_analysts`;
GRANT USE SCHEMA  ON SCHEMA  analytics_prod.commercial_curated TO `grp_commercial_analysts`;
GRANT SELECT      ON VIEW    analytics_prod.commercial_curated.vw_order_revenue TO `grp_commercial_analysts`;

-- 3. Audit federated access via Unity Catalog System Tables
SELECT
  event_time,
  user_identity.email AS actor,
  action_name,
  request_params.full_name_arg AS target_object
FROM system.access.audit
WHERE action_name IN ('getTable', 'commandSubmit')
  AND request_params.full_name_arg LIKE 'sf_gold_commercial.%'
  AND event_date >= current_date() - INTERVAL 7 DAYS
ORDER BY event_time DESC
LIMIT 100;
