{{ config(materialized='table') }}

-- Working definition: customer activates when their first onboarding
-- completion follows their first onboarding start within seven elapsed days.
with first_onboarding_start as (
    select
        customer_id,
        product_event_id as onboarding_start_event_id,
        occurred_at as onboarding_started_at,
        date_trunc(date(occurred_at), month) as onboarding_start_month,
        platform
    from {{ ref('fct_product_events') }}
    where event_name = 'onboarding_started'
    qualify row_number() over (
        partition by customer_id
        order by occurred_at, product_event_id
    ) = 1
),
eligible_starts as (
    select *
    from first_onboarding_start
    where timestamp_add(onboarding_started_at, interval 7 day)
        <= timestamp('2026-07-01 00:00:00+00')
),
first_valid_completion as (
    select
        starts.customer_id,
        min(events.occurred_at) as first_onboarding_completed_at
    from eligible_starts as starts
    inner join {{ ref('fct_product_events') }} as events
        on starts.customer_id = events.customer_id
        and events.event_name = 'onboarding_completed'
        and events.occurred_at > starts.onboarding_started_at
        and events.occurred_at
            <= timestamp_add(starts.onboarding_started_at, interval 7 day)
        and events.occurred_at < timestamp('2026-07-01 00:00:00+00')
    group by starts.customer_id
),
monthly_activation as (
    select
        starts.onboarding_start_month,
        starts.platform,
        count(*) as eligible_onboarding_customer_count,
        countif(completions.customer_id is not null)
            as activated_customer_count,
        safe_divide(
            countif(completions.customer_id is not null), count(*)
        ) as onboarding_completion_rate_7d
    from eligible_starts as starts
    left join first_valid_completion as completions using (customer_id)
    group by starts.onboarding_start_month, starts.platform
)
select *
from monthly_activation
