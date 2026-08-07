select
    cast(activity_id as varchar) as activity_id,
    cast(contact_hash as varchar) as contact_hash,
    cast(channel as varchar) as channel,
    cast(outreach_sent_at as timestamp) as outreach_sent_at,
    cast(profile_view_at as timestamp) as profile_view_at,
    cast(engagement_at as timestamp) as engagement_at,
    cast(conversation_started_at as timestamp) as conversation_started_at,
    cast(qualified_at as timestamp) as qualified_at,
    cast(proposal_sent_at as timestamp) as proposal_sent_at,
    cast(hours_spent as double) as hours_spent,
    cast(outcome as varchar) as outcome
from {{ source('raw', 'outreach_activity') }}
