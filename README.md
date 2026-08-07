# funnel-analytics-kit

[![License](https://img.shields.io/badge/license-MIT-0f766e)](LICENSE)
[![Python](https://img.shields.io/badge/python-3.12-2563eb)](https://www.python.org/)
[![dbt](https://img.shields.io/badge/dbt-core-FF694B)](https://www.getdbt.com/)
[![DuckDB](https://img.shields.io/badge/DuckDB-local-FFF000)](https://duckdb.org/)
[![Evidence](https://img.shields.io/badge/Evidence.dev-BI_as_code-0f766e)](https://evidence.dev/)
[![CI](https://github.com/sondersos/funnel-analytics-kit/actions/workflows/ci.yml/badge.svg)](https://github.com/sondersos/funnel-analytics-kit/actions/workflows/ci.yml)
[![Deploy](https://github.com/sondersos/funnel-analytics-kit/actions/workflows/deploy.yml/badge.svg)](https://github.com/sondersos/funnel-analytics-kit/actions/workflows/deploy.yml)

An open-source, code-first funnel analytics layer for solo and small B2B service businesses. It turns scattered content, direct-message, marketplace, call, and revenue activity into one tested funnel model with SQL-defined metrics and a static BI dashboard.

> **Live dashboard:** [https://sondersos.github.io/funnel-analytics-kit/](https://sondersos.github.io/funnel-analytics-kit/)

GitHub Actions rebuilds the synthetic warehouse, runs the governed tests, and deploys the Evidence static site after a successful `main` CI run. The screenshots below were captured from the same synthetic build path.

---

## The problem in one sentence

Each outbound channel reports a different vanity metric, so small service businesses cannot answer “where is the leak, which channel converts, and is early activity turning into revenue?” from one consistent model.

## What this is—and is not

| This is | This is not |
|---|---|
| A reproducible analytics-engineering project | A SaaS product or hosted data service |
| A two-lane funnel model with shared outcomes | A claim that every channel has identical stages |
| SQL-defined, tested metric contracts | Dashboard-only calculations with hidden business logic |
| Synthetic-but-realistic demonstration data | Real client, company, contact, or operating data |
| A local-first stack that can publish a static site | A cloud account, Docker, or paid warehouse requirement |

## Quick start

From a fresh clone:

```bash
git clone https://github.com/sondersos/funnel-analytics-kit.git
cd funnel-analytics-kit
make demo
```

`make demo` creates a local Python environment, regenerates deterministic synthetic sources, loads DuckDB, builds and tests dbt models, generates dbt docs, installs the dashboard dependencies, and builds the Evidence site.

**Requirements:** Python 3.9+, Node.js 20.19.5, npm 10+, Git, and Make. CI runs on Python 3.12. No Docker, cloud credentials, or private data are required.

For a dashboard-only development loop after `make build`:

```bash
cd dashboard
npm install
npm run sources
npm run dev
```

Evidence serves the app beneath `/funnel-analytics-kit`. Use `npm run build` for the GitHub Pages-ready static output.

### Dependency security boundary

The pinned Evidence 40.1.8 packages are the latest releases available at build time, but their locked transitive tree currently reports known npm advisories. This repository uses Evidence only as a local build tool and publishes static output; do not expose `npm run dev` or `npm run preview` to an untrusted network. Re-run `npm audit --omit=dev` and upgrade the Evidence packages as upstream fixes become available.

## What this demonstrates

| Capability | Where to look |
|---|---|
| Deterministic, calibrated synthetic data | `generator/` |
| Contract-checked CSV ingestion into DuckDB | `ingestion/` |
| Staging → intermediate → marts modeling | `transform/models/` |
| Two asymmetric funnels unified by outcome | `transform/models/intermediate/int_funnel_events.sql` |
| Metric definitions with exact SQL ownership | [`docs/METRICS.md`](docs/METRICS.md) |
| BI-as-code with five Evidence pages | `dashboard/pages/` |
| Build-time extraction from local dbt marts | `dashboard/sources/funnel/` |
| Data contracts and model invariants | `transform/tests/` and model schema tests |
| Architecture decisions with alternatives | [`docs/adr/`](docs/adr/) |
| Synthetic-data publication boundary | [`docs/DATA_PRIVACY.md`](docs/DATA_PRIVACY.md) |

## Architecture

```mermaid
flowchart LR
    A["Synthetic source CSVs"] --> B["Python ingestion"]
    B --> C["DuckDB raw schema"]
    C --> D["dbt staging models"]
    D --> E["Unified funnel events"]
    E --> F["Dimensions, facts, and metric marts"]
    F --> G["Evidence source extraction"]
    G --> H["Five-page static dashboard"]
    H --> I["GitHub Pages target"]
```

The core modeling choice is intentional asymmetry:

- **Content / DM:** Impression → Profile View → Engagement → Conversation Started → Qualified Lead → Call Booked → Call Held → Proposal Sent → Client Signed
- **Marketplace:** Proposal Sent → Reply → Interview → Hired

The stages stay lane-specific. Cross-channel reporting uses a shared `won` / `lost` / `open` outcome and common measures such as operator hours, signed clients, and signed revenue.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for grain, boundaries, and deployment details.

## Metric layer

Six governed metrics power the dashboard:

1. Stage conversion rate by channel and ISO week
2. Median time in stage
3. Trailing four-week funnel bottleneck
4. Hours-per-signed-client CAC proxy
5. Weekly leading indicators beside signed revenue
6. Weekly cohort conversion curves

Definitions, denominator rules, null behavior, required mart columns, and dashboard consumers are specified in [`docs/METRICS.md`](docs/METRICS.md). Metric logic belongs in dbt; Evidence reads the exported marts and handles presentation only.

## Dashboard

| Page | Decision it supports |
|---|---|
| Overview | Are leading signals becoming outcomes, and what is the current constraint? |
| Channel performance | Which channel produces outcomes with the best use of operator time? |
| Funnel | Where does each lane lose momentum? |
| Cohorts | Are newer weekly entrant groups maturing better or worse? |
| Data quality | Are the exported marts complete, bounded, linked, and fresh enough to trust? |

![Funnel command center rendered from synthetic data](docs/assets/dashboard-overview.jpg)

Every image was captured from a real Evidence build against the generated DuckDB warehouse. Additional rendered pages: [channel performance](docs/assets/dashboard-channels.jpg), [funnel](docs/assets/dashboard-funnel.jpg), [cohorts](docs/assets/dashboard-cohorts.jpg), and [data quality](docs/assets/dashboard-data-quality.jpg).

## Stack

| Layer | Technology | Why it is here |
|---|---|---|
| Generation | Python | Seeded, readable synthetic-data creation |
| Ingestion | Python + DuckDB | Typed local loading with no service account |
| Warehouse | DuckDB | One portable file and zero infrastructure |
| Transformation | dbt-core + dbt-duckdb | Model layering, tests, docs, and lineage |
| BI | Evidence.dev | SQL + Markdown to a static, reviewable data product |
| Delivery | GitHub Actions + GitHub Pages | Rebuild and publish from source |

## Make targets

```bash
make seed       # regenerate deterministic synthetic CSVs
make ingest     # load raw sources into DuckDB
make build      # ingest and run the complete dbt build
make test       # dbt build + pytest + explicit dbt test pass
make docs       # generate dbt documentation artifacts
make dashboard  # install and build the Evidence project
make demo       # run the complete local pipeline and dashboard build
```

## Repository layout

```text
funnel-analytics-kit/
├── generator/                 # deterministic synthetic source creation
├── ingestion/                 # source contracts and DuckDB raw loading
├── transform/                 # dbt staging, intermediate, marts, tests, docs
├── dashboard/
│   ├── pages/                 # overview, channels, funnel, cohorts, quality
│   ├── sources/funnel/        # DuckDB connector and mart exports
│   ├── evidence.config.yaml   # theme and GitHub Pages base path
│   └── package.json           # pinned Evidence runtime
├── data/raw/                  # checked-in synthetic CSVs
├── data/warehouse/            # generated local DuckDB file; not published
├── docs/
│   ├── adr/                   # architecture decision records
│   ├── ARCHITECTURE.md
│   ├── DATA_PRIVACY.md
│   ├── METRICS.md
│   └── PROBLEM.md
├── tests/                     # generator and ingestion tests
├── scripts/demo.sh            # end-to-end local verification
├── .github/workflows/         # CI and static-site deployment
└── Makefile
```

## Documentation

| Document | Description |
|---|---|
| [`docs/PROBLEM.md`](docs/PROBLEM.md) | User problem, scope, and success criteria |
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | Data flow, model grains, interfaces, and deployment |
| [`docs/METRICS.md`](docs/METRICS.md) | Authoritative metric and SQL-source contract |
| [`docs/DATA_PRIVACY.md`](docs/DATA_PRIVACY.md) | Synthetic-data policy and publication checklist |
| [`docs/adr/`](docs/adr/) | Five decisions and rejected alternatives |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Local setup, quality gates, and metric-change process |
| [`CHANGELOG.md`](CHANGELOG.md) | Unreleased and released changes |

## Data privacy

This repository open-sources the pipeline, model, and operating logic—not a business’s records. Every checked-in row is generated from documented generic assumptions. Contact IDs are synthetic hashes, amounts are invented rounded values, and no names, emails, company identifiers, or observed operating figures are used.

Read the full policy in [`docs/DATA_PRIVACY.md`](docs/DATA_PRIVACY.md).

## Contributing

Contributions are welcome, especially new synthetic source adapters, metric tests, and accessibility improvements. Metric changes must update dbt SQL, tests, and [`docs/METRICS.md`](docs/METRICS.md) in the same pull request. Real or client-derived data is never accepted.

See [`CONTRIBUTING.md`](CONTRIBUTING.md).

## License

MIT — see [`LICENSE`](LICENSE).
