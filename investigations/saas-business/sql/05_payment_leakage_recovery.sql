-- Invoice-grain cash analysis, full dataset through 2026-06-30.
-- Maturity matches governed mart: DATE(issued_at)+5 <= 2026-06-30.
-- Never sum repeated failed attempt amounts as unique cash loss.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01');
CREATE TEMP TABLE invoices AS SELECT * FROM `skillspring-analytics.skillspring_raw.invoices` WHERE issued_at<cutoff;
CREATE TEMP TABLE attempts AS SELECT * FROM `skillspring-analytics.skillspring_raw.payment_attempts` WHERE attempted_at<cutoff;
CREATE TEMP TABLE refunds AS SELECT * FROM `skillspring-analytics.skillspring_raw.refunds` WHERE refunded_at<cutoff;
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT invoice_id) FROM invoices) AS 'Invalid invoice keys';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT payment_attempt_id) FROM attempts) AS 'Invalid attempt keys';
ASSERT (SELECT COUNT(*)=COUNT(DISTINCT refund_id) FROM refunds) AS 'Invalid refund keys';
ASSERT (SELECT COUNT(*) FROM attempts a LEFT JOIN invoices i USING(invoice_id) WHERE i.invoice_id IS NULL)=0 AS 'Orphan attempt';
ASSERT (SELECT COUNT(*) FROM refunds r LEFT JOIN attempts a USING(payment_attempt_id) WHERE a.payment_attempt_id IS NULL OR a.payment_status!='succeeded' OR r.refunded_at<a.attempted_at)=0 AS 'Invalid refund parent';
ASSERT (SELECT COUNTIF(currency_code IS NULL OR currency_code!='EUR' OR amount_due_minor_units IS NULL OR amount_due_minor_units<0 OR invoice_status NOT IN ('paid','open','uncollectible','void') OR invoice_status IS NULL) FROM invoices)=0 AS 'Invalid invoice metadata';
ASSERT (SELECT COUNT(*) FROM attempts a JOIN invoices i USING(invoice_id) WHERE a.currency_code IS DISTINCT FROM i.currency_code OR a.amount_attempted_minor_units IS DISTINCT FROM i.amount_due_minor_units OR a.attempted_at<i.issued_at OR a.attempt_number<1 OR a.attempt_number IS NULL OR a.payment_status IS NULL OR a.payment_status NOT IN ('succeeded','failed') OR (a.payment_status='failed' AND a.failure_reason IS NULL))=0 AS 'Attempt contract violation';
ASSERT (SELECT COUNTIF(currency_code IS NULL OR currency_code!='EUR' OR amount_refunded_minor_units IS NULL OR amount_refunded_minor_units<0) FROM refunds)=0 AS 'Invalid refunds';
CREATE TEMP TABLE attempt_summary AS
SELECT invoice_id,COUNT(*) AS attempt_count,COUNT(DISTINCT attempt_number) AS distinct_attempt_numbers,
 MAX(attempt_number) AS max_attempt_number,COUNTIF(payment_status='failed') AS failed_attempts,
 COUNTIF(payment_status='succeeded') AS successful_attempts,
 SUM(IF(payment_status='succeeded',amount_attempted_minor_units,0)) AS collected_minor,
 MIN(IF(payment_status='succeeded',attempted_at,NULL)) AS succeeded_at,
 MAX(IF(payment_status='succeeded',attempt_number,NULL)) AS success_number,
 MIN(attempted_at) AS first_attempt_at,MAX(attempted_at) AS last_attempt_at
FROM attempts GROUP BY invoice_id;
ASSERT (SELECT COUNTIF(successful_attempts>1 OR distinct_attempt_numbers!=attempt_count OR max_attempt_number!=attempt_count OR (successful_attempts=1 AND max_attempt_number!=success_number)) FROM attempt_summary)=0 AS 'Attempt ordering/uniqueness violation';
CREATE TEMP TABLE first_attempt AS SELECT invoice_id,payment_status AS first_status,failure_reason AS first_failure_reason FROM attempts WHERE attempt_number=1;
CREATE TEMP TABLE refund_summary AS SELECT a.invoice_id,SUM(r.amount_refunded_minor_units) AS refunded_minor FROM refunds r JOIN attempts a USING(payment_attempt_id) GROUP BY a.invoice_id;
CREATE TEMP TABLE outcomes AS
SELECT i.*,COALESCE(a.attempt_count,0) AS attempt_count,COALESCE(a.failed_attempts,0) AS failed_attempts,
 COALESCE(a.successful_attempts,0) AS successful_attempts,
 COALESCE(a.collected_minor,0) AS collected_minor,COALESCE(r.refunded_minor,0) AS refunded_minor,
 a.success_number,a.succeeded_at,a.first_attempt_at,a.last_attempt_at,
 f.first_status,f.first_failure_reason,
 DATE_ADD(DATE(i.issued_at),INTERVAL 5 DAY)<=DATE('2026-06-30') AS mature,
 COALESCE(f.first_status='failed' AND a.successful_attempts=1,FALSE) AS recovered,
 COALESCE(f.first_status='succeeded',FALSE) AS first_success,
 i.amount_due_minor_units-COALESCE(a.collected_minor,0) AS unpaid_minor,
 c.acquisition_channel,p.billing_interval,p.plan_code
