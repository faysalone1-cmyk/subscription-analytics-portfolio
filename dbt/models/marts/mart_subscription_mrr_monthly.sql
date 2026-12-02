{{ config(materialized='table') }}

with plan_prices as (

    select
        plan_version_id,
        price_eur,
        billing_interval,
        case
            when billing_interval = 'year' then safe_divide(price_eur, 12)
            else price_eur
        end as monthlyized_price_eur
    from {{ ref('dim_plan_versions') }}

),

monthly_ending as (

    select
        snapshot_month,
        count(*) as subscription_count,
        countif(is_mrr_eligible) as active_subscription_count,
        sum(mrr_eur) as ending_mrr_eur
    from {{ ref('fct_subscription_mrr_monthly') }}
    group by snapshot_month

),

lifecycle_movements as (

    select
        date_trunc(events.event_date, month) as snapshot_month,
        sum(
            if(
                events.event_type = 'trial_converted'
                    and events.from_status = 'trialing'
                    and events.to_status = 'active',
                to_plan.monthlyized_price_eur,
                0
            )
        ) as new_mrr_eur,
        sum(
            if(
                events.event_type = 'plan_changed'
                    and events.from_status = 'active'
                    and events.to_status = 'active',
                greatest(
                    to_plan.monthlyized_price_eur
                        - from_plan.monthlyized_price_eur,
                    0
                ),
                0
            )
        ) as expansion_mrr_eur,
        sum(
            if(
                events.event_type = 'plan_changed'
                    and events.from_status = 'active'
                    and events.to_status = 'active',
                greatest(
                    from_plan.monthlyized_price_eur
                        - to_plan.monthlyized_price_eur,
                    0
                ),
                0
            )
        ) as contraction_mrr_eur,
        sum(
            case
                when events.from_status = 'active'
                    and events.to_status = 'past_due'
                    then -from_plan.monthlyized_price_eur
                when events.from_status = 'past_due'
                    and events.to_status = 'active'
                    then to_plan.monthlyized_price_eur
                else 0
            end
        ) as payment_status_mrr_change_eur,
        sum(
            if(
                events.from_status = 'active'
                    and events.to_status = 'canceled',
                from_plan.monthlyized_price_eur,
                0
            )
        ) as churned_mrr_eur
    from {{ ref('fct_subscription_events') }} as events
    left join plan_prices as from_plan
        on events.from_plan_version_id = from_plan.plan_version_id
    left join plan_prices as to_plan
        on events.to_plan_version_id = to_plan.plan_version_id
    group by snapshot_month

),

monthly_components as (

    select
        monthly_ending.snapshot_month,
        monthly_ending.subscription_count,
        monthly_ending.active_subscription_count,
        monthly_ending.ending_mrr_eur,
        coalesce(lifecycle_movements.new_mrr_eur, 0) as new_mrr_eur,
        coalesce(lifecycle_movements.expansion_mrr_eur, 0) as expansion_mrr_eur,
        coalesce(lifecycle_movements.contraction_mrr_eur, 0) as contraction_mrr_eur,
        coalesce(
            lifecycle_movements.payment_status_mrr_change_eur,
            0
        ) as payment_status_mrr_change_eur,
        coalesce(lifecycle_movements.churned_mrr_eur, 0) as churned_mrr_eur
    from monthly_ending
    left join lifecycle_movements
        using (snapshot_month)

),

with_beginning_mrr as (

    select
        *,
        coalesce(
            lag(ending_mrr_eur) over (order by snapshot_month),
            0
        ) as beginning_mrr_eur
    from monthly_components

),

bridge as (

    select
        *,
        beginning_mrr_eur
            + new_mrr_eur
            + expansion_mrr_eur
            + payment_status_mrr_change_eur
            - contraction_mrr_eur
            - churned_mrr_eur as bridge_ending_mrr_eur
    from with_beginning_mrr

)

select
    snapshot_month,
    last_day(snapshot_month, month) as snapshot_date,
    subscription_count,
    active_subscription_count,
    beginning_mrr_eur,
    new_mrr_eur,
    expansion_mrr_eur,
    payment_status_mrr_change_eur,
    contraction_mrr_eur,
    churned_mrr_eur,
    ending_mrr_eur,
    ending_mrr_eur * 12 as arr_eur,
    bridge_ending_mrr_eur,
    ending_mrr_eur - bridge_ending_mrr_eur as mrr_bridge_difference_eur
from bridge
