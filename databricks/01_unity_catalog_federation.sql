-- ============================================================================
-- 01_unity_catalog_federation.sql
-- Purpose: Configure Databricks Unity Catalog Foreign Catalog to read
--          Snowflake-managed Apache Iceberg tables directly from object
--          storage via Snowflake Horizon REST Catalog Federation.
-- Reference: https://docs.databricks.com/en/query-federation/snowflake.html
-- ============================================================================

-- Prerequisite: Storage Credential created via Terraform / Account Admin
-- pointing to an Azure Managed Identity (Access Connector) or AWS IAM Role
-- with read-only access to the Iceberg storage container.

-- 1. Register scoped External Location for the shared Iceberg prefix
CREATE EXTERNAL LOCATION IF NOT EXISTS ext_loc_enterprise_iceberg
  URL 'abfss://iceberg-gold@<storage_account>.dfs.core.windows.net/commercial/'
  WITH (STORAGE CREDENTIAL `sc_enterprise_iceberg_ro`)
  COMMENT 'Read-only access to Snowflake-managed Iceberg Gold commercial tables.';

-- 2. Create Unity Catalog Connection to Snowflake (Service Account / OAuth)
CREATE CONNECTION IF NOT EXISTS conn_snowflake_horizon_prod
  TYPE snowflake
  OPTIONS (
    host '<snowflake_account>.snowflakecomputing.com',
    port '443',
    user secret('kv-platform-prod', 'sf-federation-user'),
    password secret('kv-platform-prod', 'sf-federation-secret'),
    sfWarehouse 'WH_METADATA_XS'
  );

-- 3. Create Foreign Catalog backed by Snowflake Horizon Iceberg Catalog Federation
--    Databricks fetches Iceberg metadata via Horizon REST and reads Parquet
--    directly from ADLS Gen2 using Databricks Serverless SQL / DBR compute.
CREATE FOREIGN CATALOG IF NOT EXISTS sf_gold_commercial
  USING CONNECTION conn_snowflake_horizon_prod
  OPTIONS (
    database 'ENTERPRISE_GOLD',
    authorized_paths 'abfss://iceberg-gold@<storage_account>.dfs.core.windows.net/commercial/'
  )
  COMMENT 'Federated Iceberg catalog from Snowflake Horizon. Zero data copy.';

-- 4. Verify zero-copy read access
SELECT
  fiscal_quarter,
  region_code,
  SUM(net_revenue_usd) AS total_revenue
FROM sf_gold_commercial.commercial.fct_order_revenue
WHERE order_status = 'COMPLETED'
GROUP BY ALL;
