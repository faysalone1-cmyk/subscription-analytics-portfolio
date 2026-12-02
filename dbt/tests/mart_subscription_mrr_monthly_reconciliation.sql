-- Zero rows means the aggregate mart matches the subscription snapshots,
-- reconciles month-over-month, and has a zero-residual MRR bridge.

with snapshot_totals as (

    select
        snapshot_month,
        count(*) as subscription_count,
        countif(is_mrr_eligible) as active_subscription_count,
        sum(mrr_eur) as ending_mrr_eur
    from {{ ref('fct_subscription_mrr_monthly') }}
    group by snapshot_month

),

snapshot_reconciliation_failures as (

    select
        'snapshot_aggregate_mismatch' as failure_type,
        mart.snapshot_month
    from {{ ref('mart_subscription_mrr_monthly') }} as mart
    full outer join snapshot_totals as snapshots
        using (snapshot_month)
    where
        mart.snapshot_month is null
        or snapshots.snapshot_month is null
        or mart.subscription_count is distinct from snapshots.subscription_count
        or mart.active_subscription_count
            is distinct from snapshots.active_subscription_count
        or mart.ending_mrr_eur is distinct from snapshots.ending_mrr_eur

),

plan_prices as (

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

expected_movements as (

    select
        date_trunc(events.event_date, month) as snapshot_month,
        sum(if(
            events.event_type = 'trial_converted'
                and events.from_status = 'trialing'
                and events.to_status = 'active',
            to_plan.monthlyized_price_eur,
            0
        )) as new_mrr_eur,
        sum(if(
            events.event_type = 'plan_changed'
                and events.from_status = 'active'
                and events.to_status = 'active',
            greatest(
                to_plan.monthlyized_price_eur
                    - from_plan.monthlyized_price_eur,
                0
            ),
            0
        )) as expansion_mrr_eur,
        sum(if(
            events.event_type = 'plan_changed'
                and events.from_status = 'active'
                and events.to_status = 'active',
            greatest(
                from_plan.monthlyized_price_eur
                    - to_plan.monthlyized_price_eur,
                0
            ),
            0
        )) as contraction_mrr_eur,
        sum(case
            when events.from_status = 'active'
                and events.to_status = 'past_due'
                then -from_plan.monthlyized_price_eur
            when events.from_status = 'past_due'
                and events.to_status = 'active'
                then to_plan.monthlyized_price_eur
            else 0
        end) as payment_status_mrr_change_eur,
        sum(if(
            events.from_status = 'active'
                and events.to_status = 'canceled',
            from_plan.monthlyized_price_eur,
            0
        )) as churned_mrr_eur
    from {{ ref('fct_subscription_events') }} as events
    left join plan_prices as from_plan
        on events.from_plan_version_id = from_plan.plan_version_id
    left join plan_prices as to_plan
        on events.to_plan_version_id = to_plan.plan_version_id
    group by snapshot_month

),

movement_component_failures as (

    select
        'movement_component_mismatch' as failure_type,
        mart.snapshot_month
    from {{ ref('mart_subscription_mrr_monthly') }} as mart
    full outer join expected_movements as expected
        using (snapshot_month)
    where
        mart.snapshot_month is null
        or expected.snapshot_month is null
        or mart.new_mrr_eur is distinct from coalesce(expected.new_mrr_eur, 0)
        or mart.expansion_mrr_eur
            is distinct from coalesce(expected.expansion_mrr_eur, 0)
        or mart.contraction_mrr_eur
            is distinct from coalesce(expected.contraction_mrr_eur, 0)
        or mart.payment_status_mrr_change_eur
            is distinct from coalesce(expected.payment_status_mrr_change_eur, 0)
        or mart.churned_mrr_eur is distinct from coalesce(expected.churned_mrr_eur, 0)

),

bridge_failures as (

    select
        'mrr_bridge_or_arr_mismatch' as failure_type,
        snapshot_month
    from {{ ref('mart_subscription_mrr_monthly') }}
    where
        arr_eur is distinct from ending_mrr_eur * 12
        or bridge_ending_mrr_eur is distinct from (
            beginning_mrr_eur
            + new_mrr_eur
            + expansion_mrr_eur
            + payment_status_mrr_change_eur
            - contraction_mrr_eur
            - churned_mrr_eur
        )
        or mrr_bridge_difference_eur != 0

),

opening_balance_failures as (

    select
        'opening_balance_mismatch' as failure_type,
        snapshot_month
    from (
        select
            snapshot_month,
            beginning_mrr_eur,
            coalesce(
                lag(ending_mrr_eur) over (order by snapshot_month),
                0
            ) as expected_beginning_mrr_eur
        from {{ ref('mart_subscription_mrr_monthly') }}
    )
    where beginning_mrr_eur is distinct from expected_beginning_mrr_eur

)

select * from snapshot_reconciliation_failures
union all
select * from movement_component_failures
union all
select * from bridge_failures
union all
select * from opening_balance_failures
