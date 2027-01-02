-- Customer-month opening-active cohort, Feb2025-Jun2026 transitions.
-- Rates are ratios of summed event counts / exposure customer-months, not unique-person lifetime risk.
CREATE TEMP TABLE snapshots AS
SELECT f.*, p.plan_code
FROM `skillspring-analytics.skillspring_analytics.fct_subscription_mrr_monthly` f
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` p USING(plan_version_id)
WHERE snapshot_month<=DATE('2026-06-01');
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT FORMAT('%s|%s',CAST(snapshot_month AS STRING),subscription_id)) FROM snapshots) AS 'Snapshot grain invalid';
ASSERT (SELECT COUNTIF(plan_code IS NULL)=0 FROM snapshots) AS 'Missing snapshot plan';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT customer_id) FROM `skillspring-analytics.skillspring_analytics.dim_customers`) AS 'Customer grain invalid';
ASSERT (SELECT COUNTIF(subscription_status='active' AND mrr_eur<=0)=0 FROM snapshots) AS 'Invalid active MRR';
CREATE TEMP TABLE customer_month AS
SELECT snapshot_month,customer_id,
 SUM(IF(subscription_status='active',mrr_eur,0)) AS active_mrr,
 COUNTIF(subscription_status='past_due')>0 AS has_past_due,
 COUNTIF(subscription_status='canceled')>0 AS has_canceled,
 IF(COUNT(DISTINCT IF(subscription_status='active',plan_code,NULL))=1,
 MAX(IF(subscription_status='active',plan_code,NULL)),'[multiple plans]') AS active_plan,
 IF(COUNT(DISTINCT IF(subscription_status='active',billing_interval,NULL))=1,
 MAX(IF(subscription_status='active',billing_interval,NULL)),'[mixed intervals]') AS active_billing_interval
FROM snapshots GROUP BY snapshot_month,customer_id;
CREATE TEMP TABLE first_paid AS
SELECT customer_id,MIN(paid_started_at) AS first_paid_at
FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions`
WHERE paid_started_at IS NOT NULL GROUP BY customer_id;
CREATE TEMP TABLE pairs AS
SELECT DATE_ADD(o.snapshot_month,INTERVAL 1 MONTH) AS reporting_month,
 o.customer_id,o.active_mrr AS opening_mrr,o.active_plan AS opening_plan,
 o.active_billing_interval AS opening_billing_interval,
 e.active_mrr AS ending_mrr,e.has_past_due,e.has_canceled,
 e.customer_id IS NOT NULL AS has_ending_snapshot,
 c.acquisition_channel,p.first_paid_at,
 TIMESTAMP_DIFF(TIMESTAMP(DATE_ADD(o.snapshot_month,INTERVAL 1 MONTH)),p.first_paid_at,DAY) AS tenure_days
