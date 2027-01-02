-- First paid-start customer cohort, features [day 0, day 7), outcomes at day 90.
-- Temporary query-session tables only; cutoff exclusive.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01');
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT customer_id) FROM `skillspring-analytics.skillspring_analytics.dim_customers`) AS 'Customer keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT subscription_id) FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions`) AS 'Subscription keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT plan_version_id) FROM `skillspring-analytics.skillspring_analytics.dim_plan_versions`) AS 'Plan keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT product_event_id) FROM `skillspring-analytics.skillspring_analytics.fct_product_events`) AS 'Product-event keys invalid';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT subscription_event_id) FROM `skillspring-analytics.skillspring_analytics.fct_subscription_events`) AS 'Lifecycle-event keys invalid';
CREATE TEMP TABLE first_paid AS
SELECT s.customer_id,s.subscription_id,s.paid_started_at,
 TIMESTAMP_ADD(s.paid_started_at,INTERVAL 7 DAY) AS landmark,
 TIMESTAMP_ADD(s.paid_started_at,INTERVAL 90 DAY) AS outcome_at,
 DATE_TRUNC(DATE(s.paid_started_at),MONTH) AS paid_start_month,
 c.acquisition_channel,p.plan_code,
 TIMESTAMP_ADD(s.paid_started_at,INTERVAL 90 DAY)<=cutoff AS mature
FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions` s
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_customers` c USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` p
 ON s.initial_plan_version_id=p.plan_version_id
WHERE s.paid_started_at IS NOT NULL AND s.paid_started_at<cutoff
QUALIFY ROW_NUMBER() OVER(PARTITION BY s.customer_id ORDER BY s.paid_started_at,s.subscription_id)=1;
ASSERT (SELECT COUNTIF(acquisition_channel IS NULL OR plan_code IS NULL)=0 FROM first_paid) AS 'Missing dimension matches';
CREATE TEMP TABLE mature AS SELECT * FROM first_paid WHERE mature;
CREATE TEMP TABLE behavior AS
SELECT c.customer_id,
 COUNTIF(e.event_name='lesson_started') AS lesson_starts,
 COUNTIF(e.event_name='lesson_completed') AS lesson_completions,
 COUNT(DISTINCT IF(e.event_name IN ('lesson_started','lesson_completed'),DATE(e.occurred_at),NULL)) AS lesson_active_days,
 COUNT(DISTINCT IF(e.event_name='session_started',e.session_id,NULL)) AS sessions
FROM mature c LEFT JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e
 ON c.customer_id=e.customer_id AND e.occurred_at>=c.paid_started_at AND e.occurred_at<c.landmark
GROUP BY c.customer_id;
CREATE TEMP TABLE product_retained AS
SELECT DISTINCT c.customer_id
FROM mature c JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e USING(customer_id)
WHERE e.event_name IN ('lesson_started','lesson_completed')
 AND e.occurred_at>TIMESTAMP_ADD(c.paid_started_at,INTERVAL 60 DAY)
 AND e.occurred_at<=c.outcome_at AND e.occurred_at<cutoff;
CREATE TEMP TABLE latest_states AS
SELECT c.customer_id,day_number,s.subscription_id,e.to_status,e.event_at
FROM mature c CROSS JOIN UNNEST([7,90]) day_number
JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(customer_id)
JOIN `skillspring-analytics.skillspring_analytics.fct_subscription_events` e ON s.subscription_id=e.subscription_id
WHERE e.event_at<=TIMESTAMP_ADD(c.paid_started_at,INTERVAL day_number DAY) AND e.event_at<cutoff
QUALIFY ROW_NUMBER() OVER(PARTITION BY c.customer_id,day_number,s.subscription_id
 ORDER BY e.event_at DESC,e.event_sequence DESC,e.subscription_event_id DESC)=1;
ASSERT (SELECT COUNTIF(to_status IS NULL OR to_status NOT IN ('trialing','active','past_due','canceled')) FROM latest_states)=0 AS 'Invalid historical subscription status';
ASSERT (SELECT COUNT(DISTINCT customer_id) FROM latest_states WHERE day_number=7)=(SELECT COUNT(*) FROM mature) AS 'Missing day7 lifecycle coverage';
ASSERT (SELECT COUNT(DISTINCT customer_id) FROM latest_states WHERE day_number=90)=(SELECT COUNT(*) FROM mature) AS 'Missing day90 lifecycle coverage';
CREATE TEMP TABLE outcomes AS
SELECT customer_id,
 COUNTIF(day_number=7 AND to_status IN ('active','past_due'))>0 AS subscribed_day7,
 COUNTIF(day_number=7 AND to_status='active')>0 AS active_day7,
 COUNTIF(day_number=90 AND to_status IN ('active','past_due'))>0 AS subscribed_day90,
 COUNTIF(day_number=90 AND to_status='active')>0 AS active_day90
FROM latest_states GROUP BY customer_id;
CREATE TEMP TABLE customer_analysis AS
SELECT c.*,b.* EXCEPT(customer_id),o.* EXCEPT(customer_id), r.customer_id IS NOT NULL AS product_retained
FROM mature c JOIN behavior b USING(customer_id)
JOIN outcomes o USING(customer_id) LEFT JOIN product_retained r USING(customer_id);
ASSERT (SELECT COUNT(*) FROM customer_analysis)=(SELECT COUNT(*) FROM mature) AS 'Customer feature fanout';
ASSERT (SELECT COUNTIF(active_day90 AND NOT subscribed_day90)=0 FROM customer_analysis) AS 'Outcome nesting invalid';
-- Independent product-retained membership check via correlated EXISTS rather than preaggregation.
ASSERT (SELECT COUNT(*) FROM customer_analysis c WHERE c.product_retained IS DISTINCT FROM EXISTS(
 SELECT 1 FROM `skillspring-analytics.skillspring_analytics.fct_product_events` e
 WHERE e.customer_id=c.customer_id AND e.event_name IN ('lesson_started','lesson_completed')
 AND e.occurred_at>TIMESTAMP_ADD(c.paid_started_at,INTERVAL 60 DAY)
 AND e.occurred_at<=c.outcome_at AND e.occurred_at<cutoff))=0 AS 'Product-retention reconciliation';
CREATE TEMP TABLE segments AS
SELECT *, 'all_mature' AS feature,'all' AS bucket FROM customer_analysis
UNION ALL SELECT *, 'landmark','all' FROM customer_analysis WHERE subscribed_day7
UNION ALL SELECT *, 'lesson_starts',CASE WHEN lesson_starts=0 THEN '0' WHEN lesson_starts=1 THEN '1' ELSE '2+' END FROM customer_analysis WHERE subscribed_day7
UNION ALL SELECT *, 'lesson_completions',CASE WHEN lesson_completions=0 THEN '0' WHEN lesson_completions=1 THEN '1' ELSE '2+' END FROM customer_analysis WHERE subscribed_day7
UNION ALL SELECT *, 'active_days',CASE WHEN lesson_active_days=0 THEN '0' WHEN lesson_active_days=1 THEN '1' ELSE '2+' END FROM customer_analysis WHERE subscribed_day7
UNION ALL SELECT *, 'sessions',CASE WHEN sessions=0 THEN '0' WHEN sessions=1 THEN '1' ELSE '2+' END FROM customer_analysis WHERE subscribed_day7;
SELECT feature,bucket,acquisition_channel,
 IF(GROUPING(paid_start_month)=1,'pooled','month_plan') AS level,
 paid_start_month,plan_code,
 COUNT(*) AS customers,COUNTIF(subscribed_day7) AS day7_subscribed,
 COUNTIF(active_day7) AS day7_active,COUNTIF(subscribed_day90) AS day90_subscribed,
 COUNTIF(active_day90) AS day90_active,
 COUNTIF(subscribed_day90 AND NOT active_day90) AS day90_payment_lapse_only,
 COUNTIF(product_retained) AS product_retained_customers,
 SUM(lesson_starts) AS lesson_start_events,SUM(lesson_completions) AS lesson_completion_events,
 SUM(lesson_active_days) AS active_days_total,SUM(sessions) AS sessions_total,
 COUNTIF(lesson_starts>0) AS lesson_starters,COUNTIF(lesson_completions>0) AS lesson_completers,
 SAFE_DIVIDE(COUNTIF(subscribed_day90),COUNT(*)) AS subscription_retention_rate,
 SAFE_DIVIDE(COUNTIF(active_day90),COUNT(*)) AS active_subscription_retention_rate,
 SAFE_DIVIDE(COUNTIF(product_retained),COUNT(*)) AS product_retention_rate,
 (SELECT COUNT(*) FROM first_paid f WHERE f.acquisition_channel=segments.acquisition_channel AND NOT f.mature) AS excluded_immature_paid_customers
FROM segments
GROUP BY GROUPING SETS ((feature,bucket,acquisition_channel),
 (feature,bucket,acquisition_channel,paid_start_month,plan_code))
ORDER BY level,feature,bucket,acquisition_channel,paid_start_month,plan_code;
