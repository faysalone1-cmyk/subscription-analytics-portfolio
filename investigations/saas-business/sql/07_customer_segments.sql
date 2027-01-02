-- Four segment families; conversion is subscription-grain, retention customer-grain.
-- Source cutoff 2026-07-01 exclusive. Session temporary tables only.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01');
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT customer_id) FROM `skillspring-analytics.skillspring_analytics.dim_customers`) AS 'Customer keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT subscription_id) FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions`) AS 'Subscription keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT plan_version_id) FROM `skillspring-analytics.skillspring_analytics.dim_plan_versions`) AS 'Plan keys invalid';
CREATE TEMP TABLE conversion_events AS
SELECT subscription_id,MIN(event_at) AS converted_at
FROM `skillspring-analytics.skillspring_analytics.fct_subscription_events`
WHERE event_type='trial_converted' AND from_status='trialing' AND to_status='active'
GROUP BY subscription_id;
CREATE TEMP TABLE trials AS
SELECT s.subscription_id,s.customer_id,s.trial_started_at,
 DATE_TRUNC(DATE(s.trial_started_at),MONTH) AS cohort_month,
 c.country_code,c.learning_goal,c.device_type,c.acquisition_channel,
 p.plan_code,p.billing_interval,
 TIMESTAMP_ADD(s.trial_started_at,INTERVAL 14 DAY)<=cutoff AS mature,
 COALESCE(e.converted_at>=s.trial_started_at AND e.converted_at<=TIMESTAMP_ADD(s.trial_started_at,INTERVAL 14 DAY),FALSE) AS converted
FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions` s
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_customers` c USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` p ON s.initial_plan_version_id=p.plan_version_id
LEFT JOIN conversion_events e USING(subscription_id)
WHERE s.trial_started_at IS NOT NULL AND s.trial_started_at<cutoff;
CREATE TEMP TABLE first_paid AS
SELECT s.customer_id,s.subscription_id,s.paid_started_at,
 DATE_TRUNC(DATE(s.paid_started_at),MONTH) AS cohort_month,
 TIMESTAMP_ADD(s.paid_started_at,INTERVAL 90 DAY) AS outcome_at,
 c.country_code,c.learning_goal,c.device_type,c.acquisition_channel,
 p.plan_code,p.billing_interval,
 TIMESTAMP_ADD(s.paid_started_at,INTERVAL 90 DAY)<=cutoff AS mature
FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions` s
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_customers` c USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` p ON s.initial_plan_version_id=p.plan_version_id
WHERE s.paid_started_at IS NOT NULL AND s.paid_started_at<cutoff
QUALIFY ROW_NUMBER() OVER(PARTITION BY s.customer_id ORDER BY s.paid_started_at,s.subscription_id)=1;
ASSERT (SELECT COUNTIF(country_code IS NULL OR learning_goal IS NULL OR device_type IS NULL OR acquisition_channel IS NULL OR plan_code IS NULL) FROM trials)=0 AS 'Missing trial segment mapping';
ASSERT (SELECT COUNTIF(country_code IS NULL OR learning_goal IS NULL OR device_type IS NULL OR acquisition_channel IS NULL OR plan_code IS NULL) FROM first_paid)=0 AS 'Missing paid segment mapping';
CREATE TEMP TABLE latest_states AS
SELECT c.customer_id,s.subscription_id,e.to_status
FROM first_paid c JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s ON c.customer_id=s.customer_id
JOIN `skillspring-analytics.skillspring_analytics.fct_subscription_events` e ON s.subscription_id=e.subscription_id
WHERE c.mature AND e.event_at<=c.outcome_at AND e.event_at<cutoff
QUALIFY ROW_NUMBER() OVER(PARTITION BY c.customer_id,s.subscription_id ORDER BY e.event_at DESC,e.event_sequence DESC,e.subscription_event_id DESC)=1;
ASSERT (SELECT COUNTIF(to_status IS NULL OR to_status NOT IN ('trialing','active','past_due','canceled')) FROM latest_states)=0 AS 'Invalid historical status';
ASSERT (SELECT COUNT(DISTINCT customer_id) FROM latest_states)=(SELECT COUNT(*) FROM first_paid WHERE mature) AS 'Missing day90 states';
CREATE TEMP TABLE states AS
SELECT customer_id,COUNTIF(to_status='active')>0 AS active_retained,
 COUNTIF(to_status IN ('active','past_due'))>0 AS subscribed_retained
