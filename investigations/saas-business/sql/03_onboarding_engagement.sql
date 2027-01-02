-- Customer-level first-trial landmark diagnostic. No permanent warehouse writes.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01');
CREATE TEMP TABLE trials AS
WITH conversions AS (
 SELECT subscription_id, MIN(event_at) AS converted_at
 FROM `skillspring-analytics.skillspring_analytics.fct_subscription_events`
 WHERE event_type='trial_converted' AND from_status='trialing' AND to_status='active'
 GROUP BY subscription_id
), first_trial AS (
 SELECT c.customer_id, c.acquisition_channel, c.signup_at,
 DATE_TRUNC(DATE(c.signup_at),MONTH) AS signup_month,
 s.subscription_id, s.trial_started_at, s.initial_plan_version_id,
 TIMESTAMP_ADD(s.trial_started_at,INTERVAL 7 DAY) AS landmark,
 TIMESTAMP_ADD(s.trial_started_at,INTERVAL 14 DAY) AS outcome_end,
 e.converted_at
 FROM `skillspring-analytics.skillspring_analytics.dim_customers` c
 JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(customer_id)
 LEFT JOIN conversions e USING(subscription_id)
 WHERE c.acquisition_channel IN ('referral','paid_social')
 AND TIMESTAMP_ADD(c.signup_at,INTERVAL 90 DAY)<=cutoff
 AND s.trial_started_at>=c.signup_at
 AND s.trial_started_at<TIMESTAMP_ADD(c.signup_at,INTERVAL 90 DAY)
 QUALIFY ROW_NUMBER() OVER(PARTITION BY c.customer_id ORDER BY s.trial_started_at,s.subscription_id)=1
)
SELECT t.*, d.plan_code,
 COALESCE(converted_at>=trial_started_at AND converted_at<=outcome_end,FALSE) AS converted_14d,
 COALESCE(converted_at<=landmark,FALSE) AS early_conversion
FROM first_trial t
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` d
 ON t.initial_plan_version_id=d.plan_version_id
WHERE outcome_end<=cutoff;
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT customer_id) FROM trials) AS 'Trial grain invalid';
ASSERT (SELECT COUNTIF(plan_code IS NULL)=0 FROM trials) AS 'Missing plan';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT product_event_id) FROM `skillspring-analytics.skillspring_analytics.fct_product_events`) AS 'Event keys invalid';
CREATE TEMP TABLE features AS
WITH onboarding_starts AS (
 SELECT t.customer_id, MIN(e.occurred_at) AS started_at
 FROM trials t JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e USING(customer_id)
 WHERE e.event_name='onboarding_started' AND e.occurred_at>=t.signup_at AND e.occurred_at<t.landmark
 GROUP BY t.customer_id
), onboarding_complete AS (
 SELECT t.customer_id, MIN(e.occurred_at) AS completed_at
 FROM trials t JOIN onboarding_starts s USING(customer_id)
 JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e USING(customer_id)
 WHERE e.event_name='onboarding_completed' AND e.occurred_at>s.started_at
 AND e.occurred_at<=TIMESTAMP_ADD(s.started_at,INTERVAL 7 DAY) AND e.occurred_at<t.landmark
 GROUP BY t.customer_id
), engagement AS (
 SELECT t.customer_id,
 COUNTIF(e.event_name='lesson_started') AS lesson_starts,
 COUNTIF(e.event_name='lesson_completed') AS lesson_completions,
 COUNT(DISTINCT IF(e.event_name IN ('lesson_started','lesson_completed'),DATE(e.occurred_at),NULL)) AS lesson_active_days,
 COUNT(DISTINCT IF(e.event_name='session_started',e.session_id,NULL)) AS sessions
 FROM trials t LEFT JOIN `skillspring-analytics.skillspring_analytics.fct_product_events` e
 ON t.customer_id=e.customer_id AND e.occurred_at>=t.trial_started_at AND e.occurred_at<t.landmark
 GROUP BY t.customer_id
)
SELECT t.*, s.started_at IS NOT NULL AS onboarding_started,
 o.completed_at IS NOT NULL AS onboarding_completed,
 g.lesson_starts, g.lesson_completions,g.lesson_active_days,g.sessions
FROM trials t LEFT JOIN onboarding_starts s USING(customer_id)
LEFT JOIN onboarding_complete o USING(customer_id) LEFT JOIN engagement g USING(customer_id);
ASSERT (SELECT COUNT(*) FROM features)=(SELECT COUNT(*) FROM trials) AS 'Feature fanout';
ASSERT (SELECT COUNTIF(onboarding_completed AND NOT onboarding_started) FROM features)=0 AS 'Invalid onboarding funnel';
CREATE TEMP TABLE segments AS
SELECT *, 'overall' AS feature, 'all first trials' AS bucket FROM features
UNION ALL SELECT *, 'landmark', 'all not converted by day 7' FROM features WHERE NOT early_conversion
UNION ALL SELECT *, 'onboarding', IF(onboarding_completed,'completed','not completed') FROM features WHERE NOT early_conversion
UNION ALL SELECT *, 'lesson_starts', CASE WHEN lesson_starts=0 THEN '0' WHEN lesson_starts=1 THEN '1' ELSE '2+' END FROM features WHERE NOT early_conversion
UNION ALL SELECT *, 'lesson_completions', CASE WHEN lesson_completions=0 THEN '0' WHEN lesson_completions=1 THEN '1' ELSE '2+' END FROM features WHERE NOT early_conversion
UNION ALL SELECT *, 'active_days', CASE WHEN lesson_active_days=0 THEN '0' WHEN lesson_active_days=1 THEN '1' ELSE '2+' END FROM features WHERE NOT early_conversion;
SELECT feature,bucket,acquisition_channel,
 IF(GROUPING(signup_month)=1,'pooled','month_plan') AS level,
 signup_month, plan_code,
 COUNT(*) AS trial_customers, COUNTIF(converted_14d) AS converted_customers,
 COUNTIF(early_conversion) AS early_converted,
 COUNTIF(onboarding_started) AS onboarding_starters,
 COUNTIF(onboarding_completed) AS onboarding_completers,
 COUNTIF(lesson_starts>0) AS lesson_starters,
 COUNTIF(lesson_completions>0) AS lesson_completers,
 SUM(lesson_starts) AS lesson_start_events, SUM(lesson_completions) AS lesson_completion_events,
 SUM(lesson_active_days) AS active_day_total, SUM(sessions) AS session_total,
 SAFE_DIVIDE(COUNTIF(converted_14d),COUNT(*)) AS conversion_rate
FROM segments
GROUP BY GROUPING SETS ((feature,bucket,acquisition_channel),
 (feature,bucket,acquisition_channel,signup_month,plan_code))
ORDER BY level,feature,bucket,acquisition_channel,signup_month,plan_code;
