{{ config(materialized='table') }}

with trial_subscriptions as (

    select
        subscriptions.subscription_id,
        subscriptions.customer_id,
        subscriptions.trial_started_at,
        subscriptions.paid_started_at,
        date_trunc(date(subscriptions.trial_started_at), month)
            as trial_start_month,
        coalesce(customers.acquisition_channel, 'unknown')
            as acquisition_channel,
        timestamp_add(subscriptions.trial_started_at, interval 14 day)
            <= timestamp('2026-07-01 00:00:00+00') as is_mature
    from {{ ref('fct_subscriptions') }} as subscriptions
    left join {{ ref('dim_customers') }} as customers
        on subscriptions.customer_id = customers.customer_id
    where subscriptions.trial_started_at is not null
        and subscriptions.trial_started_at
            < timestamp('2026-07-01 00:00:00+00')

),

trial_conversion_events as (

    select
        subscription_id,
        min(event_at) as first_trial_conversion_at
    from {{ ref('fct_subscription_events') }}
    where event_type = 'trial_converted'
        and from_status = 'trialing'
        and to_status = 'active'
    group by subscription_id

),

eligible_trials as (

    select
        trials.*,
        events.first_trial_conversion_at,
        events.first_trial_conversion_at is not null
            and events.first_trial_conversion_at >= trials.trial_started_at
            and events.first_trial_conversion_at
                <= timestamp_add(trials.trial_started_at, interval 14 day)
            as converted_within_14_days
    from trial_subscriptions as trials
    left join trial_conversion_events as events
        using (subscription_id)
    where trials.is_mature

),

monthly_conversion as (

    select
        trial_start_month,
        acquisition_channel,
        count(*) as eligible_trial_count,
        countif(converted_within_14_days) as converted_trial_count,
        safe_divide(
            countif(converted_within_14_days),
            count(*)
        ) as trial_to_paid_conversion_rate
    from eligible_trials
    group by trial_start_month, acquisition_channel

)

select *
from monthly_conversion
