select *
from {{ ref('fct_channel_conversion') }}
where
    eligible_contacts < 0
    or converted_contacts < 0
    or converted_contacts > eligible_contacts
    or (eligible_contacts = 0 and converted_contacts != 0)
    or (eligible_contacts = 0 and conversion_rate is not null)
    or (eligible_contacts > 0 and conversion_rate is null)
