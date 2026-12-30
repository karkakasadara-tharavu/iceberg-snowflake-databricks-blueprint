-- ============================================================================
-- 02_catalog_integration_rest.sql
-- Purpose: Configure Snowflake Catalog Integrations for external Iceberg
--          REST catalogs (Databricks Unity Catalog REST / Apache Polaris).
-- Reference: https://docs.snowflake.com/en/sql-reference/sql/create-catalog-integration
-- ============================================================================

USE ROLE ACCOUNTADMIN;

-- ----------------------------------------------------------------------------
-- Pattern A: Iceberg REST Catalog Integration (e.g., Databricks UC Iceberg REST)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE CATALOG INTEGRATION cat_int_uc_iceberg_rest
  CATALOG_SOURCE = ICEBERG_REST
  TABLE_FORMAT = ICEBERG
  CATALOG_NAMESPACE = 'gold_retail'
  REST_CONFIG = (
    CATALOG_URI = 'https://<databricks-workspace-host>/api/2.1/unity-catalog/iceberg-rest'
    CATALOG_NAME = 'enterprise_prod'
    ACCESS_DELEGATION_MODE = VENDED_CREDENTIALS
  )
  REST_AUTHENTICATION = (
    TYPE = OAUTH
    OAUTH_TOKEN_URI = 'https://<databricks-workspace-host>/oidc/v1/token'
    OAUTH_CLIENT_ID = '<service_principal_client_id>'
    OAUTH_CLIENT_SECRET = '<stored_via_secret_manager>'
    OAUTH_ALLOWED_SCOPES = ('all-apis')
  )
  ENABLED = TRUE;

-- ----------------------------------------------------------------------------
-- Pattern B: Apache Polaris / Snowflake Open Catalog Integration
-- ----------------------------------------------------------------------------
CREATE OR REPLACE CATALOG INTEGRATION cat_int_polaris_open
  CATALOG_SOURCE = POLARIS
  TABLE_FORMAT = ICEBERG
  CATALOG_NAMESPACE = 'gold_retail'
  REST_CONFIG = (
    CATALOG_URI = 'https://<polaris-account>.snowflakecomputing.com/polaris/api/catalog'
    CATALOG_NAME = 'enterprise_open_catalog'
  )
  REST_AUTHENTICATION = (
    TYPE = OAUTH
    OAUTH_CLIENT_ID = '<polaris_client_id>'
    OAUTH_CLIENT_SECRET = '<stored_via_secret_manager>'
    OAUTH_ALLOWED_SCOPES = ('PRINCIPAL_ROLE:DATA_PLATFORM_READER')
  )
  ENABLED = TRUE;

-- Grant usage to platform engineering role
GRANT USAGE ON INTEGRATION cat_int_uc_iceberg_rest TO ROLE ROLE_DATA_PLATFORM_ENG;
GRANT USAGE ON INTEGRATION cat_int_polaris_open    TO ROLE ROLE_DATA_PLATFORM_ENG;
