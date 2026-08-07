select *
from {{ ref('mart_weekly_leading_lagging') }}
where
    leading_indicator_total < 0
    or lagging_signed_revenue < 0
    or activity_hours < 0
