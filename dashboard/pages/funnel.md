---
title: Funnel
description: Two asymmetric acquisition lanes, modeled without pretending their stages are identical.
---

```sql content_funnel
select
    stage,
    stage_order,
    sum(contact_count) as contacts_reached
from funnel.fct_funnel_daily
where lane = 'content_dm'
group by stage, stage_order
order by stage_order
```

```sql marketplace_funnel
select
    stage,
    stage_order,
    sum(contact_count) as contacts_reached
from funnel.fct_funnel_daily
where lane = 'marketplace'
group by stage, stage_order
order by stage_order
```

```sql latest_transition_detail
select
    channel,
    lane,
    from_stage_order,
    from_stage || ' → ' || to_stage as transition,
    eligible_contacts,
    converted_contacts,
    conversion_rate,
    trailing_4_week_conversion_rate,
    median_days_in_stage,
    is_trailing_4_week_bottleneck
from funnel.fct_channel_conversion
where week_start = (
    select max(week_start)
    from funnel.mart_weekly_leading_lagging
    where reach_count > 0
)
order by lane, channel, from_stage_order
```

```sql trailing_conversion
select
    channel,
    from_stage || ' → ' || to_stage as transition,
    trailing_4_week_conversion_rate
from funnel.fct_channel_conversion
where week_start = (
    select max(week_start)
    from funnel.mart_weekly_leading_lagging
    where reach_count > 0
)
  and trailing_4_week_conversion_rate is not null
order by trailing_4_week_conversion_rate
```

The lanes stay structurally honest: content/DM has nine observable stages; marketplace has four. Cross-channel comparisons happen through a shared `won` / `lost` / `open` outcome, not by forcing unlike stages into false equivalents.

## Content and direct outreach

<FunnelChart
  data={content_funnel}
  nameCol=stage
  valueCol=contacts_reached
  valueFmt=num0
  showPercent=true
  funnelSort=none
  title="Content / DM lane"
/>

## Marketplace

<FunnelChart
  data={marketplace_funnel}
  nameCol=stage
  valueCol=contacts_reached
  valueFmt=num0
  showPercent=true
  funnelSort=none
  title="Marketplace lane"
/>

## Trailing four-week conversion

<BarChart
  data={trailing_conversion}
  x=transition
  y=trailing_4_week_conversion_rate
  series=channel
  swapXY=true
  yFmt=pct1
  yAxisTitle="Conversion rate"
  title="Transition efficiency by channel"
/>

## Transition detail

<DataTable data={latest_transition_detail} search=true>
  <Column id=channel />
  <Column id=lane />
  <Column id=transition />
  <Column id=eligible_contacts title="Entered" fmt=num0 />
  <Column id=converted_contacts title="Progressed" fmt=num0 />
  <Column id=conversion_rate title="Week conversion" fmt=pct1 />
  <Column id=trailing_4_week_conversion_rate title="4-week conversion" fmt=pct1 />
  <Column id=median_days_in_stage title="Median days" fmt=num1 />
  <Column id=is_trailing_4_week_bottleneck title="Bottleneck" />
</DataTable>
