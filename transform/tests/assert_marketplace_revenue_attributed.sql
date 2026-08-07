with marketplace_wins as (
    select count(distinct contact_hash) as win_count
    from {{ ref('fct_funnel_events') }}
    where
        channel = 'services_marketplace'
        and stage = 'Hired'
),

marketplace_revenue as (
    select
        count(distinct contact_hash) as revenue_contact_count,
        sum(amount_usd) as signed_revenue
    from {{ ref('stg_revenue') }}
    where
        channel = 'services_marketplace'
        and status = 'signed'
),

marketplace_mart as (
    select sum(lagging_signed_revenue) as signed_revenue
    from {{ ref('mart_weekly_leading_lagging') }}
    where channel = 'services_marketplace'
)

select
    marketplace_wins.win_count,
    marketplace_revenue.revenue_contact_count,
    marketplace_revenue.signed_revenue as source_revenue,
    marketplace_mart.signed_revenue as mart_revenue
from marketplace_wins
cross join marketplace_revenue
cross join marketplace_mart
where
    marketplace_wins.win_count != marketplace_revenue.revenue_contact_count
    or marketplace_revenue.signed_revenue <= 0
    or abs(marketplace_revenue.signed_revenue - marketplace_mart.signed_revenue) > 0.001
