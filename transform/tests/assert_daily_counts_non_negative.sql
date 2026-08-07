select *
from {{ ref('fct_funnel_daily') }}
where
    event_count < 0
    or contact_count < 0
    or won_event_count < 0
    or contact_count > event_count
