select
    cast(touch_id as varchar) as touch_id,
    cast(contact_hash as varchar) as contact_hash,
    cast(channel as varchar) as channel,
    cast(content_asset as varchar) as content_asset,
    cast(impression_at as timestamp) as impression_at,
    cast(profile_view_at as timestamp) as profile_view_at,
    cast(engagement_at as timestamp) as engagement_at,
    cast(hours_spent as double) as hours_spent
from {{ source('raw', 'content_performance') }}
