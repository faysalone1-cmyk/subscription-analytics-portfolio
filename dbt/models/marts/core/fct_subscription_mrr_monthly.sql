{{ config(materialized='table') }}

with events as (

    select
        subscription_event_id,
        subscription_id,
        customer_id,
        event_sequence,
        event_at,
        event_date,
        to_status,
        to_plan_version_id
    from {{ ref('fct_subscription_events') }}

),

subscription_starts as (

    select
        subscription_id,
        customer_id,
        min(event_date) as first_event_date
    from events
    group by subscription_id, customer_id

),

reporting_months as (

    select snapshot_month
    from unnest(
        generate_date_array(
            date_trunc((select min(event_date) from events), month),
            date_trunc((select max(event_date) from events), month),
            interval 1 month
        )
    ) as snapshot_month

),

subscription_months as (

    select
        starts.subscription_id,
        starts.customer_id,
        months.snapshot_month
    from subscription_starts as starts
    cross join reporting_months as months
    where months.snapshot_month >= date_trunc(starts.first_event_date, month)

),

latest_monthly_state as (

    select
        subscription_months.snapshot_month,
        subscription_months.subscription_id,
        subscription_months.customer_id,
        events.subscription_event_id as last_subscription_event_id,
        events.event_at as last_lifecycle_event_at,
        events.to_status as subscription_status,
        events.to_plan_version_id as plan_version_id
    from subscription_months
    inner join events
        on subscription_months.subscription_id = events.subscription_id
        and events.event_date < date_add(
            subscription_months.snapshot_month,
            interval 1 month
        )
    qualify row_number() over (
        partition by
            subscription_months.subscription_id,
            subscription_months.snapshot_month
        order by events.event_at desc, events.event_sequence desc
    ) = 1

),

priced_states as (

    select
        latest_monthly_state.*,
        plan_versions.billing_interval,
        plan_versions.price_eur
    from latest_monthly_state
    inner join {{ ref('dim_plan_versions') }} as plan_versions
        on latest_monthly_state.plan_version_id = plan_versions.plan_version_id

)

select
    snapshot_month,
    last_day(snapshot_month, month) as snapshot_date,
    subscription_id,
    customer_id,
    last_subscription_event_id,
    last_lifecycle_event_at,
    subscription_status,
    plan_version_id,
    billing_interval,
    price_eur,
    subscription_status = 'active' as is_mrr_eligible,
    case
        when subscription_status != 'active' then cast(0 as numeric)
        when billing_interval = 'year' then safe_divide(price_eur, 12)
        else price_eur
    end as mrr_eur
from priced_states
