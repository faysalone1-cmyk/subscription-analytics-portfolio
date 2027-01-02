-- Independent governed mart counts: preserve each metric's native population.
SELECT
 ARRAY(SELECT AS STRUCT trial_start_month AS cohort_month,acquisition_channel,
 eligible_trial_count AS eligible,converted_trial_count AS converted
 FROM `skillspring-analytics.skillspring_analytics.mart_trial_to_paid_conversion`
 ORDER BY cohort_month,acquisition_channel) AS conversion,
 ARRAY(SELECT AS STRUCT paid_start_month AS cohort_month,acquisition_channel,
 eligible_paid_start_customer_count AS eligible,retained_customer_count AS retained
 FROM `skillspring-analytics.skillspring_analytics.mart_customer_retention_90d`
 ORDER BY cohort_month,acquisition_channel) AS product;
