select *
from {{ ref('fct_channel_conversion') }}
where
    conversion_rate < 0
    or conversion_rate > 1
    or converted_contacts > eligible_contacts
    or (
        eligible_contacts > 0
        and abs(conversion_rate - converted_contacts::double / eligible_contacts) > 0.000000001
    )
