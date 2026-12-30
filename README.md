# Apache Iceberg Cross-Engine Blueprint: Snowflake & Databricks

A vendor-neutral reference architecture for sharing a **single Apache Iceberg storage layer** across **Snowflake** and **Databricks** without duplicating data, paying double compute on cross-engine reads, or losing governance control.

---

## Why This Architecture Exists

Most large enterprises run both **Snowflake** (enterprise data warehousing, SQL BI, Horizon governance) and **Databricks** (lakehouse engineering, Spark, Mosaic AI, AI/BI Genie). Historically, bridging them meant either:
1. **Copying data** via ETL pipelines (double storage cost, sync drift, stale copies), or
2. **JDBC Database Federation** (pushing queries from Databricks into Snowflake warehouses, billing both compute engines simultaneously).

**Apache Iceberg + Catalog Federation** removes both penalties. Data is written once in open Apache Iceberg Parquet files on cloud object storage (ADLS Gen2 / S3 / GCS), while metadata is exchanged over the **Iceberg REST Catalog API** so each engine reads directly from object storage using its own compute.

---

## Reference Architecture

```mermaid
flowchart TB
    subgraph Storage["Cloud Object Storage (ADLS Gen2 / S3 / GCS)"]
        ICE["Apache Iceberg Tables\n(Parquet Data Files + Metadata/Manifest JSON)"]
    end

    subgraph Snowflake["Snowflake Platform"]
        SF_WH["Snowflake Compute\n(Warehouses)"]
        SF_HOR["Snowflake Horizon Catalog\n(Native Masking, Row Access, Iceberg REST API)"]
        SF_CI["Catalog Integration\n(ICEBERG_REST / POLARIS)"]
    end

    subgraph Databricks["Databricks Lakehouse"]
        DB_COMP["Databricks Compute\n(Serverless SQL / DBR 16.4 LTS+)"]
        DB_UC["Unity Catalog\n(Foreign Catalog, RBAC/ABAC, Lineage, Audit)"]
        DB_AI["AI/BI Genie & Mosaic AI"]
    end

    SF_WH <-->|"Read / Write Iceberg"| ICE
    SF_WH --- SF_HOR
    SF_HOR <-->|"Iceberg REST Catalog Metadata"| DB_UC
    DB_UC -->|"Direct Object Storage Read\n(Zero Copy, Zero SF Compute)"| ICE
    DB_COMP --- DB_UC
    DB_AI --> DB_COMP
    SF_CI -.->|"Bidirectional Option:\nRead/Write UC-Managed Iceberg"| DB_UC
```

---

## Federation Patterns Compared

| Dimension | Database Federation (JDBC) | Catalog Federation (Iceberg REST) | Bidirectional Open Catalog (Polaris / UC REST) |
| :--- | :--- | :--- | :--- |
| **Data Duplication** | None | None | None |
| **Compute Billed on Cross-Read** | Both engines | Reading engine only | Reading engine only |
| **Underlying Table Format** | Proprietary or open | Apache Iceberg | Apache Iceberg |
| **Best Fit** | Legacy proprietary tables | Snowflake-owned Gold tables read by Databricks BI/AI | Multi-engine read/write across Spark, Snowflake, Trino, Flink |
| **Governance Split** | Source engine enforces policies | Horizon governs Snowflake; Unity Catalog governs Databricks foreign catalog | Catalog-level + engine-level policy synchronization |

---

## Repository Structure

```text
iceberg-snowflake-databricks-blueprint/
├── README.md
├── docs/
│   ├── architecture-decisions.md       # ADRs: format choice, federation mode, governance boundary
│   └── operational-checklist.md        # Compaction, snapshot expiry, OCSP/networking, cost guardrails
├── snowflake/
│   ├── 01_external_volume.sql          # External Volume setup for cloud object storage
│   ├── 02_catalog_integration_rest.sql # Catalog Integration templates (ICEBERG_REST / POLARIS / OBJECT_STORE)
│   └── 03_iceberg_tables.sql           # Managed & external Iceberg DDL + Horizon masking & row access
└── databricks/
    ├── 01_unity_catalog_federation.sql # External Location, Snowflake Connection & Foreign Catalog setup
    └── 02_governance_and_grants.sql    # Least-privilege RBAC, Row Filters, Column Masks, Audit queries
```

---

## Core Architectural Principles

1. **One Writer, Many Readers (Default):** Assign a single authoritative write engine per domain table (e.g., Snowflake owns Finance Gold Iceberg tables; Databricks reads them via Unity Catalog Foreign Catalog). Enable multi-engine writes only when catalog locking and maintenance ownership are explicitly defined.
2. **Governance Does Not Automatically Teleport:** Snowflake Horizon masking/row-access policies protect Snowflake queries; **Unity Catalog policies must be explicitly mirrored** on the Foreign Catalog side when Databricks reads Parquet directly from object storage.
3. **Explicit Table Maintenance Ownership:** Exactly one engine must own Iceberg snapshot expiration (`expire_snapshots`), orphan file cleanup, and compaction—never run competing maintenance jobs from both platforms on the same table.
4. **Engine Portability by Design:** Storing Gold analytical assets in open Apache Iceberg ensures that if an enterprise shifts warehouse or BI engines in the future, storage and downstream contracts remain intact.

---

## Official References

- **Databricks — Catalog Federation & Foreign Catalogs:** [docs.databricks.com/en/query-federation/index.html](https://docs.databricks.com/en/query-federation/index.html)
- **Databricks — Snowflake Catalog Federation (Horizon REST):** [docs.databricks.com/en/query-federation/snowflake.html](https://docs.databricks.com/en/query-federation/snowflake.html)
- **Databricks — Unity Catalog Governance & Foreign Tables:** [docs.databricks.com/en/data-governance/unity-catalog/index.html](https://docs.databricks.com/en/data-governance/unity-catalog/index.html)
- **Snowflake — Apache Iceberg Tables Overview:** [docs.snowflake.com/en/user-guide/tables-iceberg](https://docs.snowflake.com/en/user-guide/tables-iceberg)
- **Snowflake — `CREATE CATALOG INTEGRATION` (Iceberg REST / Polaris):** [docs.snowflake.com/en/sql-reference/sql/create-catalog-integration](https://docs.snowflake.com/en/sql-reference/sql/create-catalog-integration)
- **Snowflake — `CREATE ICEBERG TABLE`:** [docs.snowflake.com/en/sql-reference/sql/create-iceberg-table](https://docs.snowflake.com/en/sql-reference/sql/create-iceberg-table)
- **Apache Iceberg Specification (REST Catalog API):** [iceberg.apache.org/spec/](https://iceberg.apache.org/spec/)