FROM invoices i LEFT JOIN attempt_summary a USING(invoice_id)
LEFT JOIN first_attempt f USING(invoice_id) LEFT JOIN refund_summary r USING(invoice_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(subscription_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_customers` c USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.dim_plan_versions` p ON i.plan_version_id=p.plan_version_id;
ASSERT (SELECT COUNT(*) FROM outcomes)=(SELECT COUNT(*) FROM invoices) AS 'Invoice fanout';
ASSERT (SELECT COUNTIF(acquisition_channel IS NULL OR plan_code IS NULL OR collected_minor>amount_due_minor_units OR refunded_minor>collected_minor OR (invoice_status='paid')!=(successful_attempts=1) OR (invoice_status='void' AND attempt_count>0)) FROM outcomes)=0 AS 'Outcome or ownership violation';
ASSERT (SELECT COUNT(*) FROM outcomes o FULL JOIN `skillspring-analytics.skillspring_analytics.int_invoice_payment_outcomes` m USING(invoice_id) WHERE o.invoice_id IS NULL OR m.invoice_id IS NULL OR o.collected_minor IS DISTINCT FROM m.amount_collected_minor_units OR o.refunded_minor IS DISTINCT FROM m.total_refunded_minor_units OR o.invoice_status IS DISTINCT FROM m.invoice_status)=0 AS 'Invoice outcome model reconciliation';
CREATE TEMP TABLE eligible AS SELECT * FROM outcomes WHERE mature AND invoice_status!='void';
ASSERT (SELECT SUM(amount_due_minor_units)=SUM(collected_minor)+SUM(unpaid_minor) FROM eligible) AS 'Billed cash bridge';
ASSERT (SELECT SUM(IF(first_status='failed',amount_due_minor_units,0))=SUM(IF(recovered,collected_minor,0))+SUM(IF(first_status='failed',unpaid_minor,0)) FROM eligible) AS 'Failed-exposure bridge';
CREATE TEMP TABLE segment_aggregates AS
WITH slices AS (
 SELECT *, 'overall' AS segment_type,'all mature non-void' AS segment FROM eligible
 UNION ALL SELECT *, 'channel',acquisition_channel FROM eligible
 UNION ALL SELECT *, 'billing_interval',billing_interval FROM eligible
 UNION ALL SELECT *, 'initial_failure_reason',COALESCE(first_failure_reason,'[no initial failure]') FROM eligible
 UNION ALL SELECT *, 'invoice_status',invoice_status FROM eligible
 UNION ALL SELECT *, 'issue_month',CAST(DATE_TRUNC(DATE(issued_at),MONTH) AS STRING) FROM eligible
)
SELECT segment_type,segment,COUNT(*) AS invoices,COUNTIF(collected_minor>0) AS collected_invoices,
 COUNTIF(first_success) AS first_success_invoices,COUNTIF(first_status='failed') AS initially_failed_invoices,
 COUNTIF(recovered) AS recovered_invoices,COUNTIF(unpaid_minor>0) AS unpaid_invoices,
 COUNTIF(attempt_count=0) AS invoices_without_attempt,
 SUM(amount_due_minor_units)/100.0 AS billed_eur,SUM(collected_minor)/100.0 AS collected_eur,
 SUM(refunded_minor)/100.0 AS refunded_eur,SUM(collected_minor-refunded_minor)/100.0 AS net_cash_eur,
 SUM(IF(first_success,collected_minor,0))/100.0 AS first_success_cash_eur,
 SUM(IF(first_status='failed',amount_due_minor_units,0))/100.0 AS initially_failed_eur,
 SUM(IF(recovered,collected_minor,0))/100.0 AS recovered_gross_eur,
 SUM(IF(recovered,refunded_minor,0))/100.0 AS recovered_refunds_eur,
 SUM(unpaid_minor)/100.0 AS unpaid_eur,
 SAFE_DIVIDE(COUNTIF(recovered),COUNTIF(first_status='failed')) AS recovery_rate_count,
 SAFE_DIVIDE(SUM(IF(recovered,collected_minor,0)),SUM(IF(first_status='failed',amount_due_minor_units,0))) AS recovery_rate_amount
FROM slices GROUP BY segment_type,segment;
SELECT
 ARRAY(SELECT AS STRUCT * FROM segment_aggregates ORDER BY segment_type,segment) AS segments,
 ARRAY(SELECT AS STRUCT attempt_number,COUNT(*) AS attempts,COUNTIF(payment_status='succeeded') AS successes,
 SUM(IF(payment_status='succeeded',amount_attempted_minor_units,0))/100.0 AS recovered_or_collected_eur,
 SAFE_DIVIDE(COUNTIF(payment_status='succeeded'),COUNT(*)) AS conditional_success_rate
 FROM attempts a JOIN eligible i USING(invoice_id) GROUP BY attempt_number ORDER BY attempt_number) AS attempt_performance,
 ARRAY(SELECT AS STRUCT success_number,COUNT(*) AS recovered_invoices,
 AVG(TIMESTAMP_DIFF(succeeded_at,first_attempt_at,MINUTE))/1440.0 AS mean_days_from_first_attempt,
 SUM(collected_minor)/100.0 AS recovered_eur
 FROM eligible WHERE recovered GROUP BY success_number ORDER BY success_number) AS recovery_timing,
 ARRAY(SELECT AS STRUCT mature,invoice_status,COUNT(*) AS invoices,SUM(amount_due_minor_units)/100.0 AS billed_eur,
 SUM(unpaid_minor)/100.0 AS unpaid_eur,SUM(collected_minor)/100.0 AS collected_eur
 FROM outcomes GROUP BY mature,invoice_status ORDER BY mature,invoice_status) AS coverage,
 ARRAY(SELECT AS STRUCT attempt_count,invoice_status,COUNT(*) AS unpaid_invoices,SUM(unpaid_minor)/100.0 AS unpaid_eur,
 COUNTIF(due_at<cutoff) AS past_due_invoices
 FROM eligible WHERE unpaid_minor>0 GROUP BY attempt_count,invoice_status ORDER BY attempt_count,invoice_status) AS unpaid_attempt_coverage;
