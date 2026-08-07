select *
from {{ ref('fct_channel_conversion') }}
where
    conversion_rate < 0
    or conversion_rate > 1
    or converted_contacts > eligible_contacts
