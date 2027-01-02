-- Read-only analysis: temporary tables exist only for this query session.
-- Window [signup_at, signup_at + 90 days); cutoff 2026-07-01 exclusive.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01 00:00:00+00');
CREATE TEMP TABLE customers AS
SELECT customer_id, signup_at, DATE_TRUNC(DATE(signup_at), MONTH) AS signup_month,
    acquisition_channel, TIMESTAMP_ADD(signup_at, INTERVAL 90 DAY) AS window_end
FROM `skillspring-analytics.skillspring_analytics.dim_customers`;
ASSERT (SELECT COUNT(*) = COUNT(DISTINCT customer_id) FROM customers) AS 'Customer keys invalid';
ASSERT (SELECT COUNTIF(signup_at IS NULL OR acquisition_channel IS NULL) = 0 FROM customers) AS 'Missing cohort attributes';
ASSERT (SELECT COUNT(*) FROM customers c FULL JOIN `skillspring-analytics.skillspring_raw.customers` r USING(customer_id)
    WHERE c.customer_id IS NULL OR r.customer_id IS NULL OR c.signup_at IS DISTINCT FROM r.signup_at
    OR c.acquisition_channel IS DISTINCT FROM r.acquisition_channel) = 0 AS 'Raw and dimension cohort mismatch';
ASSERT (SELECT COUNT(*) = COUNT(DISTINCT subscription_id) FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions`) AS 'Subscription keys invalid';
ASSERT (SELECT COUNT(*) = COUNT(DISTINCT invoice_id) FROM `skillspring-analytics.skillspring_raw.invoices`) AS 'Invoice keys invalid';
ASSERT (SELECT COUNT(*) = COUNT(DISTINCT payment_attempt_id) FROM `skillspring-analytics.skillspring_raw.payment_attempts`) AS 'Attempt keys invalid';
ASSERT (SELECT COUNT(*) = COUNT(DISTINCT refund_id) FROM `skillspring-analytics.skillspring_raw.refunds`) AS 'Refund keys invalid';
CREATE TEMP TABLE payments AS
SELECT p.*, s.customer_id, i.plan_version_id, i.invoice_status
FROM `skillspring-analytics.skillspring_raw.payment_attempts` p
LEFT JOIN `skillspring-analytics.skillspring_raw.invoices` i USING(invoice_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(subscription_id);
ASSERT (SELECT COUNTIF(customer_id IS NULL) = 0 FROM payments) AS 'Unmapped payment ownership';
ASSERT (SELECT COUNT(*) FROM payments p LEFT JOIN customers c USING(customer_id) WHERE c.customer_id IS NULL) = 0 AS 'Payment customer missing';
ASSERT (SELECT COUNTIF(currency_code IS NULL OR currency_code != 'EUR' OR amount_attempted_minor_units IS NULL OR amount_attempted_minor_units < 0) = 0 FROM payments) AS 'Invalid payment currency/amount';
ASSERT (SELECT COUNT(*) FROM (SELECT invoice_id FROM payments WHERE payment_status = 'succeeded' GROUP BY invoice_id HAVING COUNT(*) > 1)) = 0 AS 'Multiple successful attempts per invoice';
CREATE TEMP TABLE refunds AS
SELECT r.*, p.customer_id, p.payment_status, p.attempted_at
FROM `skillspring-analytics.skillspring_raw.refunds` r
LEFT JOIN payments p USING(payment_attempt_id);
ASSERT (SELECT COUNTIF(customer_id IS NULL OR payment_status IS DISTINCT FROM 'succeeded' OR refunded_at < attempted_at
    OR refunded_at IS NULL OR currency_code IS NULL OR currency_code != 'EUR'
    OR amount_refunded_minor_units IS NULL OR amount_refunded_minor_units < 0) = 0 FROM refunds) AS 'Invalid refund provenance';
CREATE TEMP TABLE eligible AS SELECT * FROM customers WHERE window_end <= cutoff;
CREATE TEMP TABLE customer_value AS
WITH collected AS (
    SELECT c.customer_id, SUM(p.amount_attempted_minor_units) AS gross_minor,
        SUM(IF(d.billing_interval = 'year', p.amount_attempted_minor_units, 0)) AS annual_minor,
        COUNT(*) AS successful_payments
    FROM eligible c JOIN payments p USING(customer_id)
    LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` d USING(plan_version_id)
    WHERE p.payment_status = 'succeeded' AND p.invoice_status != 'void'
        AND p.attempted_at >= c.signup_at AND p.attempted_at < c.window_end
    GROUP BY c.customer_id
), refunded AS (
    SELECT c.customer_id, SUM(r.amount_refunded_minor_units) AS refund_minor
    FROM eligible c JOIN refunds r USING(customer_id)
    WHERE r.refunded_at >= c.signup_at AND r.refunded_at < c.window_end
    GROUP BY c.customer_id
)
SELECT c.*, COALESCE(gross_minor,0) AS gross_minor,
    COALESCE(refund_minor,0) AS refund_minor,
    COALESCE(gross_minor,0)-COALESCE(refund_minor,0) AS net_minor,
    COALESCE(annual_minor,0) AS annual_minor,
    COALESCE(successful_payments,0) AS successful_payments