FROM latest_states GROUP BY customer_id;
CREATE TEMP TABLE product_retained AS
SELECT DISTINCT c.customer_id
FROM first_paid c JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e ON c.customer_id=e.customer_id
WHERE c.mature AND e.event_name IN ('lesson_started','lesson_completed')
 AND e.occurred_at>TIMESTAMP_ADD(c.paid_started_at,INTERVAL 60 DAY)
 AND e.occurred_at<=c.outcome_at AND e.occurred_at<cutoff;
CREATE TEMP TABLE paid AS
SELECT c.*,COALESCE(s.active_retained,FALSE) AS active_retained,
 COALESCE(s.subscribed_retained,FALSE) AS subscribed_retained,
 r.customer_id IS NOT NULL AS product_retained
FROM first_paid c LEFT JOIN states s USING(customer_id) LEFT JOIN product_retained r USING(customer_id);
ASSERT (SELECT COUNT(*) FROM paid)=(SELECT COUNT(*) FROM first_paid) AS 'Paid segment fanout';
CREATE TEMP TABLE populations AS
SELECT 'conversion_14d' AS metric,subscription_id AS entity_id,cohort_month,
 country_code,learning_goal,device_type,acquisition_channel,plan_code,billing_interval,mature,
 converted AS outcome,FALSE AS active_outcome,FALSE AS payment_lapse FROM trials
UNION ALL SELECT 'subscription_retention_90d',customer_id,cohort_month,
 country_code,learning_goal,device_type,acquisition_channel,plan_code,billing_interval,mature,
 subscribed_retained,active_retained,subscribed_retained AND NOT active_retained FROM paid
UNION ALL SELECT 'product_retention_90d',customer_id,cohort_month,
 country_code,learning_goal,device_type,acquisition_channel,plan_code,billing_interval,mature,
 product_retained,FALSE,FALSE FROM paid;
CREATE TEMP TABLE segments AS
SELECT *, 'overall' AS segment_type,'all' AS segment FROM populations
UNION ALL SELECT *, 'country',country_code FROM populations
UNION ALL SELECT *, 'learning_goal',learning_goal FROM populations
UNION ALL SELECT *, 'device',device_type FROM populations
UNION ALL SELECT *, 'plan',plan_code FROM populations;
SELECT ARRAY(
 SELECT AS STRUCT metric,segment_type,segment,
 COUNTIF(mature) AS eligible,COUNTIF(mature AND outcome) AS outcome_count,
 COUNTIF(NOT mature) AS excluded_immature,
 COUNTIF(mature AND active_outcome) AS active_subscription_count,
 COUNTIF(mature AND payment_lapse) AS payment_lapse_only_count,
 SAFE_DIVIDE(COUNTIF(mature AND outcome),COUNTIF(mature)) AS rate
 FROM segments GROUP BY metric,segment_type,segment ORDER BY metric,segment_type,segment
 ) AS summary,
 ARRAY(
 SELECT AS STRUCT metric,segment_type,segment,cohort_month,acquisition_channel,billing_interval,
 COUNT(*) AS eligible,COUNTIF(outcome) AS outcome_count
 FROM segments WHERE mature AND segment_type!='overall'
 GROUP BY metric,segment_type,segment,cohort_month,acquisition_channel,billing_interval
 ORDER BY metric,segment_type,segment,cohort_month,acquisition_channel,billing_interval
 ) AS strata,
 ARRAY(SELECT AS STRUCT cohort_month,acquisition_channel,COUNT(*) AS eligible,COUNTIF(converted) AS converted
 FROM trials WHERE mature GROUP BY cohort_month,acquisition_channel ORDER BY cohort_month,acquisition_channel) AS conversion_controls,
 ARRAY(SELECT AS STRUCT cohort_month,acquisition_channel,COUNT(*) AS eligible,COUNTIF(product_retained) AS retained
 FROM paid WHERE mature GROUP BY cohort_month,acquisition_channel ORDER BY cohort_month,acquisition_channel) AS product_controls;
