with content_events as (
    select
        touch_id as source_id,
        contact_hash,
        channel,
        'content_dm' as lane,
        stages.stage,
        stages.stage_order,
        stages.event_ts,
        'content_performance:' || touch_id as source_detail,
        cast(null as varchar) as source_outcome
    from {{ ref('stg_content') }}
    cross join lateral (
        values
            ('Impression', 1, impression_at),
            ('Profile View', 2, profile_view_at),
            ('Engagement', 3, engagement_at)
    ) as stages(stage, stage_order, event_ts)
    where stages.event_ts is not null
),

outreach_events as (
    select
        activity_id as source_id,
        contact_hash,
        channel,
        'content_dm' as lane,
        stages.stage,
        stages.stage_order,
        stages.event_ts,
        'outreach_activity:' || activity_id as source_detail,
        outcome as source_outcome
    from {{ ref('stg_outreach') }}
    cross join lateral (
        values
            ('Impression', 1, outreach_sent_at),
            ('Profile View', 2, profile_view_at),
            ('Engagement', 3, engagement_at),
            ('Conversation Started', 4, conversation_started_at),
            ('Qualified Lead', 5, qualified_at),
            ('Proposal Sent', 8, proposal_sent_at)
    ) as stages(stage, stage_order, event_ts)
    where stages.event_ts is not null
),

call_events as (
    select
        call_id as source_id,
        contact_hash,
        channel,
        'content_dm' as lane,
        stages.stage,
        stages.stage_order,
        stages.event_ts,
        'calls:' || call_id as source_detail,
        cast(null as varchar) as source_outcome
    from {{ ref('stg_calls') }}
    cross join lateral (
        values
            ('Call Booked', 6, booked_at),
            ('Call Held', 7, held_at)
    ) as stages(stage, stage_order, event_ts)
    where stages.event_ts is not null
),

revenue_events as (
    select
        revenue_id as source_id,
        contact_hash,
        channel,
        'content_dm' as lane,
        'Client Signed' as stage,
        9 as stage_order,
        signed_at as event_ts,
        'revenue:' || revenue_id as source_detail,
        'won' as source_outcome
    from {{ ref('stg_revenue') }}
    where
        status = 'signed'
        and channel in ('organic_content', 'direct_message')
),

marketplace_events as (
    select
        proposal_id as source_id,
        contact_hash,
        channel,
        'marketplace' as lane,
        stages.stage,
        stages.stage_order,
        stages.event_ts,
        'marketplace_proposals:' || proposal_id as source_detail,
        outcome as source_outcome
    from {{ ref('stg_proposals') }}
    cross join lateral (
        values
            ('Proposal Sent', 1, proposal_sent_at),
            ('Reply', 2, replied_at),
            ('Interview', 3, interview_at),
            ('Hired', 4, hired_at)
    ) as stages(stage, stage_order, event_ts)
    where stages.event_ts is not null
),

unioned as (
    select * from content_events
    union all
    select * from outreach_events
    union all
    select * from call_events
    union all
    select * from revenue_events
    union all
    select * from marketplace_events
),

deduplicated as (
    select * exclude (duplicate_rank)
    from (
        select
            *,
            row_number() over (
                partition by contact_hash, channel, lane, stage
                order by event_ts, source_detail
            ) as duplicate_rank
        from unioned
    ) ranked
    where duplicate_rank = 1
),

contact_state as (
    select
        contact_hash,
        channel,
        lane,
        case
            when max(case when source_outcome = 'won' then 1 else 0 end) = 1 then 'won'
            when max(case when source_outcome = 'lost' then 1 else 0 end) = 1 then 'lost'
            else 'open'
        end as terminal_state
    from deduplicated
    group by 1, 2, 3
)

select
    md5(
        concat_ws(
            '|',
            events.contact_hash,
            events.channel,
            events.lane,
            events.stage,
            cast(events.event_ts as varchar)
        )
    ) as event_id,
    events.contact_hash,
    events.channel,
    events.lane,
    events.stage,
    events.stage_order,
    events.event_ts,
    events.source_detail,
    states.terminal_state
from deduplicated events
inner join contact_state states using (contact_hash, channel, lane)
