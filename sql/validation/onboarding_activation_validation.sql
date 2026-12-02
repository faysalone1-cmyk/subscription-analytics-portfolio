-- Independent customer-grain activation reconciliation for the proposed
-- seven-day onboarding completion window.
with first_start as (
    select
        customer_id,
        product_event_id,
        occurred_at,
        date_trunc(date(occurred_at), month) as onboarding_start_month,
        platform
    from `skillspring-analytics.skillspring_analytics.fct_product_events`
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
            completions.customer_id is not null
            and completions.occurred_at > starts.occurred_at
            and completions.occurred_at
                <= timestamp_add(starts.occurred_at, interval 7 day)
            and completions.occurred_at < timestamp('2026-07-01 00:00:00+00'),
            1,
            0
        )) as is_activated
    from first_start as starts
    left join `skillspring-analytics.skillspring_analytics.fct_product_events`
        as completions
        on starts.customer_id = completions.customer_id
        and completions.event_name = 'onboarding_completed'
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
checks as (
    select
        'customer_counts_and_rate_match' as check_name,
        countif(
            expected.onboarding_start_month is null
            or actual.onboarding_start_month is null
            or expected.eligible_count
                is distinct from actual.eligible_onboarding_customer_count
            or expected.activated_count
                is distinct from actual.activated_customer_count
            or expected.activation_rate
                is distinct from actual.onboarding_completion_rate_7d
        ) as violation_count
    from expected
    full outer join `skillspring-analytics.skillspring_analytics.mart_onboarding_activation`
        as actual
        using (onboarding_start_month, platform)

    union all

    select
        'rate_and_count_bounds' as check_name,
        countif(
            onboarding_start_month is null
            or platform is null
            or eligible_onboarding_customer_count <= 0
            or activated_customer_count > eligible_onboarding_customer_count
            or onboarding_completion_rate_7d < 0
            or onboarding_completion_rate_7d > 1
        ) as violation_count
    from `skillspring-analytics.skillspring_analytics.mart_onboarding_activation`
)
select *, violation_count = 0 as passed
from checks
order by check_name
