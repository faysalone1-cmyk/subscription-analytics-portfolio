-- Candidate customer-month retention contract and snapshot-coverage controls.
select *
from {{ ref('mart_customer_revenue_retention_monthly') }}
where reporting_month is null
    or observed_opening_customer_count <= 0
    or missing_ending_snapshot_count != 0
    or observed_opening_mrr_eur <= 0
    or gross_retained_mrr_ex_expansion_eur < 0
    or gross_retained_mrr_ex_expansion_eur > observed_opening_mrr_eur
    or net_retained_mrr_eur < 0
    or grr_active_mrr < 0
    or grr_active_mrr > 1
    or nrr_active_mrr < 0
    or canceled_logo_loss_candidate_count < 0
    or canceled_logo_loss_candidate_count > observed_opening_customer_count
    or payment_lapse_customer_count < 0
    or payment_lapse_customer_count > observed_opening_customer_count
    or other_zero_active_status_count != 0
    or logo_churn_rate_excluding_past_due < 0
    or logo_churn_rate_excluding_past_due > 1
