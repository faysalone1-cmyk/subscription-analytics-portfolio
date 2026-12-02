-- Zero rows means the governed customer cohorts reconcile to independently
-- counted, distinct retained customers and satisfy the rate and key rules.
with first_paid_start as (
    select
        subscription.customer_id,
        subscription.paid_started_at,
        date_trunc(date(subscription.paid_started_at), month) as paid_start_month,
        coalesce(customer.acquisition_channel, 'unknown') as acquisition_channel
    from {{ ref('fct_subscriptions') }} as subscription
    left join {{ ref('dim_customers') }} as customer using (customer_id)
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
    left join {{ ref('fct_product_events') }} as events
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
        count(*) as eligible_count,
        sum(is_retained) as retained_count,
        safe_divide(sum(is_retained), count(*)) as retention_rate
    from customer_retention
    group by paid_start_month, acquisition_channel
),
failures as (
    select 'cohort_aggregate_mismatch' as failure_type
    from expected
    full outer join {{ ref('mart_customer_retention_90d') }} as actual
        using (paid_start_month, acquisition_channel)
    where expected.paid_start_month is null
        or actual.paid_start_month is null
        or actual.eligible_paid_start_customer_count is distinct from expected.eligible_count
        or actual.retained_customer_count is distinct from expected.retained_count
        or actual.retained_customer_rate_90d is distinct from expected.retention_rate
    union all
    select 'invalid_rate_or_count' as failure_type
    from {{ ref('mart_customer_retention_90d') }}
    where retained_customer_count > eligible_paid_start_customer_count
        or retained_customer_rate_90d < 0
        or retained_customer_rate_90d > 1
    union all
    select 'duplicate_cohort_channel_key' as failure_type
    from {{ ref('mart_customer_retention_90d') }}
    group by paid_start_month, acquisition_channel
    having count(*) > 1
)
select *
from failures
