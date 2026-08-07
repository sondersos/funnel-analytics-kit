---
title: Funnel command center
description: Leading signals, lagging outcomes, and the current funnel constraint.
---

```sql weekly_signals
select
    week_start,
    sum(reach_count) as reach,
    sum(engagement_count) as engagements,
    sum(calls_booked_count) as calls_booked,
    sum(clients_signed_count) as clients_signed,
    sum(lagging_signed_revenue) as signed_revenue,
    sum(activity_hours) as hours_logged,
    sum(activity_hours) / nullif(sum(clients_signed_count), 0) as cac_proxy_hours
from funnel.mart_weekly_leading_lagging
group by week_start
order by week_start
```

```sql latest_kpis
with compared as (
    select
        *,
        (reach - lag(reach) over (order by week_start))
            / nullif(lag(reach) over (order by week_start), 0) as reach_vs_prior,
        (calls_booked - lag(calls_booked) over (order by week_start))
            / nullif(lag(calls_booked) over (order by week_start), 0) as calls_vs_prior,
        (signed_revenue - lag(signed_revenue) over (order by week_start))
            / nullif(lag(signed_revenue) over (order by week_start), 0) as revenue_vs_prior
    from ${weekly_signals}
)
select *
from compared
where reach > 0
order by week_start desc
limit 1
```

```sql current_bottlenecks
select
    channel,
    lane,
    from_stage || ' → ' || to_stage as transition,
    trailing_4_week_conversion_rate,
    median_days_in_stage
from funnel.fct_channel_conversion
where is_trailing_4_week_bottleneck
  and week_start = (
      select max(week_start)
      from funnel.mart_weekly_leading_lagging
      where reach_count > 0
  )
order by trailing_4_week_conversion_rate, channel
```

```sql latest_channel_pulse
select
    channel,
    sum(reach_count) as reach,
    sum(engagement_count) as engagements,
    sum(calls_booked_count) as calls_booked,
    sum(clients_signed_count) as clients_signed,
    sum(lagging_signed_revenue) as signed_revenue,
    sum(activity_hours) / nullif(sum(clients_signed_count), 0) as cac_proxy_hours
from funnel.mart_weekly_leading_lagging
where week_start = (
    select max(week_start)
    from funnel.mart_weekly_leading_lagging
    where reach_count > 0
)
group by channel
order by clients_signed desc, calls_booked desc
```

One operating view for four outbound surfaces. Read left to right: activity, response, sales motion, outcome.

<BigValue
  data={latest_kpis}
  value=reach
  title="Reach"
  fmt=num0
  comparison=reach_vs_prior
  comparisonFmt=pct1
  comparisonTitle="vs prior week"
/>
<BigValue
  data={latest_kpis}
  value=calls_booked
  title="Calls booked"
  fmt=num0
  comparison=calls_vs_prior
  comparisonFmt=pct1
  comparisonTitle="vs prior week"
/>
<BigValue
  data={latest_kpis}
  value=signed_revenue
  title="Signed revenue"
  fmt=usd0
  comparison=revenue_vs_prior
  comparisonFmt=pct1
  comparisonTitle="vs prior week"
/>
<BigValue
  data={latest_kpis}
  value=cac_proxy_hours
  title="Hours per signed client"
  fmt=num1
/>

## Signals before outcomes

Leading counts and signed revenue share a weekly grain. Revenue uses the secondary axis so unlike units stay explicit.

<LineChart
  data={weekly_signals}
  x=week_start
  y={['reach', 'engagements', 'calls_booked']}
  y2=signed_revenue
  y2Fmt=usd0
  yAxisTitle="Leading indicator count"
  y2AxisTitle="Signed revenue"
  markers=true
  title="Leading and lagging indicators"
/>

## Current constraint

The dbt layer flags the lowest-converting transition over the current modeled week and three preceding weeks for each channel.

<DataTable data={current_bottlenecks} emptySet=warn emptyMessage="No bottleneck is flagged for the latest modeled week.">
  <Column id=channel />
  <Column id=lane />
  <Column id=transition />
  <Column id=trailing_4_week_conversion_rate title="4-week conversion" fmt=pct1 />
  <Column id=median_days_in_stage title="Median days" fmt=num1 />
</DataTable>

## Latest channel pulse

<DataTable data={latest_channel_pulse}>
  <Column id=channel />
  <Column id=reach fmt=num0 />
  <Column id=engagements fmt=num0 />
  <Column id=calls_booked title="Calls booked" fmt=num0 />
  <Column id=clients_signed title="Clients signed" fmt=num0 />
  <Column id=signed_revenue title="Signed revenue" fmt=usd0 />
  <Column id=cac_proxy_hours title="Hours / client" fmt=num1 />
</DataTable>

Continue to [channel performance](channels), inspect the [funnel](funnel), compare [cohorts](cohorts), or audit [data quality](data-quality).
