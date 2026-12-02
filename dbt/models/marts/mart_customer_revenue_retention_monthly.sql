{{ config(materialized='table') }}

-- Customer-month opening cohort. GRR caps each customer's end MRR at opening
-- MRR; NRR retains expansion. Past-due lapses are visible separately.
with customer_month as (
    select
        snapshot_month,
        customer_id,
        sum(if(subscription_status = 'active', mrr_eur, 0)) as active_mrr_eur,
        countif(subscription_status = 'past_due') > 0 as has_past_due_subscription,
        countif(subscription_status = 'canceled') > 0 as has_canceled_subscription
    from {{ ref('fct_subscription_mrr_monthly') }}
    group by snapshot_month, customer_id
), opening_customers as (
    select *
    from customer_month
    where active_mrr_eur > 0
), paired as (
    select
        date_add(opening.snapshot_month, interval 1 month) as reporting_month,
        opening.customer_id,
        opening.active_mrr_eur as opening_mrr_eur,
        coalesce(ending.active_mrr_eur, 0) as ending_active_mrr_eur,
        ending.customer_id is not null as has_ending_snapshot,
        coalesce(ending.has_past_due_subscription, false) as has_past_due_subscription,
        coalesce(ending.has_canceled_subscription, false) as has_canceled_subscription
    from opening_customers as opening
    left join customer_month as ending
        on opening.customer_id = ending.customer_id
        and ending.snapshot_month = date_add(opening.snapshot_month, interval 1 month)
    where opening.snapshot_month < (select max(snapshot_month) from customer_month)
), monthly as (
    select
        reporting_month,
        countif(has_ending_snapshot) as observed_opening_customer_count,
        countif(not has_ending_snapshot) as missing_ending_snapshot_count,
        sum(if(has_ending_snapshot, opening_mrr_eur, 0)) as observed_opening_mrr_eur,
        sum(if(has_ending_snapshot, least(opening_mrr_eur, ending_active_mrr_eur), 0)) as gross_retained_mrr_ex_expansion_eur,
        sum(if(has_ending_snapshot, ending_active_mrr_eur, 0)) as net_retained_mrr_eur,
        countif(has_ending_snapshot and ending_active_mrr_eur = 0 and has_past_due_subscription) as payment_lapse_customer_count,
        countif(has_ending_snapshot and ending_active_mrr_eur = 0 and not has_past_due_subscription and has_canceled_subscription) as canceled_logo_loss_candidate_count,
        countif(has_ending_snapshot and ending_active_mrr_eur = 0 and not has_past_due_subscription and not has_canceled_subscription) as other_zero_active_status_count
    from paired
    group by reporting_month
)
select
    reporting_month,
    observed_opening_customer_count,
    missing_ending_snapshot_count,
    observed_opening_mrr_eur,
    gross_retained_mrr_ex_expansion_eur,
    net_retained_mrr_eur,
    safe_divide(gross_retained_mrr_ex_expansion_eur, observed_opening_mrr_eur) as grr_active_mrr,
    safe_divide(net_retained_mrr_eur, observed_opening_mrr_eur) as nrr_active_mrr,
    payment_lapse_customer_count,
    canceled_logo_loss_candidate_count,
    other_zero_active_status_count,
    safe_divide(canceled_logo_loss_candidate_count, observed_opening_customer_count) as logo_churn_rate_excluding_past_due
from monthly
