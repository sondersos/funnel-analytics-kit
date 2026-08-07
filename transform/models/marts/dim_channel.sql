with channels as (
    select distinct channel, lane
    from {{ ref('int_funnel_events') }}
),

descriptions as (
    select *
    from (
        values
            ('organic_content', 'content_dm', 'Synthetic organic content discovery and follow-up'),
            ('direct_message', 'content_dm', 'Synthetic direct-message outreach'),
            ('services_marketplace', 'marketplace', 'Synthetic services marketplace proposals')
    ) as definitions(channel, lane, description)
)

select
    md5(channels.channel || '|' || channels.lane) as channel_key,
    channels.channel,
    channels.lane,
    descriptions.description
from channels
left join descriptions using (channel, lane)
