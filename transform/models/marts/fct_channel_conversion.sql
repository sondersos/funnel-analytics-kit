with stage_map as (
    select lane, stage_order, min(stage) as stage
    from {{ ref('fct_funnel_events') }}
    group by 1, 2
),

eligible as (
    select
        cast(date_trunc('week', source_event.event_ts) as date) as week_start,
        source_event.channel,
        source_event.lane,
        source_event.stage as from_stage,
        source_event.stage_order as from_stage_order,
        next_map.stage as to_stage,
        source_event.contact_hash,
        source_event.event_ts as from_event_ts,
        next_event.event_ts as to_event_ts
    from {{ ref('fct_funnel_events') }} source_event
    inner join stage_map next_map
        on source_event.lane = next_map.lane
        and source_event.stage_order + 1 = next_map.stage_order
    left join {{ ref('fct_funnel_events') }} next_event
        on source_event.contact_hash = next_event.contact_hash
        and source_event.channel = next_event.channel
        and source_event.lane = next_event.lane
        and source_event.stage_order + 1 = next_event.stage_order
        and next_event.event_ts >= source_event.event_ts
),

weekly as (
    select
        week_start,
        channel,
        lane,
        from_stage,
        from_stage_order,
        to_stage,
        count(distinct contact_hash) as eligible_contacts,
        count(distinct case when to_event_ts is not null then contact_hash end) as converted_contacts,
        count(distinct case when to_event_ts is not null then contact_hash end)::double
            / nullif(count(distinct contact_hash), 0) as conversion_rate,
        median(
            case
                when to_event_ts is not null
                    then datediff('second', from_event_ts, to_event_ts) / 86400.0
            end
        ) as median_days_in_stage
    from eligible
    group by 1, 2, 3, 4, 5, 6
),

rolling as (
    select
        *,
        sum(converted_contacts) over trailing_window::double
            / nullif(sum(eligible_contacts) over trailing_window, 0) as trailing_4_week_conversion_rate
    from weekly
    window trailing_window as (
        partition by channel, lane, from_stage_order
        order by week_start
        range between interval 3 week preceding and current row
    )
),

ranked as (
    select
        *,
        row_number() over (
            partition by channel, lane, week_start
            order by trailing_4_week_conversion_rate, from_stage_order
        ) as bottleneck_rank
    from rolling
)

select
    md5(
        concat_ws(
            '|',
            cast(week_start as varchar),
            channel,
            lane,
            from_stage,
            to_stage
        )
    ) as conversion_key,
    week_start,
    channel,
    lane,
    from_stage,
    from_stage_order,
    to_stage,
    eligible_contacts,
    converted_contacts,
    conversion_rate,
    median_days_in_stage,
    trailing_4_week_conversion_rate,
    bottleneck_rank = 1 as is_trailing_4_week_bottleneck
from ranked
