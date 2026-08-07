# ADR 0004: Publish calibrated synthetic data, not real data

- **Status:** Accepted
- **Date:** 2026-08-06

## Context

A public analytics repository needs enough data to exercise ingestion, stage conversion, cohorts, bottlenecks, time cost, and revenue charts. Real funnel exports can expose identities, channel strategy, performance, pricing, and confidential operating conditions even after obvious names are removed.

## Decision

Generate every checked-in data row from a deterministic Python generator using a fixed seed and human-readable assumptions in `generator/calibration.yml`.

The generator creates source-shaped files with synthetic identifiers, timestamps, outcomes, hours, and rounded invented amounts. Calibration comments explain why ranges exist, while making clear that they are generic demonstration assumptions—not observed benchmarks.

No public row may originate from a real company export, even if fields have been removed or hashed.

## Alternatives considered

### Publish anonymized real data

Rejected because removing names does not reliably remove disclosure risk. Timestamps, values, rare sequences, free text, and joins can re-identify records or reveal confidential strategy.

### Publish heavily aggregated real metrics

Rejected because the repository must demonstrate event-level ingestion, testing, and modeling. Aggregates would remove the technical problem while potentially still revealing private performance.

### Generate arbitrary random rows without calibration

Rejected because unconstrained randomness often produces impossible chronology, incoherent funnels, and charts with no analytical value. Reproducible conditional stage behavior is needed to test the pipeline honestly.

### Ship no data

Rejected because a fresh clone would not produce a verifiable local demo.

## Consequences

### Positive

- Safe default for a public repository.
- Reproducible raw files and test fixtures.
- Enough variation to exercise realistic modeling constraints.
- Calibration is visible and reviewable.
- The privacy decision itself becomes an inspectable engineering artifact.

### Negative

- Synthetic results cannot validate a real business strategy.
- Modeled ranges can be mistaken for benchmarks if documentation is ignored.
- The generator and its tests add maintenance work.
- Production adoption still requires private source contracts and governance.

## Guardrails

- Contact hashes must be derived only from a synthetic namespace.
- No names, emails, domains, company identifiers, or copied free text.
- Rounded invented revenue values must be labeled synthetic.
- Screenshots may be created only from a repository-generated build.
- Follow the publication checklist in `docs/DATA_PRIVACY.md` before release.
