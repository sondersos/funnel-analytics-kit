---
title: Cohorts
description: Follow weekly entrants forward instead of mixing mature and immature opportunities.
---

```sql content_call_held_cohorts
select
    cohort_week,
    week_offset,
    strftime(cohort_week, '%Y-%m-%d') as cohort,
    cohort_size,
    reached_contacts as reached_count,
    cumulative_conversion_rate
from funnel.mart_cohort_conversion
where lane = 'content_dm'
  and target_stage = 'Call Held'
  and cohort_week >= (
      select max(cohort_week) - interval 3 week
      from funnel.mart_cohort_conversion
      where lane = 'content_dm' and target_stage = 'Call Held'
  )
order by cohort_week, week_offset
```

```sql content_signed_cohorts
select
    cohort_week,
    week_offset,
    strftime(cohort_week, '%Y-%m-%d') as cohort,
    cohort_size,
    reached_contacts as reached_count,
    cumulative_conversion_rate
from funnel.mart_cohort_conversion
where lane = 'content_dm'
  and target_stage = 'Client Signed'
  and cohort_week >= (
      select max(cohort_week) - interval 3 week
      from funnel.mart_cohort_conversion
      where lane = 'content_dm' and target_stage = 'Client Signed'
  )
order by cohort_week, week_offset
```

```sql marketplace_hired_cohorts
select
    cohort_week,
    week_offset,
    strftime(cohort_week, '%Y-%m-%d') as cohort,
    cohort_size,
    reached_contacts as reached_count,
    cumulative_conversion_rate
from funnel.mart_cohort_conversion
where lane = 'marketplace'
  and target_stage = 'Hired'
  and cohort_week >= (
      select max(cohort_week) - interval 3 week
      from funnel.mart_cohort_conversion
      where lane = 'marketplace' and target_stage = 'Hired'
  )
order by cohort_week, week_offset
```

```sql cohort_detail
select
    cohort_week,
    channel,
    lane,
    target_stage,
    week_offset,
    cohort_size,
    reached_contacts as reached_count,
    cumulative_conversion_rate
from funnel.mart_cohort_conversion
order by cohort_week desc, channel, target_stage, week_offset
```

Each line starts with contacts entering in the same ISO week. The rate can only hold or rise as the week offset advances; a decrease is a model-quality failure.

## Content / DM → call held

<LineChart
  data={content_call_held_cohorts}
  x=week_offset
  y=cumulative_conversion_rate
  series=cohort
  yFmt=pct1
  yMin=0
  yMax=1
  markers=true
  xAxisTitle="Weeks since entry"
  yAxisTitle="Cumulative conversion"
  title="Call-held conversion curve"
/>

## Content / DM → client signed

<LineChart
  data={content_signed_cohorts}
  x=week_offset
  y=cumulative_conversion_rate
  series=cohort
  yFmt=pct1
  yMin=0
  yMax=1
  markers=true
  xAxisTitle="Weeks since entry"
  yAxisTitle="Cumulative conversion"
  title="Signed-client conversion curve"
/>

## Marketplace → hired

<LineChart
  data={marketplace_hired_cohorts}
  x=week_offset
  y=cumulative_conversion_rate
  series=cohort
  yFmt=pct1
  yMin=0
  yMax=1
  markers=true
  xAxisTitle="Weeks since entry"
  yAxisTitle="Cumulative conversion"
  title="Hired conversion curve"
/>

## Cohort detail

<DataTable data={cohort_detail} search=true rows=15>
  <Column id=cohort_week title="Cohort week" />
  <Column id=channel />
  <Column id=lane />
  <Column id=target_stage title="Target stage" />
  <Column id=week_offset title="Week offset" fmt=num0 />
  <Column id=cohort_size title="Cohort size" fmt=num0 />
  <Column id=reached_count title="Reached" fmt=num0 />
  <Column id=cumulative_conversion_rate title="Cumulative conversion" fmt=pct1 />
</DataTable>
