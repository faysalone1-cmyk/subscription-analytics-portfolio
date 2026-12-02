{{ config(materialized='table') }}

-- Customer cohort uses each customer's first paid start, so customers with
-- multiple subscriptions cannot appear in more than one paid-start cohort.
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
mature_paid_starts as (
    select *
    from first_paid_start
    where timestamp_add(paid_started_at, interval 90 day)
        <= timestamp('2026-07-01 00:00:00+00')
),
retained_customers as (
    select distinct paid_starts.customer_id
    from mature_paid_starts as paid_starts
    inner join {{ ref('fct_product_events') }} as events
        on paid_starts.customer_id = events.customer_id
        and events.event_name in ('lesson_started', 'lesson_completed')
        and events.occurred_at > timestamp_add(paid_starts.paid_started_at, interval 60 day)
        and events.occurred_at <= timestamp_add(paid_starts.paid_started_at, interval 90 day)
        and events.occurred_at < timestamp('2026-07-01 00:00:00+00')
),
cohort_retention as (
    select
        paid_starts.paid_start_month,
        paid_starts.acquisition_channel,
        count(*) as eligible_paid_start_customer_count,
        countif(retained.customer_id is not null) as retained_customer_count,
        safe_divide(
            countif(retained.customer_id is not null), count(*)
        ) as retained_customer_rate_90d
    from mature_paid_starts as paid_starts
    left join retained_customers as retained using (customer_id)
    group by paid_start_month, acquisition_channel
)
select *
from cohort_retention
