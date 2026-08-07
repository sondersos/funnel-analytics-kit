# Contributing to funnel-analytics-kit

Thanks for helping make small-business funnel analytics more transparent, reproducible, and safe to share.

## Before you start

- Use only synthetic data you created for this repository.
- Do not submit names, emails, domains, client IDs, company exports, or observed business figures.
- Keep metric business logic in dbt. Evidence queries may filter, aggregate, and format exported marts, but should not create a second definition of a governed metric.
- Preserve the documented grain of every model and metric.

For material design changes, open an issue first and describe the decision the change helps a user make.

## Local setup

Requirements:

- Python 3.12
- Node.js 20.19.5 and npm 10+
- Git and Make

Run the complete local flow:

```bash
make demo
```

The command bootstraps a Python virtual environment, regenerates synthetic sources, builds the DuckDB warehouse and dbt project, runs tests, generates dbt docs, and builds the Evidence dashboard.

Useful narrower commands:

```bash
make seed
make ingest
make build
make test
make docs
make dashboard
```

## Dashboard development

Build the warehouse before extracting Evidence sources:

```bash
make build
cd dashboard
npm install
npm run sources
npm run dev
```

Before opening a pull request, run:

```bash
cd dashboard
npm run sources:strict
npm run build:strict
```

The project uses the `/funnel-analytics-kit` base path because its deployment target is a GitHub Pages project site.

## Changing a metric

A metric change is a contract change. Update all of the following together:

1. The owning dbt mart SQL.
2. Schema and custom dbt tests for the invariant.
3. [`docs/METRICS.md`](docs/METRICS.md), including grain, formula, null behavior, and exact source columns.
4. Any Evidence page that consumes the changed columns.
5. The changelog if the meaning or output schema changed.

Do not redefine a metric only in a dashboard query. That makes the number impossible to govern outside the page.

## Adding or changing synthetic data

- Put calibration assumptions in `generator/calibration.yml` with plain-language reasoning.
- Keep the seed deterministic.
- Use non-identifying synthetic keys.
- Update generator and ingestion tests.
- Run `make seed` twice and confirm the checked-in CSV output is byte-for-byte stable.
- Re-run the privacy review in [`docs/DATA_PRIVACY.md`](docs/DATA_PRIVACY.md).

## Pull request checklist

- [ ] `make test` passes locally.
- [ ] `npm run sources:strict` passes in `dashboard/` when dashboard files changed.
- [ ] `npm run build:strict` passes in `dashboard/` when dashboard files changed.
- [ ] Metric SQL, tests, docs, and dashboard usage agree.
- [ ] New data is synthetic and contains no identifying information.
- [ ] Documentation links resolve.
- [ ] `CHANGELOG.md` describes user-visible or contract changes.
- [ ] No generated warehouse, dbt target artifacts, Evidence cache, or `node_modules` are included.

## Commit and review guidance

Prefer small commits with one clear purpose. Explain why the change is needed, what contract it affects, and the command output used to verify it. Reviewers should be able to trace every dashboard number back to a documented dbt source.

By contributing, you agree that your contribution is licensed under the repository’s MIT License.
