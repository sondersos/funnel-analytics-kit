with source_total as (
    select sum(amount_usd) as amount
    from {{ ref('stg_revenue') }}
    where status = 'signed'
),

mart_total as (
    select sum(lagging_signed_revenue) as amount
    from {{ ref('mart_weekly_leading_lagging') }}
)

select
    source_total.amount as source_amount,
    mart_total.amount as mart_amount
from source_total
cross join mart_total
where abs(source_total.amount - mart_total.amount) > 0.001
