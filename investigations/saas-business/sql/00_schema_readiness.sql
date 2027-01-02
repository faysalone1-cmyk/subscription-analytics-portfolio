-- Read-only discovery: required sources and available fields.
select table_name, column_name, data_type
from `skillspring-analytics.skillspring_analytics.INFORMATION_SCHEMA.COLUMNS`
where table_name in (
    'dim_customers', 'dim_plan_versions', 'fct_subscriptions',
    'fct_subscription_events', 'fct_product_events',
    'fct_subscription_mrr_monthly', 'int_invoice_payment_outcomes',
    'stg_payment_attempts', 'stg_refunds', 'stg_invoices',
    'mart_payment_health_monthly', 'mart_customer_retention_90d',
    'mart_customer_revenue_retention_monthly', 'mart_trial_to_paid_conversion'
)
order by table_name, ordinal_position;
