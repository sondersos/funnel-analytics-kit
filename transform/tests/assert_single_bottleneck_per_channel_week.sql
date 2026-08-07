select
    channel,
    lane,
    week_start
from {{ ref('fct_channel_conversion') }}
group by 1, 2, 3
having sum(case when is_trailing_4_week_bottleneck then 1 else 0 end) != 1
