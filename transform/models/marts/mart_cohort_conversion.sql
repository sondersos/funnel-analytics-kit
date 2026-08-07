with contacts as (
    select
        contact_hash,
        channel,
        lane,
        cast(date_trunc('week', min(event_ts)) as date) as cohort_week
    from {{ ref('fct_funnel_events') }}
    group by 1, 2, 3
),

targets as (
    select *
    from (
        values
            ('content_dm', 'Call Held'),
            ('content_dm', 'Client Signed'),
            ('marketplace', 'Interview'),
            ('marketplace', 'Hired')
    ) as target_definitions(lane, target_stage)
),

target_reached as (
    select
        contact_hash,
        channel,
        lane,
        stage as target_stage,
        cast(date_trunc('week', min(event_ts)) as date) as reached_week
    from {{ ref('fct_funnel_events') }}
    where stage in ('Call Held', 'Client Signed', 'Interview', 'Hired')
    group by 1, 2, 3, 4
),

analysis_limit as (
    select cast(date_trunc('week', max(event_ts)) as date) as maximum_week
    from {{ ref('fct_funnel_events') }}
),

maximum_offset as (
    select max(datediff('week', contacts.cohort_week, analysis_limit.maximum_week))::integer as value
    from contacts
    cross join analysis_limit
),

offsets as (
    select unnest(generate_series(0, value))::integer as week_offset
    from maximum_offset
),

journeys as (
    select
        contacts.contact_hash,
        contacts.channel,
        contacts.lane,
        contacts.cohort_week,
        targets.target_stage,
        target_reached.reached_week
    from contacts
    inner join targets using (lane)
    left join target_reached using (contact_hash, channel, lane, target_stage)
)

select
    md5(
        concat_ws(
            '|',
            cast(journeys.cohort_week as varchar),
            journeys.channel,
            journeys.lane,
            journeys.target_stage,
            cast(offsets.week_offset as varchar)
        )
    ) as cohort_metric_key,
    journeys.cohort_week,
    journeys.channel,
    journeys.lane,
    journeys.target_stage,
    offsets.week_offset,
    count(distinct journeys.contact_hash) as cohort_size,
    count(
        distinct case
            when journeys.reached_week
                <= journeys.cohort_week + offsets.week_offset * interval '1 week'
                then journeys.contact_hash
        end
    ) as reached_contacts,
    count(
        distinct case
            when journeys.reached_week
                <= journeys.cohort_week + offsets.week_offset * interval '1 week'
                then journeys.contact_hash
        end
    )::double / nullif(count(distinct journeys.contact_hash), 0) as cumulative_conversion_rate
from journeys
cross join offsets
cross join analysis_limit
where journeys.cohort_week + offsets.week_offset * interval '1 week'
    <= analysis_limit.maximum_week
group by 1, 2, 3, 4, 5, 6
