select
    cast(revenue_id as varchar) as revenue_id,
    cast(contact_hash as varchar) as contact_hash,
    cast(channel as varchar) as channel,
    cast(signed_at as timestamp) as signed_at,
    cast(amount_usd as double) as amount_usd,
    cast(status as varchar) as status
from {{ source('raw', 'revenue') }}
