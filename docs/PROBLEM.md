# The funnel visibility problem

## Problem in one sentence

Solo and small B2B service businesses run outbound across content, direct messages, marketplaces, calls, and spreadsheets, but those systems do not share a funnel definition—so channel decisions are made from partial counts and intuition.

## What breaks in practice

Each source describes a different slice of demand:

- Content platforms emphasize impressions and engagement.
- Direct-message workflows count sends, replies, and conversations.
- Marketplaces report proposals, interviews, and hires.
- Calendars know which calls were booked or held.
- Revenue trackers know which work was signed.

Those numbers are individually useful but not directly comparable. “Impressions,” “proposals,” and “calls” are different points in different journeys. Adding them together creates a large number without creating understanding.

Three operating questions remain unanswered:

1. **Where is the leak?** Which transition is constraining progress now?
2. **Which channel is working?** Which source produces meaningful outcomes relative to the time invested?
3. **Are leading signals becoming lagging outcomes?** Are reach, response, and calls moving before signed revenue—or moving without it?

## Who this is for

The primary user is an operator, analyst, or RevOps generalist supporting a solo or small B2B service business with:

- multiple outbound channels;
- low enough volume that a cloud warehouse is unnecessary;
- meaningful operator-time cost but little or no ad spend;
- CSV access to source activity;
- a need for definitions that can survive beyond a spreadsheet.

## Why channel-native reports are insufficient

Channel reports optimize for their own product. They rarely provide:

- a shared definition of a contact or funnel entrant;
- stage-to-stage conversion with a stable denominator;
- time between consecutive stages;
- operator hours per signed client;
- cross-channel terminal outcomes;
- cohort maturity, which separates recent entrants from older opportunities;
- tests that catch impossible rates, duplicate events, or orphaned channels.

The missing asset is not another chart. It is a small, explicit analytics layer that normalizes events, preserves each lane’s real shape, governs metric definitions, and then renders those definitions consistently.

## Product response

`funnel-analytics-kit` provides:

- deterministic synthetic source files safe for a public repository;
- typed ingestion into a local DuckDB warehouse;
- dbt staging, intermediate, and marts layers;
- a unified event grain of one contact reaching one stage at one time;
- two lane-specific taxonomies with one shared outcome vocabulary;
- six documented metrics with enforceable invariants;
- a five-page Evidence dashboard built from exported dbt marts;
- a static deployment target with no runtime warehouse connection.

## Scope boundaries

This project intentionally does not provide:

- CRM write-back or workflow automation;
- identity resolution across untrusted real-world systems;
- ad-platform attribution or multi-touch revenue attribution;
- forecasting or causal claims;
- a hosted multi-tenant application;
- real company benchmarks;
- a recommendation that synthetic conversion ranges are universal norms.

The project demonstrates a modeling pattern. A production adoption would need source-specific contracts, access controls, retention rules, and calibration based on the adopting organization’s own private data.

## Success criteria

The project succeeds when a reviewer can:

1. Run the pipeline locally without a cloud account.
2. Trace every dashboard metric to a named dbt mart and column.
3. See the two funnel lanes without false stage equivalence.
4. Identify a bottleneck from modeled data rather than visual guesswork.
5. Compare channel outcomes to operator hours.
6. Explain why the public dataset is safe to share.
7. Rebuild a static dashboard from source.

## Non-goals as design discipline

The narrow scope is deliberate. DuckDB removes infrastructure work; dbt makes transformation and tests visible; Evidence keeps the presentation reviewable in SQL and Markdown. The result is small enough to clone and inspect, but structured like a real analytics product rather than a one-off notebook.
