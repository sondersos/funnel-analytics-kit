select *
from {{ ref('mart_weekly_leading_lagging') }}
where
    cac_proxy_hours < 0
    or (clients_signed_count = 0 and cac_proxy_hours is not null)
    or (clients_signed_count > 0 and cac_proxy_hours is null)
    or (
        clients_signed_count > 0
        and abs(cac_proxy_hours - activity_hours / clients_signed_count) > 0.000000001
    )
