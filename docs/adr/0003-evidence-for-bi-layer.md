# ADR 0003: Use Evidence.dev for the BI layer

- **Status:** Accepted
- **Date:** 2026-08-06

## Context

The dashboard must be inspectable as code, build against SQL models, and publish as a static site suitable for a portfolio review. A reviewer should not need an account, a running Python server, or a database connection from the browser.

## Decision

Use Evidence.dev with pinned runtime packages. Evidence connects to the built DuckDB file during `npm run sources`, extracts dbt marts, runs page SQL in Markdown, and produces a static site with `npm run build`.

The project contains five decision-oriented pages:

1. Overview
2. Channel performance
3. Funnel
4. Cohorts
5. Data quality

The configured base path is `/funnel-analytics-kit`, and the deployment target is GitHub Pages. The README must label that URL as pending until a real deployment succeeds.

## Alternatives considered

### Streamlit

Rejected as the primary BI layer because it requires a running Python service and can present cold-start or sleeping-instance behavior in a live portfolio review. Streamlit would be reasonable for a highly interactive private analysis tool.

### Metabase

Rejected because it requires a hosted or containerized application, persisted configuration, and a runtime database connection. It also makes page definitions less legible in a code review.

### A custom React dashboard

Rejected because UI infrastructure would overshadow the analytics-engineering goal. The repository needs a polished data product, not a bespoke frontend framework demonstration.

### Static screenshots only

Rejected because screenshots cannot prove query wiring, filtering, source lineage, or reproducibility. Screenshots may supplement the README only after the real dashboard renders.

## Consequences

### Positive

- SQL and presentation live together in reviewable Markdown.
- Build-time source extraction removes browser database credentials.
- The output is a fast static site.
- Charts, tables, formatting, and downloads are available without custom frontend code.
- Pinned packages make the build interface explicit.

### Negative

- Node and Evidence dependencies are added to the repository.
- A DuckDB file must exist before source extraction.
- Mart column changes can break the build and require coordinated updates.
- GitHub Pages project sites require a matching base path and build directory.

## Guardrails

- Do not duplicate governed metric logic in page queries.
- Do not claim a live URL without an actual successful deployment.
- Do not add screenshots that were mocked or rendered from non-repository data.
- Run `npm run sources:strict` and `npm run build:strict` for dashboard changes.
