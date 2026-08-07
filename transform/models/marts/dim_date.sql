with bounds as (
    select
        min(cast(event_ts as date)) as minimum_date,
        max(cast(event_ts as date)) as maximum_date
    from {{ ref('int_funnel_events') }}
),

dates as (
    select cast(unnest(generate_series(minimum_date, maximum_date, interval '1 day')) as date) as date_day
    from bounds
)

select
    cast(strftime(date_day, '%Y%m%d') as integer) as date_key,
    date_day,
    cast(date_trunc('week', date_day) as date) as week_start,
    cast(date_trunc('month', date_day) as date) as month_start,
    cast(extract(isoyear from date_day) as integer) as iso_year,
    cast(extract(week from date_day) as integer) as iso_week,
    cast(extract(quarter from date_day) as integer) as quarter_number,
    cast(extract(month from date_day) as integer) as month_number,
    cast(extract(dayofweek from date_day) as integer) as day_of_week
from dates
