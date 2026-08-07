select *
from {{ ref('fct_channel_conversion') }}
where
    eligible_contacts <= 0
    or converted_contacts < 0
    or converted_contacts > eligible_contacts