FROM customer_month o LEFT JOIN customer_month e
 ON o.customer_id=e.customer_id AND e.snapshot_month=DATE_ADD(o.snapshot_month,INTERVAL 1 MONTH)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_customers` c ON o.customer_id=c.customer_id
LEFT JOIN first_paid p ON o.customer_id=p.customer_id
WHERE o.active_mrr>0 AND o.snapshot_month<(SELECT MAX(snapshot_month) FROM snapshots);
ASSERT (SELECT COUNTIF(NOT has_ending_snapshot)=0 FROM pairs) AS 'Missing ending customer snapshot';
ASSERT (SELECT COUNTIF(first_paid_at IS NULL OR tenure_days<0 OR acquisition_channel IS NULL)=0 FROM pairs) AS 'Invalid tenure/channel';
-- A known billed period ending this month is a renewal-exposure proxy, not a
-- perfect scheduled-renewal ledger. Use only invoices already issued at opening.
CREATE TEMP TABLE renewal_due AS
SELECT DISTINCT p.reporting_month,p.customer_id
FROM pairs p
JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s ON p.customer_id=s.customer_id
JOIN `skillspring-analytics.skillspring_raw.invoices` i ON s.subscription_id=i.subscription_id
WHERE i.issued_at<TIMESTAMP(p.reporting_month) AND i.invoice_status!='void'
 AND i.billing_period_end>=p.reporting_month
 AND i.billing_period_end<DATE_ADD(p.reporting_month,INTERVAL 1 MONTH);
CREATE TEMP TABLE cancellation_reasons AS
SELECT p.reporting_month,p.customer_id,
 COUNTIF(e.event_reason='payment_failure')>0 AS payment_failure_cancellation,
 COUNTIF(e.event_reason='customer_request')>0 AS requested_cancellation,
 COUNTIF(e.event_reason IS NULL OR e.event_reason NOT IN ('payment_failure','customer_request'))>0 AS other_cancellation_reason
FROM pairs p JOIN `skillspring-analytics.skillspring_analytics.fct_subscription_events` e ON p.customer_id=e.customer_id
WHERE e.event_type='canceled' AND e.from_status IN ('active','past_due')
 AND e.event_at>=TIMESTAMP(p.reporting_month)
 AND e.event_at<TIMESTAMP(DATE_ADD(p.reporting_month,INTERVAL 1 MONTH))
GROUP BY p.reporting_month,p.customer_id;
CREATE TEMP TABLE labeled AS
SELECT p.*,CASE WHEN tenure_days<30 THEN '00-29 days' WHEN tenure_days<90 THEN '030-089 days'
 WHEN tenure_days<180 THEN '090-179 days' WHEN tenure_days<365 THEN '180-364 days' ELSE '365+ days' END AS tenure_bucket,
 d.customer_id IS NOT NULL AS renewal_due_proxy,
 CASE WHEN ending_mrr>0 THEN 'active_retained'
 WHEN has_past_due THEN 'payment_lapse'
 WHEN has_canceled THEN 'cancellation_churn'
 ELSE 'other_zero_active' END AS outcome,
 CASE WHEN COALESCE(r.payment_failure_cancellation,FALSE) AND COALESCE(r.requested_cancellation,FALSE) THEN 'mixed_payment_and_request'
 WHEN COALESCE(r.payment_failure_cancellation,FALSE) THEN 'payment_failure'
 WHEN COALESCE(r.requested_cancellation,FALSE) THEN 'customer_request'
 ELSE 'other_or_unattributed' END AS cancellation_reason
FROM pairs p LEFT JOIN renewal_due d USING(reporting_month,customer_id)
LEFT JOIN cancellation_reasons r USING(reporting_month,customer_id);
ASSERT (SELECT COUNT(*) FROM labeled)=(SELECT COUNT(*) FROM pairs) AS 'Enrichment fanout';
ASSERT (SELECT COUNTIF(outcome='other_zero_active')=0 FROM labeled) AS 'Unexplained active loss';
CREATE TEMP TABLE slices AS
SELECT *, 'overall' AS segment_type,'all' AS segment FROM labeled
UNION ALL SELECT *, 'channel',acquisition_channel FROM labeled
UNION ALL SELECT *, 'tenure',tenure_bucket FROM labeled
UNION ALL SELECT *, 'opening_plan',opening_plan FROM labeled
UNION ALL SELECT *, 'billing_interval',opening_billing_interval FROM labeled
UNION ALL SELECT *, 'renewal_due_proxy',CAST(renewal_due_proxy AS STRING) FROM labeled
UNION ALL SELECT *, 'plan_renewal',CONCAT(opening_plan,' | due=',CAST(renewal_due_proxy AS STRING)) FROM labeled
UNION ALL SELECT *, 'reporting_month',CAST(reporting_month AS STRING) FROM labeled;
CREATE TEMP TABLE aggregate_segments AS
SELECT segment_type,segment,COUNT(*) AS opening_customer_months,
 COUNT(DISTINCT customer_id) AS distinct_customers,
 COUNTIF(outcome='active_retained') AS active_retained,
 COUNTIF(outcome='cancellation_churn') AS canceled_customer_months,
 COUNTIF(outcome='payment_lapse') AS payment_lapse_customer_months,
 COUNTIF(outcome='cancellation_churn' AND cancellation_reason='customer_request') AS requested_cancellation_losses,
 COUNTIF(outcome='cancellation_churn' AND cancellation_reason='payment_failure') AS payment_failure_cancellation_losses,
 COUNTIF(outcome='cancellation_churn' AND cancellation_reason NOT IN ('customer_request','payment_failure')) AS other_or_mixed_cancellation_losses,
 SUM(opening_mrr) AS opening_mrr_eur,
 SUM(IF(outcome='cancellation_churn',opening_mrr,0)) AS canceled_customer_opening_mrr_eur,
 SUM(IF(outcome='payment_lapse',opening_mrr,0)) AS payment_lapse_opening_mrr_eur,
 SAFE_DIVIDE(COUNTIF(outcome='cancellation_churn'),COUNT(*)) AS cancellation_churn_rate,
 SAFE_DIVIDE(COUNTIF(outcome='payment_lapse'),COUNT(*)) AS payment_lapse_rate,
 SAFE_DIVIDE(SUM(LEAST(opening_mrr,ending_mrr)),SUM(opening_mrr)) AS grr,
 SAFE_DIVIDE(SUM(ending_mrr),SUM(opening_mrr)) AS nrr
FROM slices GROUP BY segment_type,segment;
SELECT
 ARRAY(SELECT AS STRUCT * FROM aggregate_segments ORDER BY segment_type,segment) AS segments,
 ARRAY(SELECT AS STRUCT reporting_month,acquisition_channel,tenure_bucket,opening_billing_interval,
 renewal_due_proxy,COUNT(*) AS opening_customer_months,
 COUNTIF(outcome='cancellation_churn') AS canceled_customer_months,
 COUNTIF(outcome='payment_lapse') AS payment_lapse_customer_months,
 COUNTIF(outcome='cancellation_churn' AND cancellation_reason='customer_request') AS requested_cancellation_losses,
 COUNTIF(outcome='cancellation_churn' AND cancellation_reason='payment_failure') AS payment_failure_cancellation_losses
 FROM labeled GROUP BY reporting_month,acquisition_channel,tenure_bucket,opening_billing_interval,renewal_due_proxy
 ORDER BY reporting_month,acquisition_channel,tenure_bucket,opening_billing_interval,renewal_due_proxy) AS strata,
 ARRAY(SELECT AS STRUCT cancellation_reason,COUNT(*) AS cancellation_losses,SUM(opening_mrr) AS lost_opening_mrr_eur
 FROM labeled WHERE outcome='cancellation_churn' GROUP BY cancellation_reason ORDER BY cancellation_reason) AS reasons;
