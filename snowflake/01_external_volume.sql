-- ============================================================================
-- 01_external_volume.sql
-- Purpose: Configure a Snowflake External Volume pointing to cloud object
--          storage dedicated to shared Apache Iceberg tables.
-- Reference: https://docs.snowflake.com/en/sql-reference/sql/create-external-volume
-- ============================================================================

USE ROLE ACCOUNTADMIN;

-- Example: Azure Data Lake Storage Gen2 (ADLS Gen2)
CREATE OR REPLACE EXTERNAL VOLUME ext_vol_enterprise_iceberg
  STORAGE_LOCATIONS = (
    (
      NAME = 'iceberg-gold-eastus2'
      STORAGE_PROVIDER = 'AZURE'
      STORAGE_BASE_URL = 'azure://<storage_account>.blob.core.windows.net/iceberg-gold/'
      AZURE_TENANT_ID = '<azure_tenant_id>'
    )
  )
  ALLOW_WRITES = TRUE;

-- Inspect consent URL and multi-tenant app name to grant Storage Blob Data Contributor
DESC EXTERNAL VOLUME ext_vol_enterprise_iceberg;

-- Verify connectivity before creating tables
SELECT SYSTEM$VERIFY_EXTERNAL_VOLUME('ext_vol_enterprise_iceberg');

-- Grant least-privilege usage to platform engineering role
GRANT USAGE ON EXTERNAL VOLUME ext_vol_enterprise_iceberg TO ROLE ROLE_DATA_PLATFORM_ENG;
