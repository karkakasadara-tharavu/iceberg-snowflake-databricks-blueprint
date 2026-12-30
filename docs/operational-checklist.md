# Operational Checklist: Snowflake & Databricks Iceberg Federation

Use this checklist before promoting a federated Iceberg domain to production.

## 1. Storage & Networking
- [ ] Cloud storage container (ADLS Gen2 / S3 / GCS) is dedicated to shared Iceberg tables with **no direct end-user IAM permissions**.
- [ ] Databricks compute clusters/SQL Warehouses have verified outbound access to both Snowflake's Horizon REST endpoint and the Iceberg cloud storage container.
- [ ] In restricted-egress / Private Link environments, OCSP / certificate revocation behavior and private DNS resolution are tested end-to-end.
- [ ] Cross-region egress is zero: Snowflake account, Databricks workspace, and object storage live in the **same cloud region**.

## 2. Governance & Security
- [ ] Unity Catalog External Location is scoped to the **exact prefix** of the shared Iceberg database/schema (never the entire storage account root).
- [ ] Service Principal / OAuth credentials are stored in Key Vault / Secrets Manager—zero static PATs or user passwords.
- [ ] PII / Restricted columns are tagged consistently in both Snowflake Horizon and Databricks Unity Catalog.
- [ ] Row Filters and Column Masks are verified on the Databricks Foreign Catalog side before granting `SELECT` to AI/BI Genie or domain groups.
- [ ] Audit log monitoring is active on both Snowflake `ACCESS_HISTORY` and Databricks `system.access.audit`.

## 3. Iceberg Table Maintenance & Performance
- [ ] Exactly **one** platform is assigned table maintenance ownership (compaction, manifest rewrite, `expire_snapshots`, orphan file cleanup).
- [ ] Snapshot retention window (e.g., 7–14 days) is aligned with downstream incremental consumers and time-travel SLAs.
- [ ] Small-file thresholds are monitored (target Parquet file size: 128 MB – 512 MB for analytical Gold tables).
- [ ] Partitioning and clustering/sort order align with the dominant filter predicates of both BI and Genie queries.

## 4. Schema Evolution & Contract Safety
- [ ] Breaking column renames or type narrowing are blocked in CI unless downstream Databricks views and Genie spaces are updated in the same release train.
- [ ] Automated smoke test verifies row counts and schema parity between Snowflake and Databricks after every schema migration.
