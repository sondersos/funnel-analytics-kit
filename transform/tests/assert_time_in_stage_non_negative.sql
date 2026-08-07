select *
from {{ ref('fct_funnel_events') }}
where days_in_stage < 0
