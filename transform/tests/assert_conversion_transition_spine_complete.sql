with stage_map as (
    select *
    from (
        values
            ('content_dm', 1),
            ('content_dm', 2),
            ('content_dm', 3),
            ('content_dm', 4),
            ('content_dm', 5),
            ('content_dm', 6),
            ('content_dm', 7),
            ('content_dm', 8),
            ('content_dm', 9),
            ('marketplace', 1),
            ('marketplace', 2),
            ('marketplace', 3),
            ('marketplace', 4)
    ) as canonical_stages(lane, stage_order)
),

transition_counts as (
    select
        current_stage.lane,
        count(*) as transition_count
    from stage_map current_stage
    inner join stage_map next_stage
        on current_stage.lane = next_stage.lane
        and current_stage.stage_order + 1 = next_stage.stage_order
    group by 1
),

actual as (
    select
        week_start,
        channel,
        lane,
        count(*) as row_count,
        count(distinct from_stage_order) as distinct_transition_count
    from {{ ref('fct_channel_conversion') }}
    group by 1, 2, 3
)

select actual.*
from actual
inner join transition_counts using (lane)
where
    actual.row_count != transition_counts.transition_count
    or actual.distinct_transition_count != transition_counts.transition_count
