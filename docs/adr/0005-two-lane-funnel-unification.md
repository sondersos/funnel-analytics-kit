# ADR 0005: Preserve two funnel lanes and unify them by outcome

- **Status:** Accepted
- **Date:** 2026-08-06

## Context

Content/direct outreach and services marketplaces do not expose the same journey. Content can begin at an impression and progress through a profile view, engagement, conversation, qualification, call, proposal, and signed client. A marketplace begins at a proposal and may progress through reply, interview, and hire.

Forcing both into one numbered stage list would make dashboards simple but analytically false. Keeping entirely separate models would preserve nuance but make channel-level outcome and time-cost comparisons cumbersome.

## Decision

Model two explicit lane taxonomies in one unified event contract:

- `content_dm`: nine ordered stages ending in `Client Signed`;
- `marketplace`: four ordered stages ending in `Hired`.

Every event carries `channel`, `lane`, `stage`, and lane-specific `stage_order`. Stage conversion and time-in-stage are calculated only between adjacent stages within a lane.

Unify cross-channel reporting through shared terminal outcomes:

- `Client Signed` and `Hired` → `won`;
- explicit closed-without-win outcome → `lost`;
- unresolved at cutoff → `open`.

Shared weekly measures such as entrants, won contacts, signed revenue, and operator hours enable channel comparison without claiming stage equivalence.

## Alternatives considered

### Force a single universal stage sequence

Rejected because “Impression” and “Proposal Sent” are not comparable starts, and “Call Held” has no marketplace equivalent in the source taxonomy. A universal stage number would create misleading stage-to-stage rates.

### Maintain fully separate facts and dashboards

Rejected because shared outcome, cost, and weekly trend questions would require duplicated metric logic and manual reconciliation.

### Map both lanes into broad generic stages such as awareness, consideration, and conversion

Rejected as the primary model because the abstraction would erase operationally actionable transitions. Broad stage groups could be a future secondary dimension, but not a replacement for observed stages.

### Compare only terminal wins

Rejected because terminal outcomes alone cannot identify where a lane is constrained or how long progress takes.

## Consequences

### Positive

- Lane reports remain faithful to actual source behavior.
- One event schema supports shared tests and lineage.
- Cross-channel outcome and time-cost comparisons are possible.
- Funnel visualizations can show each lane at its natural depth.
- The asymmetry is explicit rather than hidden in dashboard logic.

### Negative

- Some measures need lane-aware definitions, especially reach and engagement.
- Stage conversion cannot be compared by raw stage number across lanes.
- Queries must partition by lane when using `stage_order`.
- New channel types may require a new lane or a documented mapping decision.

## Invariants

- `(lane, stage)` maps to exactly one `stage_order`.
- Stage order is contiguous and starts at 1 within each lane.
- Adjacent transitions never cross lanes.
- A contact’s stage timestamps do not move backward.
- Won status requires the lane’s terminal win stage.
- Each channel maps to exactly one lane.
