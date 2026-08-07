# Metric contract

**Status:** Authoritative  
**Contract version:** 1  
**Owners:** Analytics engineering for definitions and tests; dashboard for presentation only

This document defines the meaning, grain, SQL owner, null behavior, and required invariants for every governed metric shown in the Evidence dashboard. If dbt SQL, tests, dashboard queries, and this document disagree, the change is incomplete.

## Contract principles

1. **dbt owns metric semantics.** Evidence may aggregate tested mart outputs but must not invent a competing formula.
2. **A denominator is a cohort, not an unrelated count.** A progressed contact must be a member of the corresponding entered-contact set.
3. **Lane-specific stages remain lane-specific.** Cross-channel reporting uses shared outcomes, not false stage equivalence.
4. **Zero and missing are different.** A true observed zero stays zero; a metric with no valid denominator is `NULL`.
5. **Recent cohorts are right-censored.** Cohort curves expose maturity; simple conversion rankings must be interpreted with that limitation.
6. **All weeks are ISO weeks starting Monday.** `week_start` is a `DATE` representing that Monday.
7. **Contacts are counted distinctly.** Repeated source rows must not inflate a stage count.

## Canonical stage and outcome values

| Lane | Ordered stages |
|---|---|
| `content_dm` | Impression, Profile View, Engagement, Conversation Started, Qualified Lead, Call Booked, Call Held, Proposal Sent, Client Signed |
| `marketplace` | Proposal Sent, Reply, Interview, Hired |

Shared outcomes:

- `won`: reached `Client Signed` or `Hired`.
- `lost`: explicitly closed without a win.
- `open`: neither won nor explicitly lost at the dataset cutoff.

## Dashboard mart interface

Evidence extracts each model through `dashboard/sources/funnel/<model>.sql`. The source files are deliberately thin; these dbt models and columns form the presentation contract.

### `dim_channel`

Grain: one row per channel.

| Required column | Type | Contract |
|---|---|---|
| `channel` | text | Stable unique channel key |
| `lane` | text | `content_dm` or `marketplace` |
| `description` | text | Human-readable synthetic channel description |

### `dim_date`

Grain: one row per calendar date covering all modeled events.

| Required column | Type | Contract |
|---|---|---|
| `date_day` | date | Unique calendar date |
| `week_start` | date | Monday of the ISO week |
| `iso_year` | integer | ISO week-numbering year |
| `iso_week` | integer | ISO week number from 1 to 53 |

Additional date attributes are allowed.

### `fct_funnel_events`

Grain: one synthetic contact reaching one stage once.

| Required column | Type | Contract |
|---|---|---|
| `event_id` | text | Unique deterministic event key |
| `contact_hash` | text | Synthetic contact key |
| `channel` | text | Foreign key to `dim_channel.channel` |
| `lane` | text | Lane associated with the channel |
| `stage` | text | Canonical lane-specific stage |
| `stage_order` | integer | Strictly increasing order within lane |
| `event_ts` | timestamp | Time the contact reached the stage |
| `source_detail` | text | Non-identifying source context |
| `terminal_state` | text | `won`, `lost`, or `open` |

### `fct_funnel_daily`

Grain: `event_date × channel × lane × stage`.

| Required column | Type | Contract |
|---|---|---|
| `event_date` | date | Calendar date of stage event |
| `week_start` | date | ISO week start |
| `channel` | text | Channel key |
| `lane` | text | Funnel lane |
| `stage` | text | Canonical stage |
| `stage_order` | integer | Lane-specific order |
| `event_count` | integer | Number of event rows at this grain |
| `contact_count` | integer | Distinct contacts reaching the stage |
| `won_event_count` | integer | Event rows whose contact has a won terminal state |

`contact_count` must be non-negative and cannot exceed `event_count`.

### `fct_channel_conversion`

Grain: `week_start × channel × from_stage × to_stage`. A complete week-channel-transition spine is emitted, including zero-entry transitions.

| Required column | Type | Contract |
|---|---|---|
| `week_start` | date | ISO week containing both observed stages for converted contacts |
| `channel` | text | Channel key |
| `lane` | text | Funnel lane |
| `from_stage` | text | Denominator stage |
| `to_stage` | text | Immediately subsequent stage |
| `from_stage_order` | integer | Order of denominator stage |
| `eligible_contacts` | integer | Distinct contacts reaching `from_stage` in the week |
| `converted_contacts` | integer | Members of that eligible set reaching `to_stage` in the same ISO week |
| `conversion_rate` | decimal | `converted_contacts / eligible_contacts` |
| `median_days_in_stage` | decimal | Median elapsed days for progressed contacts |
| `trailing_4_week_conversion_rate` | decimal | Weighted rate across the current modeled week and preceding three weeks |
| `is_trailing_4_week_bottleneck` | boolean | Lowest eligible four-week transition for the channel and lane |