FROM eligible c LEFT JOIN collected USING(customer_id) LEFT JOIN refunded USING(customer_id);
ASSERT (SELECT COUNT(*) FROM customer_value) = (SELECT COUNT(*) FROM eligible) AS 'Customer fanout';
ASSERT (SELECT SUM(gross_minor) FROM customer_value) = (
    SELECT SUM(p.amount_attempted_minor_units) FROM payments p JOIN eligible c USING(customer_id)
    WHERE p.payment_status='succeeded' AND p.invoice_status != 'void'
    AND p.attempted_at >= c.signup_at AND p.attempted_at < c.window_end) AS 'Gross cash reconciliation';
ASSERT (SELECT SUM(refund_minor) FROM customer_value) = (
    SELECT SUM(r.amount_refunded_minor_units) FROM refunds r JOIN eligible c USING(customer_id)
    WHERE r.refunded_at >= c.signup_at AND r.refunded_at < c.window_end) AS 'Refund reconciliation';
SELECT CASE WHEN GROUPING(signup_month)=1 AND GROUPING(acquisition_channel)=1 THEN 'overall'
    WHEN GROUPING(signup_month)=1 THEN 'channel'
    WHEN GROUPING(acquisition_channel)=1 THEN 'month' ELSE 'month_channel' END AS level,
    signup_month, acquisition_channel,
    COUNT(*) AS acquired_customers, COUNTIF(gross_minor>0) AS paying_customers,
    COUNTIF(gross_minor=0) AS zero_collection_customers, COUNTIF(net_minor<0) AS negative_value_customers,
    SUM(gross_minor)/100.0 AS gross_collected_eur, SUM(refund_minor)/100.0 AS refunds_eur,
    SUM(net_minor)/100.0 AS net_collected_eur,
    SAFE_DIVIDE(SUM(net_minor),100.0*COUNT(*)) AS net_value_per_customer_eur,
    SAFE_DIVIDE(SUM(net_minor),100.0*COUNTIF(gross_minor>0)) AS net_cash_per_payer_eur,
    SAFE_DIVIDE(SUM(annual_minor),SUM(gross_minor)) AS annual_share_of_gross_cash,
    (SELECT COUNT(*) FROM customers) AS all_customers,
    (SELECT COUNT(*) FROM customers WHERE window_end > cutoff) AS excluded_immature_customers
FROM customer_value
GROUP BY GROUPING SETS((),(acquisition_channel),(signup_month),(signup_month,acquisition_channel))
ORDER BY level, signup_month, net_value_per_customer_eur DESC;
