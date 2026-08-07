with expected as (
    select
        channel,
        lane,
        week_start,
        count(*) filter (where trailing_4_week_conversion_rate is not null) as eligible_transitions,
        min(trailing_4_week_conversion_rate) as minimum_rate,
        sum(case when is_trailing_4_week_bottleneck then 1 else 0 end) as flagged_transitions,
        min(
            case
                when is_trailing_4_week_bottleneck then trailing_4_week_conversion_rate
            end
        ) as flagged_rate
    from {{ ref('fct_channel_conversion') }}
    group by 1, 2, 3
)

select *
from expected
where
    (eligible_transitions = 0 and flagged_transitions != 0)
    or (eligible_transitions > 0 and flagged_transitions != 1)
    or (eligible_transitions > 0 and abs(flagged_rate - minimum_rate) > 0.000000001)
