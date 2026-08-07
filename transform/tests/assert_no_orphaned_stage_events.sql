select current_event.*
from {{ ref('fct_funnel_events') }} as current_event
left join {{ ref('fct_funnel_events') }} as prior_event
    on
        current_event.contact_hash = prior_event.contact_hash
        and current_event.channel = prior_event.channel
        and current_event.lane = prior_event.lane
        and current_event.stage_order - 1 = prior_event.stage_order
where
    current_event.stage_order > 1
    and prior_event.event_id is null
