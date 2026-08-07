select *
from {{ ref('mart_cohort_conversion') }}
where
    cumulative_conversion_rate < 0
    or cumulative_conversion_rate > 1
    or reached_contacts > cohort_size
    or cohort_size <= 0
    or abs(cumulative_conversion_rate - reached_contacts::double / cohort_size) > 0.000000001
