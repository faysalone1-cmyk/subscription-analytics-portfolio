-- Independent subscription and lifecycle-event reconciliation for the
-- trial-to-paid cohort mart. All counts are at subscription-instance grain.

with trial_population as (

    select
        subscriptions.subscription_id,
        subscriptions.trial_started_at,
        subscriptions.paid_started_at,
        date_trunc(date(subscriptions.trial_started_at), month)
            as trial_start_month,
        coalesce(customers.acquisition_channel, 'unknown')
            as acquisition_channel,
        timestamp_add(subscriptions.trial_started_at, interval 14 day)
            <= timestamp('2026-07-01 00:00:00+00') as is_mature
    from `skillspring-analytics.skillspring_analytics.fct_subscriptions`
        as subscriptions
    left join `skillspring-analytics.skillspring_analytics.dim_customers`
        as customers
        on subscriptions.customer_id = customers.customer_id
    where subscriptions.trial_started_at is not null
        and subscriptions.trial_started_at
            < timestamp('2026-07-01 00:00:00+00')

),

first_trial_conversion_events as (

    select
        subscription_id,
        min(event_at) as first_conversion_event_at
    from `skillspring-analytics.skillspring_analytics.fct_subscription_events`
    where event_type = 'trial_converted'
        and from_status = 'trialing'
        and to_status = 'active'
    group by subscription_id

),

expected as (

    select
        trials.trial_start_month,
        trials.acquisition_channel,
        count(*) as eligible_trial_count,
        countif(
            events.first_conversion_event_at >= trials.trial_started_at
            and events.first_conversion_event_at
                <= timestamp_add(trials.trial_started_at, interval 14 day)
        ) as converted_trial_count,
        safe_divide(
            countif(
                events.first_conversion_event_at >= trials.trial_started_at
                and events.first_conversion_event_at
                    <= timestamp_add(trials.trial_started_at, interval 14 day)
            ),
            count(*)
        ) as conversion_rate
    from trial_population as trials
    left join first_trial_conversion_events as events
        using (subscription_id)
    where trials.is_mature
    group by trials.trial_start_month, trials.acquisition_channel

),

checks as (

    select
        'cohort_counts_and_rate_match_lifecycle_events' as check_name,
        countif(
            expected.trial_start_month is null
            or actual.trial_start_month is null
            or expected.eligible_trial_count
                is distinct from actual.eligible_trial_count
            or expected.converted_trial_count
                is distinct from actual.converted_trial_count
            or expected.conversion_rate
                is distinct from actual.trial_to_paid_conversion_rate
        ) as violation_count
    from expected
    full outer join `skillspring-analytics.skillspring_analytics.mart_trial_to_paid_conversion`
        as actual
        using (trial_start_month, acquisition_channel)

    union all

    select
        'paid_start_matches_first_trial_conversion_event' as check_name,
        countif(subscriptions.paid_started_at is distinct from events.first_conversion_event_at)
            as violation_count
    from `skillspring-analytics.skillspring_analytics.fct_subscriptions`
        as subscriptions
    left join first_trial_conversion_events as events
        using (subscription_id)
    where subscriptions.trial_started_at is not null

    union all

    select
        'mart_key_and_rate_bounds' as check_name,
        countif(trial_start_month is null or acquisition_channel is null)
            + countif(converted_trial_count > eligible_trial_count)
            + countif(trial_to_paid_conversion_rate < 0 or trial_to_paid_conversion_rate > 1)
            + (
                select count(*)
                from (
                    select trial_start_month, acquisition_channel
                    from `skillspring-analytics.skillspring_analytics.mart_trial_to_paid_conversion`
                    group by trial_start_month, acquisition_channel
                    having count(*) > 1
                ) as duplicate_keys
            )
            as violation_count
    from `skillspring-analytics.skillspring_analytics.mart_trial_to_paid_conversion`

)

select
    check_name,
    violation_count,
    violation_count = 0 as passed
from checks
order by check_name
