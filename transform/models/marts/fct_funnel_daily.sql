select
    md5(
        concat_ws(
            '|',
            cast(event_date as varchar),
            channel,
            lane,
            stage
        )
    ) as daily_funnel_key,
    date_key,
    event_date,
    cast(date_trunc('week', event_date) as date) as week_start,
    channel_key,
    channel,
    lane,
    stage,
    stage_order,
    count(*) as event_count,
    count(distinct contact_hash) as contact_count,
    sum(case when terminal_state = 'won' then 1 else 0 end) as won_event_count
from {{ ref('fct_funnel_events') }}
group by 1, 2, 3, 4, 5, 6, 7, 8, 9