### `mart_weekly_leading_lagging`

Grain: `week_start × channel`.

| Required column | Type | Contract |
|---|---|---|
| `week_start` | date | ISO week start |
| `channel` | text | Channel key |
| `reach_count` | integer | Distinct lane entrants |
| `engagement_count` | integer | Distinct content/DM Engagement events |
| `reply_count` | integer | Supplementary lane-progress count: Conversation Started or marketplace Reply events |
| `calls_booked_count` | integer | Distinct contacts booking a call |
| `leading_indicator_total` | integer | Sum of reach, engagement, and call-booked counts |
| `clients_signed_count` | integer | Distinct contacts reaching Client Signed or Hired |
| `lagging_signed_revenue` | decimal | Invented signed amount from the revenue source |
| `activity_hours` | decimal | Synthetic operator hours attributed to channel activity |
| `cac_proxy_hours` | decimal or null | `activity_hours / clients_signed_count` |

All count, amount, and hour columns must be non-negative. `cac_proxy_hours` is `NULL` when `clients_signed_count = 0`.

### `mart_cohort_conversion`

Grain: `cohort_week × channel × target_stage × week_offset`.

| Required column | Type | Contract |
|---|---|---|
| `cohort_week` | date | ISO week of first lane-entry event |
| `channel` | text | Channel key |
| `lane` | text | Funnel lane |
| `target_stage` | text | Stage whose cumulative reach is measured |
| `week_offset` | integer | Whole weeks since cohort entry; starts at 0 |
| `cohort_size` | integer | Distinct contacts entering the lane that week |
| `reached_contacts` | integer | Cohort members reaching target by offset cutoff |
| `cumulative_conversion_rate` | decimal | `reached_contacts / cohort_size` |

Rates and reached counts must be non-decreasing as `week_offset` increases within a cohort, channel, and target stage.

## Metric 1: Stage conversion rate

### Decision supported

Which stage transition is converting efficiently for a channel, and which transition is losing qualified movement?

### Definition

For channel `c`, immediate transition `N → N+1`, and ISO week `w`:

```text
eligible_contacts(c, N, w)
  = distinct contacts whose stage N event occurs in week w

converted_contacts(c, N→N+1, w)
  = members of eligible_contacts who have a later stage N+1 event in week w

stage_conversion_rate
  = converted_contacts / eligible_contacts
```

The numerator is a subset of the denominator. `to_stage` must be the immediate next stage in the same lane, and same-week progression follows the plan's explicitly weekly metric definition. A contact that progresses in a later week remains in the original week's denominator but is not counted in that week's numerator; cohort curves are the governed view for eventual progression over time.

### Inclusion and exclusion

- Include each contact once per stage.
- Include open contacts in the denominator.
- Include a progressed contact regardless of eventual win/loss outcome.
- Exclude records with invalid stage order from the mart; the upstream test must fail.
- Do not compare non-adjacent stages in this metric.

### Null behavior

The complete spine emits a row when `eligible_contacts = 0`; `conversion_rate` is then `NULL` and both counts are zero.

### Exact SQL source

- dbt model: `transform/models/marts/fct_channel_conversion.sql`
- columns: `eligible_contacts`, `converted_contacts`, `conversion_rate`
- grouping keys: `week_start`, `channel`, `lane`, `from_stage`, `to_stage`
- Evidence extraction: `dashboard/sources/funnel/fct_channel_conversion.sql`
- Dashboard consumers: `dashboard/pages/channels.md`, `dashboard/pages/funnel.md`, `dashboard/pages/data-quality.md`

### Required dbt invariants

- `eligible_contacts > 0`
- `converted_contacts >= 0`
- `converted_contacts <= eligible_contacts`
- every modeled week-channel pair contains every transition in its lane
- non-null rates are between 0 and 1 inclusive
- `to_stage` resolves to `from_stage_order + 1` in the lane stage map
- grouping key is unique
- executable tests: `assert_conversion_counts_consistent.sql`, `assert_conversion_rate_bounds.sql`, and `assert_conversion_transition_spine_complete.sql`

## Metric 2: Time in stage

### Decision supported

Where do progressing opportunities wait longest before reaching the next stage?

### Definition

For each contact that progresses across an immediate transition:

```text
elapsed_days = (to_stage.event_ts - from_stage.event_ts) / 24 hours
time_in_stage = median(elapsed_days)
```

The median is calculated at the same weekly channel-transition grain as stage conversion and therefore covers same-week progression only.

### Inclusion and exclusion

