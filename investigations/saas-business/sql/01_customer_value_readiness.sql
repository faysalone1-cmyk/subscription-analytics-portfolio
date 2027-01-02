-- Additional coverage and plan enrichment checks; read-only.
select
(select min(signup_at) from `skillspring-analytics.skillspring_analytics.dim_customers`) as first_signup,
(select max(signup_at) from `skillspring-analytics.skillspring_analytics.dim_customers`) as last_signup,
(select max(attempted_at) from `skillspring-analytics.skillspring_raw.payment_attempts`) as last_payment_attempt,
(select max(refunded_at) from `skillspring-analytics.skillspring_raw.refunds`) as last_refund,
(select count(*)-count(distinct plan_version_id) from `skillspring-analytics.skillspring_analytics.dim_plan_versions`) as duplicate_or_null_plan_keys,
(select count(*) from `skillspring-analytics.skillspring_raw.invoices` i left join `skillspring-analytics.skillspring_analytics.dim_plan_versions` p using(plan_version_id) where p.plan_version_id is null) as unmapped_invoice_plans,
(select count(*) from `skillspring-analytics.skillspring_raw.payment_attempts` where attempted_at is null or payment_status is null) as invalid_attempt_metadata,
(select count(*) from `skillspring-analytics.skillspring_raw.payment_attempts` p join `skillspring-analytics.skillspring_raw.invoices` i using(invoice_id) join `skillspring-analytics.skillspring_analytics.fct_subscriptions` s using(subscription_id) join `skillspring-analytics.skillspring_analytics.dim_customers` c using(customer_id) where p.attempted_at<c.signup_at) as attempts_before_signup;
