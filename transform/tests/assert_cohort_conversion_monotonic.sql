with compared as (
    select
        *,
        lag(cumulative_conversion_rate) over (
            partition by cohort_week, channel, lane, target_stage
            order by week_offset
        ) as previous_rate
    from {{ ref('mart_cohort_conversion') }}
)

select *
from compared
where cumulative_conversion_rate < previous_rate
