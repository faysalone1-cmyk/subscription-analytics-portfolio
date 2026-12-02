-- Zero rows means channel totals reproduce the portfolio-wide MRR bridge.

with monthly_channel_totals as (

    select
        snapshot_month,
        sum(subscription_count) as subscription_count,
        sum(active_subscription_count) as active_subscription_count,
        sum(beginning_mrr_eur) as beginning_mrr_eur,
        sum(new_mrr_eur) as new_mrr_eur,
        sum(expansion_mrr_eur) as expansion_mrr_eur,
        sum(payment_status_mrr_change_eur) as payment_status_mrr_change_eur,
        sum(contraction_mrr_eur) as contraction_mrr_eur,
        sum(churned_mrr_eur) as churned_mrr_eur,
        sum(ending_mrr_eur) as ending_mrr_eur,
        sum(arr_eur) as arr_eur
    from {{ ref('mart_subscription_mrr_by_channel') }}
    group by snapshot_month

),

bridge_mismatches as (

    select portfolio.snapshot_month
    from {{ ref('mart_subscription_mrr_monthly') }} as portfolio
    full outer join monthly_channel_totals as channels
        using (snapshot_month)
    where portfolio.snapshot_month is null
        or channels.snapshot_month is null
        or portfolio.subscription_count is distinct from channels.subscription_count
        or portfolio.active_subscription_count
            is distinct from channels.active_subscription_count
        or portfolio.beginning_mrr_eur is distinct from channels.beginning_mrr_eur
        or portfolio.new_mrr_eur is distinct from channels.new_mrr_eur
        or portfolio.expansion_mrr_eur is distinct from channels.expansion_mrr_eur
        or portfolio.payment_status_mrr_change_eur
            is distinct from channels.payment_status_mrr_change_eur
        or portfolio.contraction_mrr_eur is distinct from channels.contraction_mrr_eur
        or portfolio.churned_mrr_eur is distinct from channels.churned_mrr_eur
        or portfolio.ending_mrr_eur is distinct from channels.ending_mrr_eur
        or portfolio.arr_eur is distinct from channels.arr_eur

),

invalid_channel_bridges as (

    select snapshot_month, acquisition_channel
    from {{ ref('mart_subscription_mrr_by_channel') }}
    where abs(mrr_bridge_difference_eur) > 0.000001
        or arr_eur is distinct from ending_mrr_eur * 12
        or active_subscription_count > subscription_count

),

duplicate_keys as (

    select snapshot_month, acquisition_channel
    from {{ ref('mart_subscription_mrr_by_channel') }}
    group by snapshot_month, acquisition_channel
    having count(*) > 1

)

select 'portfolio_bridge_mismatch' as failure_type, snapshot_month
from bridge_mismatches
union all
select 'invalid_channel_bridge' as failure_type, snapshot_month
from invalid_channel_bridges
union all
select 'duplicate_month_channel_key' as failure_type, snapshot_month
from duplicate_keys
