-- ============================================================================
-- 03_iceberg_tables.sql
-- Purpose: Create Snowflake-managed Apache Iceberg tables (readable by
--          Databricks via Horizon Catalog Federation) + Horizon Governance.
-- Reference: https://docs.snowflake.com/en/sql-reference/sql/create-iceberg-table
-- ============================================================================

USE ROLE ROLE_DATA_PLATFORM_ENG;
USE DATABASE ENTERPRISE_GOLD;
USE SCHEMA COMMERCIAL;

-- ----------------------------------------------------------------------------
-- 1. Snowflake-Managed Iceberg Table (Single Write Owner: Snowflake)
--    Exposed to Databricks via Snowflake Horizon REST Iceberg Catalog API.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE ICEBERG TABLE fct_order_revenue (
    order_id          STRING,
    order_date        DATE,
    fiscal_quarter    STRING,
    region_code       STRING,
    customer_segment  STRING,
    customer_email    STRING,
    net_revenue_usd   DECIMAL(18, 2),
    gross_margin_usd  DECIMAL(18, 2),
    order_status      STRING,
    updated_at_utc    TIMESTAMP_NTZ
)
  CATALOG = 'SNOWFLAKE'
  EXTERNAL_VOLUME = 'ext_vol_enterprise_iceberg'
  BASE_LOCATION = 'commercial/fct_order_revenue/'
  COMMENT = 'Gold revenue fact table stored in open Apache Iceberg. Write owner: Snowflake.';

-- ----------------------------------------------------------------------------
-- 2. External-Catalog Iceberg Table (Bidirectional / External Writer Pattern)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE ICEBERG TABLE dim_product_catalog
  CATALOG = 'cat_int_uc_iceberg_rest'
  CATALOG_NAMESPACE = 'gold_retail'
  CATALOG_TABLE_NAME = 'dim_product_catalog'
  EXTERNAL_VOLUME = 'ext_vol_enterprise_iceberg';

-- ----------------------------------------------------------------------------
-- 3. Snowflake Horizon Governance (Masking Policy on PII Column)
--    NOTE: Must be mirrored on Databricks Unity Catalog for federated reads.
-- ----------------------------------------------------------------------------
CREATE OR REPLACE MASKING POLICY mask_customer_email AS (val STRING)
RETURNS STRING ->
  CASE
    WHEN CURRENT_ROLE() IN ('ROLE_PII_AUTHORIZED', 'ROLE_DATA_STEWARD') THEN val
    ELSE CONCAT('***@', SPLIT_PART(val, '@', 2))
  END;

ALTER ICEBERG TABLE fct_order_revenue
  MODIFY COLUMN customer_email
  SET MASKING POLICY mask_customer_email;
