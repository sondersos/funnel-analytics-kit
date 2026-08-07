select
    cast(proposal_id as varchar) as proposal_id,
    cast(contact_hash as varchar) as contact_hash,
    cast(channel as varchar) as channel,
    cast(proposal_sent_at as timestamp) as proposal_sent_at,
    cast(replied_at as timestamp) as replied_at,
    cast(interview_at as timestamp) as interview_at,
    cast(hired_at as timestamp) as hired_at,
    cast(hours_spent as double) as hours_spent,
    cast(outcome as varchar) as outcome
from {{ source('raw', 'marketplace_proposals') }}
