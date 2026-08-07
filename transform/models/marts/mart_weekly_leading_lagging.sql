with event_metrics as (
    select
        cast(date_trunc('week', event_ts) as date) as week_start,
        channel,
        lane,
        count(distinct case when stage_order = 1 then contact_hash end) as reach_count,
        count(distinct case when stage = 'Engagement' then contact_hash end) as engagement_count,
        count(distinct case when stage in ('Conversation Started', 'Reply') then contact_hash end) as reply_count,
        count(distinct case when stage = 'Call Booked' then contact_hash end) as calls_booked_count,
        count(distinct case when stage in ('Client Signed', 'Hired') then contact_hash end) as clients_signed_count
    from {{ ref('fct_funnel_events') }}
    group by 1, 2, 3
),

activity as (
    select cast(date_trunc('week', impression_at) as date) as week_start, channel, 'content_dm' as lane, hours_spent
    from {{ ref('stg_content') }}
    union all
    select cast(date_trunc('week', coalesce(outreach_sent_at, conversation_started_at)) as date), channel, 'content_dm', hours_spent
    from {{ ref('stg_outreach') }}
    union all
    select cast(date_trunc('week', proposal_sent_at) as date), channel, 'marketplace', hours_spent
    from {{ ref('stg_proposals') }}
    union all
    select cast(date_trunc('week', booked_at) as date), channel, 'content_dm', hours_spent
    from {{ ref('stg_calls') }}
),

weekly_hours as (
    select week_start, channel, lane, sum(hours_spent) as activity_hours
    from activity
    group by 1, 2, 3
),

weekly_revenue as (
    select
        cast(date_trunc('week', signed_at) as date) as week_start,
        channel,
        case
            when channel = 'services_marketplace' then 'marketplace'
            else 'content_dm'
        end as lane,
        sum(amount_usd) as signed_revenue
    from {{ ref('stg_revenue') }}
    group by 1, 2, 3
),

combined as (
    select
        coalesce(events.week_start, hours.week_start, revenue.week_start) as week_start,
        coalesce(events.channel, hours.channel, revenue.channel) as channel,
        coalesce(events.lane, hours.lane, revenue.lane) as lane,
        coalesce(events.reach_count, 0) as reach_count,
        coalesce(events.engagement_count, 0) as engagement_count,
        coalesce(events.reply_count, 0) as reply_count,
        coalesce(events.calls_booked_count, 0) as calls_booked_count,
        coalesce(events.clients_signed_count, 0) as clients_signed_count,
        coalesce(hours.activity_hours, 0) as activity_hours,
        coalesce(revenue.signed_revenue, 0) as signed_revenue
    from event_metrics events
    full outer join weekly_hours hours using (week_start, channel, lane)
    full outer join weekly_revenue revenue
        on coalesce(events.week_start, hours.week_start) = revenue.week_start
        and coalesce(events.channel, hours.channel) = revenue.channel
        and coalesce(events.lane, hours.lane) = revenue.lane
)

select
    md5(concat_ws('|', cast(week_start as varchar), channel, lane)) as weekly_metric_key,
    week_start,
    channel,
    lane,
    reach_count,
    engagement_count,
    reply_count,
    calls_booked_count,
    reach_count + engagement_count + calls_booked_count as leading_indicator_total,
    clients_signed_count,
    signed_revenue as lagging_signed_revenue,
    activity_hours,
    case
        when clients_signed_count > 0 then activity_hours / clients_signed_count
        else null
    end as cac_proxy_hours
from combined
