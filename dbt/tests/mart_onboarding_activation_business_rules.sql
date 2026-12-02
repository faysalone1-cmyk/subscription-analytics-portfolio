-- Zero rows means the customer-level activation mart matches independently
-- paired first-start/first-completion events and its key/rate rules hold.
with first_start as (
    select
        customer_id,
        product_event_id,
        occurred_at,
        date_trunc(date(occurred_at), month) as onboarding_start_month,
        platform
    from {{ ref('fct_product_events') }}
    where event_name = 'onboarding_started'
    qualify row_number() over (
        partition by customer_id
        order by occurred_at, product_event_id
    ) = 1
),
customer_outcomes as (
    select
        starts.customer_id,
        starts.onboarding_start_month,
        starts.platform,
        max(if(
            events.customer_id is not null
            and events.occurred_at > starts.occurred_at
            and events.occurred_at
                <= timestamp_add(starts.occurred_at, interval 7 day)
            and events.occurred_at < timestamp('2026-07-01 00:00:00+00'),
            1,
            0
        )) as is_activated
    from first_start as starts
    left join {{ ref('fct_product_events') }} as events
        on starts.customer_id = events.customer_id
        and events.event_name = 'onboarding_completed'
    where timestamp_add(starts.occurred_at, interval 7 day)
        <= timestamp('2026-07-01 00:00:00+00')
    group by starts.customer_id, starts.onboarding_start_month, starts.platform
),
expected as (
    select
        onboarding_start_month,
        platform,
        count(*) as eligible_count,
        sum(is_activated) as activated_count,
        safe_divide(sum(is_activated), count(*)) as activation_rate
    from customer_outcomes
    group by onboarding_start_month, platform
),
failures as (
    select 'cohort_counts_and_rate_mismatch' as failure_type
    from expected
    full outer join {{ ref('mart_onboarding_activation') }} as actual
        using (onboarding_start_month, platform)
    where expected.onboarding_start_month is null
        or actual.onboarding_start_month is null
        or expected.eligible_count
            is distinct from actual.eligible_onboarding_customer_count
        or expected.activated_count
            is distinct from actual.activated_customer_count
        or expected.activation_rate
            is distinct from actual.onboarding_completion_rate_7d
    union all
    select 'invalid_counts_or_rate' as failure_type
    from {{ ref('mart_onboarding_activation') }}
    where activated_customer_count > eligible_onboarding_customer_count
        or onboarding_completion_rate_7d < 0
        or onboarding_completion_rate_7d > 1
    union all
    select 'duplicate_month_platform_key' as failure_type
    from {{ ref('mart_onboarding_activation') }}
    group by onboarding_start_month, platform
    having count(*) > 1
)
select *
from failures
