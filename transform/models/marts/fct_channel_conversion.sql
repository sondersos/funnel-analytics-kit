with stage_map as (
    select *
    from (
        values
            ('content_dm', 'Impression', 1),
            ('content_dm', 'Profile View', 2),
            ('content_dm', 'Engagement', 3),
            ('content_dm', 'Conversation Started', 4),
            ('content_dm', 'Qualified Lead', 5),
            ('content_dm', 'Call Booked', 6),
            ('content_dm', 'Call Held', 7),
            ('content_dm', 'Proposal Sent', 8),
            ('content_dm', 'Client Signed', 9),
            ('marketplace', 'Proposal Sent', 1),
            ('marketplace', 'Reply', 2),
            ('marketplace', 'Interview', 3),
            ('marketplace', 'Hired', 4)
    ) as canonical_stages(lane, stage, stage_order)
),

transitions as (
    select
        current_stage.lane,
        current_stage.stage as from_stage,
        current_stage.stage_order as from_stage_order,
        next_stage.stage as to_stage
    from stage_map current_stage
    inner join stage_map next_stage
        on current_stage.lane = next_stage.lane
        and current_stage.stage_order + 1 = next_stage.stage_order
),

modeled_weeks as (
    select distinct week_start
    from {{ ref('dim_date') }}
),

expected_grain as (
    select
        modeled_weeks.week_start,
        channels.channel,
        channels.lane,
        transitions.from_stage,
        transitions.from_stage_order,
        transitions.to_stage
    from modeled_weeks
    cross join {{ ref('dim_channel') }} channels
    inner join transitions using (lane)
),

eligible as (
    select
        cast(date_trunc('week', source_event.event_ts) as date) as week_start,
        source_event.channel,
        source_event.lane,
        source_event.stage as from_stage,
        source_event.stage_order as from_stage_order,
        next_map.to_stage,
        source_event.contact_hash,
        source_event.event_ts as from_event_ts,
        next_event.event_ts as to_event_ts
    from {{ ref('fct_funnel_events') }} source_event
    inner join transitions next_map
        on source_event.lane = next_map.lane
        and source_event.stage_order = next_map.from_stage_order
    left join {{ ref('fct_funnel_events') }} next_event
        on source_event.contact_hash = next_event.contact_hash
        and source_event.channel = next_event.channel
        and source_event.lane = next_event.lane
        and source_event.stage_order + 1 = next_event.stage_order
        and next_event.event_ts >= source_event.event_ts
        and date_trunc('week', next_event.event_ts) = date_trunc('week', source_event.event_ts)
),

observed as (
    select
        week_start,
        channel,
        lane,
        from_stage,
        from_stage_order,
        to_stage,
        count(distinct contact_hash) as eligible_contacts,
        count(distinct case when to_event_ts is not null then contact_hash end) as converted_contacts,
        median(
            case
                when to_event_ts is not null
                    then datediff('second', from_event_ts, to_event_ts) / 86400.0
            end
        ) as median_days_in_stage
    from eligible
    group by 1, 2, 3, 4, 5, 6
),

complete as (
    select
        expected_grain.*,
        coalesce(observed.eligible_contacts, 0) as eligible_contacts,
        coalesce(observed.converted_contacts, 0) as converted_contacts,
        observed.converted_contacts::double
            / nullif(observed.eligible_contacts, 0) as conversion_rate,
        observed.median_days_in_stage
    from expected_grain
    left join observed using (
        week_start,
        channel,
        lane,
        from_stage,
        from_stage_order,
        to_stage
    )
),

rolling as (
    select
        *,
        sum(eligible_contacts) over trailing_window as trailing_4_week_eligible_contacts,
        sum(converted_contacts) over trailing_window::double
            / nullif(sum(eligible_contacts) over trailing_window, 0) as trailing_4_week_conversion_rate
    from complete
    window trailing_window as (
        partition by channel, lane, from_stage_order
        order by week_start
        rows between 3 preceding and current row
    )
),

ranked as (
    select
        *,
        row_number() over (
            partition by channel, lane, week_start
            order by
                case when trailing_4_week_eligible_contacts > 0 then 0 else 1 end,
                trailing_4_week_conversion_rate,
                from_stage_order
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
    trailing_4_week_eligible_contacts > 0
        and bottleneck_rank = 1 as is_trailing_4_week_bottleneck
from ranked
