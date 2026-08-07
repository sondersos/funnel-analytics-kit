# ADR 0001: Use DuckDB as the local analytics warehouse

- **Status:** Accepted
- **Date:** 2026-08-06

## Context

The repository must be useful from a fresh clone without Docker, a cloud account, or long-lived credentials. Its dataset is small, analytical, and rebuilt from deterministic source files. The project also needs a credible warehouse boundary so ingestion, dbt models, tests, and the BI layer do not collapse into one script.

## Decision

Use a file-backed DuckDB database at `data/warehouse/funnel.duckdb` for local and CI builds. Python loads typed raw tables, dbt-duckdb builds staging and marts, and Evidence reads the completed file during source extraction.

The database file is generated and ignored. The checked-in synthetic CSVs and code remain the reproducible source of truth.

## Alternatives considered

### Postgres or Supabase

Rejected for this public demonstration because either Docker or a managed account adds setup, networking, lifecycle, and credential work without improving analysis at this volume. Postgres remains a sensible production target when concurrent writers, service access, or operational workloads justify it.

### Snowflake or BigQuery

Rejected because account setup, billing, IAM, and network access would make a five-minute local review impossible. A cloud warehouse would demonstrate infrastructure consumption more than it would improve this model.

### CSV-only SQL

Rejected because a durable warehouse layer is valuable for typed ingestion, schema separation, dbt state, and BI extraction. Querying source CSVs directly would blur ingestion and transformation responsibilities.

## Consequences

### Positive

- Zero-service local setup.
- One portable database file.
- Fast analytical SQL and strong dbt support.
- The same warehouse can be consumed by tests, dbt docs, and Evidence.
- Builds are deterministic and inexpensive in CI.

### Negative

- DuckDB is not a multi-user operational database.
- File-format compatibility can matter across DuckDB versions.
- Date, interval, and percentile syntax may need changes on another engine.
- The generated database must not be committed.

## Portability note

The dbt model contracts are intended to survive an adapter change, but swapping to Postgres, Snowflake, or BigQuery is not literally one line. It requires a new adapter/profile, syntax validation, source-connection changes, and a full test run. Portable model structure—not migration without verification—is the design goal.
