---
title: Channel performance
description: Compare channel outcomes, time cost, and stage-level conversion.
---

```sql channel_totals
select
    channel,
    sum(reach_count) as reach,
    sum(calls_booked_count) as calls_booked,
    sum(clients_signed_count) as clients_signed,
    sum(lagging_signed_revenue) as signed_revenue,
    sum(activity_hours) as hours_logged,
    sum(activity_hours) / nullif(sum(clients_signed_count), 0) as cac_proxy_hours
from funnel.mart_weekly_leading_lagging
group by channel
order by clients_signed desc, calls_booked desc
```

```sql weekly_channel_outcomes
select
    week_start,
    channel,
    sum(clients_signed_count) as clients_signed
from funnel.mart_weekly_leading_lagging
group by week_start, channel
order by week_start, channel
```

```sql latest_transitions
select
    channel,
    lane,
    from_stage || ' → ' || to_stage as transition,
    eligible_contacts,
    converted_contacts,
    conversion_rate,
    median_days_in_stage,
    is_trailing_4_week_bottleneck
from funnel.fct_channel_conversion
where week_start = (
    select max(week_start)
    from funnel.mart_weekly_leading_lagging
    where reach_count > 0
)
order by channel, from_stage_order
```

```sql transition_speed
select
    channel,
    from_stage || ' → ' || to_stage as transition,
    median_days_in_stage
from funnel.fct_channel_conversion
where week_start = (
    select max(week_start)
    from funnel.mart_weekly_leading_lagging
    where reach_count > 0
)
  and median_days_in_stage is not null
order by median_days_in_stage desc
```

Channel ranking uses outcomes and operator time—not impressions alone. CAC-proxy is deliberately measured in hours because this funnel has no paid-media spend.

## Outcome and effort

<BarChart
  data={channel_totals}
  x=channel
  y=clients_signed
  y2=hours_logged
  y2SeriesType=line
  yAxisTitle="Signed clients"
  y2AxisTitle="Hours logged"
  labels=true
  title="Outcome relative to operator effort"
/>

<BarChart
  data={channel_totals}
  x=channel
  y=cac_proxy_hours
  yFmt=num1
  yAxisTitle="Hours per signed client"
  labels=true
  title="CAC-proxy by channel"
/>

## Signed-client trend

<LineChart
  data={weekly_channel_outcomes}
  x=week_start
  y=clients_signed
  series=channel
  markers=true
  title="Weekly signed clients by channel"
/>

## Channel scorecard

<DataTable data={channel_totals} sort="clients_signed desc" search=true>
  <Column id=channel />
  <Column id=reach fmt=num0 />
  <Column id=calls_booked title="Calls booked" fmt=num0 />
  <Column id=clients_signed title="Clients signed" fmt=num0 />
  <Column id=signed_revenue title="Signed revenue" fmt=usd0 />
  <Column id=hours_logged title="Hours logged" fmt=num1 />
  <Column id=cac_proxy_hours title="Hours / client" fmt=num1 />
</DataTable>

## Latest stage transitions

<DataTable data={latest_transitions} search=true>
  <Column id=channel />
  <Column id=lane />
  <Column id=transition />
  <Column id=eligible_contacts title="Entered" fmt=num0 />
  <Column id=converted_contacts title="Progressed" fmt=num0 />
  <Column id=conversion_rate title="Conversion" fmt=pct1 />
  <Column id=median_days_in_stage title="Median days" fmt=num1 />
  <Column id=is_trailing_4_week_bottleneck title="4-week bottleneck" />
</DataTable>

## Where deals wait

<BarChart
  data={transition_speed}
  x=transition
  y=median_days_in_stage
  series=channel
  swapXY=true
  yFmt=num1
  yAxisTitle="Median days in stage"
  title="Median time to the next stage"
/>
