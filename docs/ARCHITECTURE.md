# Architecture

## Context

`funnel-analytics-kit` is a local-first analytics pipeline and static data product. It unifies synthetic activity from content, direct outreach, services marketplaces, calls, and signed revenue without requiring Docker, a cloud warehouse, or a runtime database connection from the browser.

The architecture separates data ownership from presentation ownership:

- Python owns deterministic generation and typed ingestion.
- dbt owns normalized models, business logic, tests, docs, and lineage.
- Evidence owns read-only extraction, page queries, and visual presentation.

## Data flow

```mermaid
flowchart LR
    subgraph Sources["Synthetic source layer"]
        A1["content_performance.csv"]
        A2["outreach_activity.csv"]
        A3["marketplace_proposals.csv"]
        A4["calls.csv"]
        A5["revenue.csv"]
    end

    subgraph Warehouse["DuckDB warehouse"]
        B["raw.* typed tables"]
        C["stg_* source-shaped cleanup"]
        D["int_funnel_events unified event log"]
        E1["dim_channel"]
        E2["dim_date"]
        E3["fct_funnel_events"]
        E4["fct_funnel_daily"]
        E5["fct_channel_conversion"]
        E6["mart_weekly_leading_lagging"]
        E7["mart_cohort_conversion"]
    end

    subgraph Presentation["Static Evidence data product"]
        F["Source extraction to Parquet"]
        G1["Overview"]
        G2["Channels"]
        G3["Funnel"]
        G4["Cohorts"]
        G5["Data quality"]
        H["GitHub Pages artifact"]
    end

    A1 & A2 & A3 & A4 & A5 --> B
    B --> C --> D
    D --> E1 & E2 & E3 & E4 & E5 & E6 & E7
    E1 & E2 & E3 & E4 & E5 & E6 & E7 --> F
    F --> G1 & G2 & G3 & G4 & G5
    G1 & G2 & G3 & G4 & G5 --> H
```

## Layer responsibilities

### Synthetic generation

`generator/generate_synthetic_data.py` uses a fixed seed and the documented assumptions in `generator/calibration.yml`. It produces source-shaped CSVs, not pre-modeled dashboard tables. That preserves the ingestion and transformation problems the repository exists to demonstrate.

### Ingestion

`ingestion/load_raw.py` validates each CSV header against `ingestion/sources.yml`, casts fields to declared types, and loads tables in a single DuckDB transaction under the `raw` schema.

The generated warehouse file is local build output at `data/warehouse/funnel.duckdb`. It is not a publication artifact.

### dbt transformation

The dbt project follows three layers:

1. **Staging** cleans one raw source at a time and preserves source lineage.
2. **Intermediate** emits the unified contact-stage event log and reconciles lane-specific stages.
3. **Marts** expose stable dimensions, facts, and governed metrics to downstream consumers.

Business definitions must stop at this boundary. If a chart needs a new governed metric, the metric is added and tested in dbt before the dashboard consumes it.

### Evidence presentation

`dashboard/sources/funnel/connection.yaml` opens the built DuckDB warehouse read-only. Each source SQL file is intentionally thin—`select * from <dbt_model>`—so Evidence does not create a second transformation layer.

`npm run sources:strict` materializes those exports for Evidence. Page-level SQL may filter, group, rank, and format the exported fields, but the metric meanings come from [`METRICS.md`](METRICS.md) and the owning dbt models.

`npm run build:strict` creates a static site beneath `dashboard/build/funnel-analytics-kit`, matching the `/funnel-analytics-kit` GitHub Pages base path.

## Unified event model

The intermediate event contract has this grain:

> One row per synthetic contact per funnel stage reached.

Required columns:

| Column | Meaning |
|---|---|
| `event_id` | Deterministic unique identifier for the contact-stage event |
| `contact_hash` | Synthetic pseudonymous contact key |
| `channel` | Acquisition source, such as `organic_content` |
| `lane` | `content_dm` or `marketplace` |
| `stage` | Human-readable lane-specific stage |
| `stage_order` | Monotonic ordering within a lane |
| `event_ts` | Timestamp when the contact reached the stage |
| `source_detail` | Non-identifying source context |
| `terminal_state` | Shared `won`, `lost`, or `open` outcome |

