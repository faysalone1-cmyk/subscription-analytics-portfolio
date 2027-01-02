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
CREATE TEMP TABLE first_trial AS
SELECT c.customer_id, s.subscription_id, s.trial_started_at,
    s.initial_plan_version_id,
    s.paid_started_at,
    d.plan_code, d.billing_interval,
    TIMESTAMP_ADD(s.trial_started_at, INTERVAL 14 DAY) <= c.window_end AS mature_trial_in_window
FROM eligible c JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` d
    ON s.initial_plan_version_id=d.plan_version_id
WHERE s.trial_started_at >= c.signup_at AND s.trial_started_at < c.window_end
QUALIFY ROW_NUMBER() OVER(PARTITION BY c.customer_id ORDER BY s.trial_started_at,s.subscription_id)=1;
ASSERT (SELECT COUNTIF(plan_code IS NULL) FROM first_trial)=0 AS 'Missing initial plan mapping';
CREATE TEMP TABLE paid_customers AS
SELECT DISTINCT c.customer_id
FROM eligible c JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(customer_id)
WHERE s.trial_started_at>=c.signup_at AND s.trial_started_at<c.window_end
    AND s.paid_started_at>=s.trial_started_at AND s.paid_started_at<c.window_end;
CREATE TEMP TABLE conversion_events AS
SELECT subscription_id, MIN(event_at) AS converted_at
FROM `skillspring-analytics.skillspring_analytics.fct_subscription_events`
WHERE event_type='trial_converted' AND from_status='trialing' AND to_status='active'
GROUP BY subscription_id;
CREATE TEMP TABLE funnel AS
SELECT v.*, t.customer_id IS NOT NULL AS entered_trial,
    p.customer_id IS NOT NULL AS reached_paid,
    COALESCE(t.plan_code, '[no trial]') AS initial_plan,
    COALESCE(t.initial_plan_version_id, '[no trial]') AS initial_plan_version,
    COALESCE(t.billing_interval, '[no trial]') AS initial_billing_interval,
    COALESCE(t.mature_trial_in_window,FALSE) AS mature_first_trial,
    COALESCE(t.mature_trial_in_window AND e.converted_at>=t.trial_started_at
        AND e.converted_at<=TIMESTAMP_ADD(t.trial_started_at,INTERVAL 14 DAY),FALSE) AS first_trial_converted_14d,
    COALESCE(t.mature_trial_in_window AND t.paid_started_at>=t.trial_started_at
        AND t.paid_started_at<=TIMESTAMP_ADD(t.trial_started_at,INTERVAL 14 DAY),FALSE) AS first_trial_paid_milestone_14d
FROM customer_value v LEFT JOIN first_trial t USING(customer_id)
LEFT JOIN paid_customers p USING(customer_id)
LEFT JOIN conversion_events e ON t.subscription_id=e.subscription_id
WHERE acquisition_channel IN ('referral','paid_social');
ASSERT (SELECT COUNTIF(gross_minor>0 AND NOT reached_paid) FROM funnel)=0 AS 'Payer outside paid funnel';
ASSERT (SELECT COUNTIF(reached_paid AND NOT entered_trial) FROM funnel)=0 AS 'Paid customer outside trial funnel';
ASSERT (SELECT COUNTIF(first_trial_converted_14d != first_trial_paid_milestone_14d) FROM funnel)=0 AS 'First trial event/milestone mismatch';
SELECT CASE WHEN GROUPING(signup_month)=1 AND GROUPING(initial_plan)=1 AND GROUPING(initial_plan_version)=1
    THEN 'channel' WHEN GROUPING(signup_month)=1 AND GROUPING(initial_plan)=0 THEN 'plan'
    WHEN GROUPING(signup_month)=1 THEN 'plan_version'
    WHEN GROUPING(initial_plan)=1 THEN 'month' ELSE 'month_plan' END AS level,
    acquisition_channel, signup_month, initial_plan, initial_plan_version,
    COUNT(*) AS acquired_customers, COUNTIF(entered_trial) AS trial_customers,
    COUNTIF(reached_paid) AS paid_start_customers, COUNTIF(gross_minor>0) AS paying_customers,
    COUNTIF(mature_first_trial) AS mature_first_trials,
    COUNTIF(first_trial_converted_14d) AS converted_first_trials_14d,
    COUNTIF(entered_trial AND NOT mature_first_trial) AS immature_first_trials,
    SUM(net_minor)/100.0 AS net_cash_eur,
    SAFE_DIVIDE(COUNTIF(entered_trial),COUNT(*)) AS trial_entry_rate,
    SAFE_DIVIDE(COUNTIF(reached_paid),COUNTIF(entered_trial)) AS paid_start_per_trial_customer,
    SAFE_DIVIDE(COUNTIF(gross_minor>0),COUNTIF(reached_paid)) AS collection_per_paid_start_customer,
    SAFE_DIVIDE(COUNTIF(gross_minor>0),COUNT(*)) AS payer_rate,
    SAFE_DIVIDE(COUNTIF(first_trial_converted_14d),COUNTIF(mature_first_trial)) AS first_trial_conversion_rate_14d,
    SAFE_DIVIDE(SUM(net_minor),100.0*COUNT(*)) AS net_value_per_customer_eur
FROM funnel
GROUP BY GROUPING SETS ((acquisition_channel),(acquisition_channel,initial_plan),
    (acquisition_channel,initial_plan_version),(acquisition_channel,signup_month),
    (acquisition_channel,signup_month,initial_plan))
ORDER BY level,signup_month,initial_plan,initial_plan_version,acquisition_channel;
