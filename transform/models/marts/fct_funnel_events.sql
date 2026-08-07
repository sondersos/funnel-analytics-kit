with sequenced as (
    select
        *,
        lead(stage) over journey as next_stage,
        lead(stage_order) over journey as next_stage_order,
        lead(event_ts) over journey as next_event_ts
    from {{ ref('int_funnel_events') }}
    window journey as (
        partition by contact_hash, channel, lane
        order by stage_order, event_ts, event_id
    )
)

select
    event_id,
    contact_hash,
    md5(channel || '|' || lane) as channel_key,
    cast(strftime(cast(event_ts as date), '%Y%m%d') as integer) as date_key,
    channel,
    lane,
    stage,
    stage_order,
    event_ts,
    cast(event_ts as date) as event_date,
    source_detail,
    terminal_state,
    next_stage,
    next_stage_order,
    next_event_ts,
    case
        when next_stage_order = stage_order + 1
            then datediff('second', event_ts, next_event_ts) / 86400.0
        else null
    end as days_in_stage,
    stage in ('Client Signed', 'Hired') as is_terminal_event
from sequenced
