with compared as (
    select
        *,
        lag(cumulative_conversion_rate) over (
            partition by cohort_week, channel, lane, target_stage
            order by week_offset
        ) as previous_rate,
        lag(reached_contacts) over (
            partition by cohort_week, channel, lane, target_stage
            order by week_offset
        ) as previous_reached_contacts,
        min(cohort_size) over cohort_curve as minimum_cohort_size,
        max(cohort_size) over cohort_curve as maximum_cohort_size
    from {{ ref('mart_cohort_conversion') }}
    window cohort_curve as (
        partition by cohort_week, channel, lane, target_stage
    )
)

select *
from compared
where
    cumulative_conversion_rate < previous_rate
    or reached_contacts < previous_reached_contacts
    or minimum_cohort_size != maximum_cohort_size
