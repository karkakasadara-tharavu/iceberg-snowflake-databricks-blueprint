# Architecture Decision Records (ADRs)

## ADR-001: Standardize Cross-Platform Gold Tables on Apache Iceberg
- **Status:** Accepted
- **Context:** Analytics workloads span Snowflake (enterprise SQL warehousing) and Databricks (Spark, Mosaic AI, AI/BI Genie). Proprietary storage formats force costly ETL duplication and vendor lock-in.
- **Decision:** Persist shared domain Gold tables in **Apache Iceberg** format on enterprise-owned cloud object storage (ADLS Gen2 / S3 / GCS).
- **Consequences:**
  - *Positive:* Zero-copy cross-engine reads, open specification, warehouse portability if platform strategy evolves.
  - *Trade-off:* Teams must enforce strict Iceberg table maintenance (compaction, snapshot expiration) and version compatibility across engines.

---

## ADR-002: Prefer Catalog Federation Over JDBC Database Federation
- **Status:** Accepted
- **Context:** Databricks can query Snowflake via traditional JDBC pushdown (Database Federation) or via Iceberg metadata federation (Catalog Federation using the Snowflake Horizon REST Iceberg Catalog API).
- **Decision:** Use **Catalog Federation** for all shared Apache Iceberg tables; reserve JDBC Database Federation strictly for legacy Snowflake-native (non-Iceberg) tables that cannot yet be converted.
- **Consequences:**
  - *Positive:* Databricks reads Parquet files directly from object storage—eliminating Snowflake warehouse compute spend during Databricks BI/Genie/ML reads and improving large-scan throughput.
  - *Trade-off:* Requires Unity Catalog External Locations and cloud storage credentials scoped to the Iceberg storage containers.

---

## ADR-003: Explicit Dual-Boundary Governance (Horizon + Unity Catalog)
- **Status:** Accepted
- **Context:** When Databricks reads Iceberg files directly from object storage via Catalog Federation, query execution bypasses Snowflake compute—meaning Snowflake-native Row Access Policies and Dynamic Data Masking are **not** evaluated during Databricks object-storage reads.
- **Decision:**
  1. Never expose raw PII columns in cross-engine federated schemas unless Unity Catalog **Row Filters** and **Column Masks** are deployed and verified via automated tests before granting `SELECT` to domain groups.
  2. Maintain a single source of truth for policy definitions (YAML/Terraform) that deploys synchronized masking/filtering rules to both **Snowflake Horizon** and **Databricks Unity Catalog**.
  3. Block direct end-user access to the underlying cloud storage container; all access must flow through vended credentials or Unity Catalog-governed External Locations.

---

## ADR-004: Single-Writer Ownership Per Table
- **Status:** Accepted
- **Context:** While Iceberg REST catalogs support multi-engine writes, concurrent uncoordinated writes and overlapping compaction jobs increase commit conflict rates and operational complexity.
- **Decision:** Every Iceberg table has **one designated Write Owner** (either Snowflake or Databricks) recorded in catalog metadata tags (`write_owner=snowflake` or `write_owner=databricks`). The secondary platform operates as a governed read consumer unless an explicit multi-writer ADR is approved for that domain.
