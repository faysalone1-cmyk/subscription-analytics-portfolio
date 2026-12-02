-- Independent BigQuery reconciliation of the customer-level 90-day retention
-- mart. Customer cohorts use each customer's earliest observed paid start.
with first_paid_start as (
    select
        subscription.customer_id,
        subscription.subscription_id,
        subscription.paid_started_at,
        date_trunc(date(subscription.paid_started_at), month) as paid_start_month,
        coalesce(customer.acquisition_channel, 'unknown') as acquisition_channel
    from `skillspring-analytics.skillspring_analytics.fct_subscriptions` as subscription
    left join `skillspring-analytics.skillspring_analytics.dim_customers` as customer
        using (customer_id)
    where subscription.paid_started_at is not null
        and subscription.paid_started_at < timestamp('2026-07-01 00:00:00+00')
    qualify row_number() over (
        partition by subscription.customer_id
        order by subscription.paid_started_at, subscription.subscription_id
    ) = 1
),
customer_retention as (
    select
        paid_starts.customer_id,
        paid_starts.paid_start_month,
        paid_starts.acquisition_channel,
        max(if(events.customer_id is not null, 1, 0)) as is_retained
    from first_paid_start as paid_starts
    left join `skillspring-analytics.skillspring_analytics.fct_product_events` as events
        on paid_starts.customer_id = events.customer_id
        and events.event_name in ('lesson_started', 'lesson_completed')
        and events.occurred_at > timestamp_add(paid_starts.paid_started_at, interval 60 day)
        and events.occurred_at <= timestamp_add(paid_starts.paid_started_at, interval 90 day)
        and events.occurred_at < timestamp('2026-07-01 00:00:00+00')
    where timestamp_add(paid_starts.paid_started_at, interval 90 day)
        <= timestamp('2026-07-01 00:00:00+00')
    group by paid_starts.customer_id, paid_start_month, acquisition_channel
),
expected as (
    select
        paid_start_month,
        acquisition_channel,
        count(*) as eligible_customer_count,
        sum(is_retained) as retained_customer_count,
        safe_divide(sum(is_retained), count(*)) as retention_rate
    from customer_retention
    group by paid_start_month, acquisition_channel
),
checks as (
    select
        'cohort_counts_and_rate_match_distinct_customer_events' as check_name,
        countif(
            expected.paid_start_month is null
            or actual.paid_start_month is null
            or expected.eligible_customer_count
                is distinct from actual.eligible_paid_start_customer_count
            or expected.retained_customer_count
                is distinct from actual.retained_customer_count
            or expected.retention_rate
                is distinct from actual.retained_customer_rate_90d
        ) as violation_count
    from expected
    full outer join `skillspring-analytics.skillspring_analytics.mart_customer_retention_90d`
        as actual
        using (paid_start_month, acquisition_channel)

    union all

    select
        'mart_key_rate_and_count_bounds' as check_name,
        countif(
            paid_start_month is null
            or acquisition_channel is null
            or eligible_paid_start_customer_count <= 0
            or retained_customer_count < 0
            or retained_customer_count > eligible_paid_start_customer_count
            or retained_customer_rate_90d < 0
            or retained_customer_rate_90d > 1
        ) as violation_count
    from `skillspring-analytics.skillspring_analytics.mart_customer_retention_90d`
)
select *, violation_count = 0 as passed
from checks
order by check_name
