with ordered as (
    select
        *,
        lag(event_ts) over (
            partition by contact_hash, channel, lane
            order by stage_order
        ) as prior_event_ts
    from {{ ref('fct_funnel_events') }}
)

select *
from ordered
where event_ts < prior_event_ts
