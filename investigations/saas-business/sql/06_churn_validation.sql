-- Independent comparison with governed mart and lifecycle-history reconstruction.
CREATE TEMP TABLE latest AS
SELECT f.snapshot_month,f.subscription_id,e.subscription_event_id,e.to_status,e.event_at
FROM `skillspring-analytics.skillspring_analytics.fct_subscription_mrr_monthly` f
JOIN `skillspring-analytics.skillspring_analytics.fct_subscription_events` e USING(subscription_id)
WHERE f.snapshot_month<=DATE('2026-06-01')
 AND e.event_at<TIMESTAMP(DATE_ADD(f.snapshot_month,INTERVAL 1 MONTH))
QUALIFY ROW_NUMBER() OVER(PARTITION BY f.snapshot_month,f.subscription_id ORDER BY e.event_at DESC,e.event_sequence DESC,e.subscription_event_id DESC)=1;
ASSERT (SELECT COUNT(*) FROM `skillspring-analytics.skillspring_analytics.fct_subscription_mrr_monthly` f
 LEFT JOIN latest e USING(snapshot_month,subscription_id)
 WHERE f.snapshot_month<=DATE('2026-06-01') AND (e.subscription_event_id IS DISTINCT FROM f.last_subscription_event_id
 OR e.to_status IS DISTINCT FROM f.subscription_status OR e.event_at IS DISTINCT FROM f.last_lifecycle_event_at))=0 AS 'Snapshot disagrees with lifecycle history';
SELECT ARRAY(SELECT AS STRUCT reporting_month,observed_opening_customer_count,
 missing_ending_snapshot_count,observed_opening_mrr_eur,
 payment_lapse_customer_count,canceled_logo_loss_candidate_count,
 other_zero_active_status_count,grr_active_mrr,nrr_active_mrr
 FROM `skillspring-analytics.skillspring_analytics.mart_customer_revenue_retention_monthly`
 WHERE reporting_month<=DATE('2026-06-01') ORDER BY reporting_month) AS governed_months,
 (SELECT COUNT(*) FROM latest) AS independently_reconstructed_snapshot_rows;