The same contact-stage pair must not appear twice. A later-stage event must not precede an earlier-stage event for the same contact and lane.

## Two-lane taxonomy

### Content and direct-message lane

1. Impression
2. Profile View
3. Engagement
4. Conversation Started
5. Qualified Lead
6. Call Booked
7. Call Held
8. Proposal Sent
9. Client Signed

### Marketplace lane

1. Proposal Sent
2. Reply
3. Interview
4. Hired

The lanes are not joined by stage number. Stage 1 in one lane does not claim semantic equivalence with stage 1 in the other. Instead:

- stage conversion is evaluated inside a lane;
- channel comparisons use shared outcome and cost measures;
- `Client Signed` and `Hired` both resolve to `won`;
- explicit closed-without-win outcomes resolve to `lost`;
- unresolved opportunities remain `open`.

This keeps operational nuance while enabling cross-channel reporting.

## Mart grains

| Model | Grain | Primary use |
|---|---|---|
| `dim_channel` | One row per channel | Channel labels, lane, descriptions |
| `dim_date` | One row per calendar date | ISO week and date attributes |
| `fct_funnel_events` | One contact-stage event | Traceability and quality checks |
| `fct_funnel_daily` | Date × channel × lane × stage | Funnel volumes and trends |
| `fct_channel_conversion` | ISO week × channel × transition | Conversion, time-in-stage, bottlenecks |
| `mart_weekly_leading_lagging` | ISO week × channel | Weekly signals, outcomes, hours, CAC proxy |
| `mart_cohort_conversion` | Cohort week × channel × target stage × week offset | Maturity-aware cumulative conversion |

Exact columns required by the dashboard are listed in [`METRICS.md`](METRICS.md).

## Build and deployment sequence

```mermaid
sequenceDiagram
    participant Runner as Local runner or CI
    participant Python as Generator and ingestion
    participant dbt as dbt-duckdb
    participant Evidence as Evidence build
    participant Pages as GitHub Pages

    Runner->>Python: Generate deterministic CSVs
    Python->>Python: Validate contracts and load DuckDB
    Runner->>dbt: Build models and run tests
    dbt-->>Runner: Tested marts and documentation artifacts
    Runner->>Evidence: npm run sources:strict
    Evidence->>dbt: Read marts from funnel.duckdb
    Runner->>Evidence: npm run build:strict
    Evidence-->>Runner: Static site artifact
    Runner->>Pages: Upload and deploy artifact
```

The browser never queries DuckDB. Source extraction and page rendering happen during the build, which removes runtime credentials and cold-start behavior.

## Portability

DuckDB is the default adapter because it minimizes setup. The dbt project should use portable SQL where practical, but “warehouse-agnostic” is not “zero-effort migration.” Moving to Postgres, Snowflake, or BigQuery requires:

- a different dbt adapter and profile;
- validation of date, percentile, and interval syntax;
- replacement of the Evidence DuckDB connection;
- a clean test run on the target engine.

The model contracts and metric definitions are intended to remain stable across that migration.

## Failure boundaries

| Failure | Expected behavior |
|---|---|
| Source header changes | Ingestion stops before replacing raw tables |
| Invalid stage or orphaned channel | dbt relationship/accepted-value tests fail |
| Impossible conversion rate | dbt invariant test fails |
| Mart column removed | `npm run sources` or `npm run build` fails |
| Empty chart input | Strict Evidence build reports the empty dataset |
| Missing warehouse | Evidence source extraction fails clearly |
| Deployment unavailable | Local static build remains usable; README stays marked pending |

## Security and privacy boundary

- The public inputs are generated, not anonymized exports.
- No credentials are needed for local execution.
- The generated DuckDB warehouse is ignored.
- Evidence consumes the warehouse at build time only.
- No client names, contact details, domains, or source-company numbers belong in code, fixtures, docs, screenshots, or git history.

See [`DATA_PRIVACY.md`](DATA_PRIVACY.md) for the publication policy.
