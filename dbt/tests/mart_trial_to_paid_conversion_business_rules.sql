-- Zero rows means every eligible trial obeys the approved window and the
-- published cohort rate matches subscription-level trial and conversion rows.

with trials as (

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
    from {{ ref('fct_subscriptions') }} as subscriptions
    left join {{ ref('dim_customers') }} as customers
        on subscriptions.customer_id = customers.customer_id
    where subscriptions.trial_started_at is not null
        and subscriptions.trial_started_at
            < timestamp('2026-07-01 00:00:00+00')

),

conversion_events as (

    select
        subscription_id,
        min(event_at) as first_conversion_event_at
    from {{ ref('fct_subscription_events') }}
    where event_type = 'trial_converted'
        and from_status = 'trialing'
        and to_status = 'active'
    group by subscription_id

),

expected as (

    select
        trial_start_month,
        acquisition_channel,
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
    from trials
    left join conversion_events as events
        using (subscription_id)
    where is_mature
    group by trial_start_month, acquisition_channel

),

failures as (

    select 'cohort_aggregate_mismatch' as failure_type
    from expected
    full outer join {{ ref('mart_trial_to_paid_conversion') }} as actual
        using (trial_start_month, acquisition_channel)
    where expected.trial_start_month is null
        or actual.trial_start_month is null
        or actual.eligible_trial_count is distinct from expected.eligible_trial_count
        or actual.converted_trial_count is distinct from expected.converted_trial_count
        or actual.trial_to_paid_conversion_rate is distinct from expected.conversion_rate

    union all

    select 'invalid_mart_values' as failure_type
    from {{ ref('mart_trial_to_paid_conversion') }}
    where converted_trial_count > eligible_trial_count
        or trial_to_paid_conversion_rate < 0
        or trial_to_paid_conversion_rate > 1

    union all

    select 'duplicate_month_channel_key' as failure_type
    from {{ ref('mart_trial_to_paid_conversion') }}
    group by trial_start_month, acquisition_channel
    having count(*) > 1

    union all

    select 'paid_start_event_timestamp_mismatch' as failure_type
    from trials
    left join conversion_events as events
        using (subscription_id)
    where paid_started_at is distinct from first_conversion_event_at

)

select *
from failures
