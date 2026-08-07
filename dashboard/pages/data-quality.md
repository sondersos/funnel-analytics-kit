---
title: Data quality
description: Lightweight presentation checks over tested dbt marts.
---

```sql quality_checks
with checks as (
    select
        'Event IDs are unique' as check_name,
        count(*) as checked_rows,
        count(*) - count(distinct event_id) as failed_rows
    from funnel.fct_funnel_events

    union all

    select
        'Required event fields are complete',
        count(*),
        count(*) filter (
            where event_id is null
               or contact_hash is null
               or channel is null
               or lane is null
               or stage is null
               or event_ts is null
        )
    from funnel.fct_funnel_events

    union all

    select
        'Channels resolve to the dimension',
        count(*),
        count(*) filter (where d.channel is null)
    from funnel.fct_funnel_events e
    left join funnel.dim_channel d using (channel)

    union all

    select
        'Conversion rates stay in [0, 1]',
        count(*),
        count(*) filter (where conversion_rate < 0 or conversion_rate > 1)
    from funnel.fct_channel_conversion

    union all

    select
        'Cohort curves are monotonic',
        count(*),
        count(*) filter (
            where previous_rate is not null
              and cumulative_conversion_rate < previous_rate
        )
    from (
        select
            *,
            lag(cumulative_conversion_rate) over (
                partition by cohort_week, channel, target_stage
                order by week_offset
            ) as previous_rate
        from funnel.mart_cohort_conversion
    ) cohorts
)
select
    check_name,
    checked_rows,
    failed_rows,
    case when failed_rows = 0 then 'PASS' else 'FAIL' end as status
from checks
order by status desc, check_name
```

```sql quality_summary
select
    count(*) as checks_run,
    count(*) filter (where status = 'PASS') as checks_passing,
    count(*) filter (where status = 'FAIL') as checks_failing
from ${quality_checks}
```

```sql mart_inventory
select 'dim_channel' as model, count(*) as row_count from funnel.dim_channel
union all
select 'dim_date', count(*) from funnel.dim_date
union all
select 'fct_funnel_events', count(*) from funnel.fct_funnel_events
union all
select 'fct_funnel_daily', count(*) from funnel.fct_funnel_daily
union all
select 'fct_channel_conversion', count(*) from funnel.fct_channel_conversion
union all
select 'mart_weekly_leading_lagging', count(*) from funnel.mart_weekly_leading_lagging
union all
select 'mart_cohort_conversion', count(*) from funnel.mart_cohort_conversion
order by model
```

```sql freshness
select
    max(event_ts) as latest_event_ts,
    cast(current_timestamp as timestamp) - max(event_ts) as snapshot_age,
    count(*) as modeled_events,
    count(distinct contact_hash) as modeled_contacts
from funnel.fct_funnel_events
```

These checks make dashboard breakage visible. The dbt test suite remains the authoritative gate for keys, relationships, accepted values, rate bounds, and metric invariants.

<BigValue data={quality_summary} value=checks_run title="Checks run" fmt=num0 />
<BigValue data={quality_summary} value=checks_passing title="Passing" fmt=num0 />
<BigValue data={quality_summary} value=checks_failing title="Failing" fmt=num0 />

## Presentation checks

<DataTable data={quality_checks}>
  <Column id=check_name title="Check" />
  <Column id=status />
  <Column id=checked_rows title="Rows checked" fmt=num0 />
  <Column id=failed_rows title="Failures" fmt=num0 />
</DataTable>

## Warehouse snapshot

<DataTable data={freshness}>
  <Column id=latest_event_ts title="Latest event" />
  <Column id=snapshot_age title="Snapshot age" />
  <Column id=modeled_events title="Events" fmt=num0 />
  <Column id=modeled_contacts title="Contacts" fmt=num0 />
</DataTable>

## Exported marts

<DataTable data={mart_inventory}>
  <Column id=model />
  <Column id=row_count title="Rows" fmt=num0 />
</DataTable>