- Include only contacts with both consecutive timestamps.
- Require `to_stage.event_ts >= from_stage.event_ts`.
- Exclude contacts that have not yet progressed; they are right-censored and do not receive an invented duration.
- Keep zero-day progress when timestamps are equal or occur within the same day.

### Null behavior

If no contact in the group progresses, `median_days_in_stage` is `NULL`.

### Exact SQL source

- dbt model: `transform/models/marts/fct_channel_conversion.sql`
- column: `median_days_in_stage`
- source events: `fct_funnel_events.event_ts`
- Evidence extraction: `dashboard/sources/funnel/fct_channel_conversion.sql`
- Dashboard consumers: `dashboard/pages/index.md`, `dashboard/pages/channels.md`, `dashboard/pages/funnel.md`

### Required dbt invariants

- no negative elapsed durations
- non-null median is non-negative
- only adjacent stages contribute
- grouping key remains unique
- executable test: `assert_time_in_stage_non_negative.sql`; chronology is also guarded by `assert_funnel_stage_order_monotonic.sql`

## Metric 3: Trailing four-week bottleneck

### Decision supported

Which transition is the current limiting constraint for each channel?

### Definition

For each modeled ISO week, use that week and the preceding three calendar weeks. For each eligible channel-transition:

```text
trailing_4_week_conversion_rate
  = sum(converted_contacts) / sum(eligible_contacts)

bottleneck
  = transition with the lowest trailing_4_week_conversion_rate per channel and lane
```

The rate is weighted by entrants; it is not an unweighted average of weekly rates.

### Eligibility and tie-breaking

- Require `sum(eligible_contacts) > 0` across the window.
- Compare transitions only within the same channel and lane.
- If rates tie, flag the earlier `from_stage_order` to keep the result deterministic.
- Exactly one eligible transition per `channel × lane × week_start` is flagged.

### Null behavior

If a channel has no eligible transition in the window, no row is flagged. The dashboard shows an explicit empty-state message.

### Exact SQL source

- dbt model: `transform/models/marts/fct_channel_conversion.sql`
- columns: `trailing_4_week_conversion_rate`, `is_trailing_4_week_bottleneck`
- Evidence extraction: `dashboard/sources/funnel/fct_channel_conversion.sql`
- Dashboard consumers: `dashboard/pages/index.md`, `dashboard/pages/channels.md`, `dashboard/pages/funnel.md`

### Required dbt invariants

- non-null trailing rate is between 0 and 1 inclusive
- exactly one flag per modeled `week_start × channel × lane`
- flagged rows have a non-null trailing rate
- flagged row equals the deterministic minimum eligible rate
- executable test: `assert_single_bottleneck_per_channel_week.sql`

## Metric 4: CAC proxy in operator hours

### Decision supported

How much operator time does a channel require for each signed client when there is no paid-media spend?

### Definition

For channel `c` and reporting period `p`:

```text
cac_proxy_hours(c, p)
  = sum(activity_hours for channel c in p)
    / distinct won contacts for channel c in p
```

This is a cost proxy, not financial customer acquisition cost. It intentionally uses time because no ad-spend or fully loaded labor-cost dataset exists.

### Attribution

- Attribute synthetic activity and call hours to their source channel.
- Attribute a won contact to the channel carried through the unified event model.
- Count a won contact once in the period of its terminal win event.
- Sum each source activity record’s hours once; do not duplicate hours during event unpivoting.

### Null behavior

If `clients_signed_count = 0`, `cac_proxy_hours` is `NULL`. Zero would incorrectly imply acquisition required no time.

### Exact SQL source

- dbt model: `transform/models/marts/mart_weekly_leading_lagging.sql`
- columns: `activity_hours`, `clients_signed_count`, `cac_proxy_hours`
- grouping keys: `week_start`, `channel`
- Evidence extraction: `dashboard/sources/funnel/mart_weekly_leading_lagging.sql`
- Dashboard consumers: `dashboard/pages/index.md`, `dashboard/pages/channels.md`

For multi-week dashboard totals, Evidence recomputes `sum(activity_hours) / nullif(sum(clients_signed_count), 0)`. It must not average weekly `cac_proxy_hours` values.

### Required dbt invariants

- `activity_hours >= 0`
- `clients_signed_count >= 0`
- `cac_proxy_hours is null` when `clients_signed_count = 0`
- otherwise `cac_proxy_hours = activity_hours / clients_signed_count` within numeric tolerance
- executable test: `assert_cac_proxy_non_negative.sql`

## Metric 5: Leading and lagging indicators

### Decision supported

Are early funnel signals moving before signed revenue, or is activity increasing without commercial outcomes?

### Definition

All measures use `week_start × channel` grain.

