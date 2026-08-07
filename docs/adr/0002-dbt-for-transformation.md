# ADR 0002: Use dbt-core for transformation and metric governance

- **Status:** Accepted
- **Date:** 2026-08-06

## Context

The project needs more than SQL that happens to produce charts. Reviewers and future contributors need to see model boundaries, lineage, grains, tests, descriptions, and the exact layer that owns a metric. The transformation should remain readable as SQL while supporting automated quality gates.

## Decision

Use dbt-core with the dbt-duckdb adapter. Organize models into staging, intermediate, and marts layers:

- staging models clean one raw source each;
- `int_funnel_events` unifies source events and lane taxonomies;
- dimensions, facts, and marts expose tested downstream contracts.

Use schema tests and custom SQL tests for keys, relationships, accepted values, rate bounds, chronology, bottleneck selection, CAC null behavior, and cohort monotonicity. Generate dbt docs and lineage artifacts as part of the build.

## Alternatives considered

### Raw SQL scripts invoked from Python or Make

Rejected because execution order, dependencies, documentation, model selection, and tests would need to be rebuilt manually. Raw scripts can be sufficient for a tiny private pipeline, but they would hide the governance behavior this repository is meant to demonstrate.

### Python or pandas transformations

Rejected as the primary modeling layer because the core work is relational and metric-oriented. Python remains appropriate for generation and ingestion; using it for the marts would make SQL lineage and warehouse execution less visible.

### A hosted semantic-layer product

Rejected because it would introduce an account and another runtime dependency. The contract in `docs/METRICS.md` plus tested dbt marts is enough for this repository’s scope.

## Consequences

### Positive

- Explicit dependency graph and model selection.
- Built-in and custom tests close to the data contracts.
- Generated catalog and lineage documentation.
- SQL remains reviewable and adapter-oriented.
- Evidence can consume stable marts instead of raw sources.

### Negative

- More project structure than a handful of SQL files.
- dbt adapter versions must be managed.
- Custom metric invariants still require deliberate tests; dbt does not invent them.
- Generated target artifacts must be kept out of source control unless intentionally published.

## Guardrail

Evidence may aggregate a mart for a page, but any new governed denominator, attribution rule, or time window must first be modeled, tested, and documented in dbt.
