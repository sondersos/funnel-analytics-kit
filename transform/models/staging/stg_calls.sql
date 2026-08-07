select
    cast(call_id as varchar) as call_id,
    cast(contact_hash as varchar) as contact_hash,
    cast(channel as varchar) as channel,
    cast(booked_at as timestamp) as booked_at,
    cast(held_at as timestamp) as held_at,
    cast(duration_minutes as integer) as duration_minutes,
    cast(hours_spent as double) as hours_spent,
    cast(outcome as varchar) as outcome
from {{ source('raw', 'calls') }}