| Measure | Classification | Lane-aware definition |
|---|---|---|
| `reach_count` | Leading | Distinct contacts at lane stage order 1: Impression for content/DM and Proposal Sent for marketplace |
| `engagement_count` | Leading | Distinct contacts reaching Engagement |
| `reply_count` | Diagnostic | Distinct contacts reaching Conversation Started or Reply; retained for lane analysis but excluded from the governed leading composite |
| `calls_booked_count` | Leading | Distinct contacts reaching Call Booked; zero for lanes without that stage |
| `leading_indicator_total` | Leading composite count | Sum of reach, engagement, and call-booked counts; used as a compact mart check, not plotted as a new unit |
| `clients_signed_count` | Lagging outcome count | Distinct contacts reaching Client Signed or Hired |
| `lagging_signed_revenue` | Lagging value | Sum of invented signed amounts from the revenue source |

The dashboard shows reach, engagement, and calls booked on the primary axis and `lagging_signed_revenue` on a labeled secondary axis. `reply_count` remains available for lane-specific diagnosis but is not added to the governed leading composite. Revenue is never added to activity counts.

### Null behavior

Observed weekly counts and amounts with no events are zero when a date-channel spine emits the row. A missing row means the model did not produce the expected grain and should be treated as a data-quality issue.

### Exact SQL source

- dbt model: `transform/models/marts/mart_weekly_leading_lagging.sql`
- columns: `reach_count`, `engagement_count`, `reply_count`, `calls_booked_count`, `leading_indicator_total`, `clients_signed_count`, `lagging_signed_revenue`
- grouping keys: `week_start`, `channel`
- Evidence extraction: `dashboard/sources/funnel/mart_weekly_leading_lagging.sql`
- Dashboard consumers: `dashboard/pages/index.md`, `dashboard/pages/channels.md`

### Required dbt invariants

- grouping key is unique
- all measures are non-negative
- signed revenue reconciles to the signed synthetic revenue source
- source rows reconcile to documented lane-entry and terminal stages
- executable tests: `assert_weekly_leading_lagging_non_negative.sql` and `assert_signed_revenue_reconciles.sql`

## Metric 6: Cohort conversion curve

### Decision supported

Are entrant cohorts improving after accounting for how long each cohort has had to progress?

### Definition

A cohort contains distinct contacts whose first lane-entry event occurs in ISO week `cohort_week`. For target stage `t` and non-negative integer week offset `k`:

```text
cutoff = end of ISO week (cohort_week + k weeks)

reached_contacts
  = cohort members whose first target-stage event_ts <= cutoff

cumulative_conversion_rate
  = reached_contacts / cohort_size
```

Content/DM dashboard targets are `Call Held` and `Client Signed`. Marketplace targets are `Interview` and `Hired`.

### Inclusion and exclusion

- Assign each contact to one cohort per channel and lane using its first entry event.
- Keep the denominator fixed across offsets.
- Count each contact at most once per target stage.
- Emit offsets only through the dataset cutoff.
- Never fill future offsets for immature cohorts.

### Null behavior

`cohort_size` must be positive for emitted rows. Therefore `cumulative_conversion_rate` is non-null.

### Exact SQL source

- dbt model: `transform/models/marts/mart_cohort_conversion.sql`
- columns: `cohort_week`, `channel`, `lane`, `target_stage`, `week_offset`, `cohort_size`, `reached_contacts`, `cumulative_conversion_rate`
- Evidence extraction: `dashboard/sources/funnel/mart_cohort_conversion.sql`
- Dashboard consumers: `dashboard/pages/cohorts.md`, `dashboard/pages/data-quality.md`

### Required dbt invariants

- grouping key is unique
- `week_offset >= 0`
- `cohort_size > 0`
- `0 <= reached_contacts <= cohort_size`
- rate is between 0 and 1 inclusive
- cohort size is constant across offsets
- reached count and rate are monotonic non-decreasing across offsets
- executable tests: `assert_cohort_conversion_bounds.sql` and `assert_cohort_conversion_monotonic.sql`

## Evidence presentation checks

The Data Quality page repeats a small subset of checks over extracted marts:

- unique event IDs;
- required event fields complete;
- channels resolve to `dim_channel`;
- conversion rates remain in bounds;
- cohort curves remain monotonic;
- all expected marts exported with row counts.

These checks protect the presentation boundary. They do not replace dbt tests, because a dashboard build is not the correct authority for transformation correctness.

## Change protocol

Any semantic or schema change requires one pull request containing:

1. Updated dbt model SQL.
2. Updated schema/custom dbt tests.
3. Updated contract text and required columns in this document.
4. Updated Evidence queries and components.
5. A changelog entry for user-visible meaning or schema changes.

Changing a label without changing the formula is a presentation change. Changing a denominator, cohort anchor, eligibility rule, attribution rule, null rule, or time window is a metric-contract change.
