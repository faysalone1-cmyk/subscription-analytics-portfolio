-- Reproduce the acquisition-anchored non-payer group; classify invoices without
-- assuming that every missing collection is failed payment or permanent loss.
DECLARE cutoff TIMESTAMP DEFAULT TIMESTAMP('2026-07-01');
CREATE TEMP TABLE eligible AS
SELECT customer_id,acquisition_channel,signup_at,TIMESTAMP_ADD(signup_at,INTERVAL 90 DAY) AS window_end
FROM `skillspring-analytics.skillspring_analytics.dim_customers`
WHERE acquisition_channel IN ('referral','paid_social') AND TIMESTAMP_ADD(signup_at,INTERVAL 90 DAY)<=cutoff;
CREATE TEMP TABLE payments AS
SELECT p.*,s.customer_id FROM `skillspring-analytics.skillspring_raw.payment_attempts` p
JOIN `skillspring-analytics.skillspring_raw.invoices` i USING(invoice_id)
JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(subscription_id)
WHERE p.payment_status='succeeded' AND i.invoice_status!='void' AND p.attempted_at<cutoff;
CREATE TEMP TABLE nonpayers AS
SELECT c.*,
 (SELECT MIN(s.paid_started_at) FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions` s
 WHERE s.customer_id=c.customer_id AND s.trial_started_at>=c.signup_at AND s.trial_started_at<c.window_end
 AND s.paid_started_at>=s.trial_started_at AND s.paid_started_at<c.window_end) AS first_in_window_paid_at
FROM eligible c
WHERE EXISTS(SELECT 1 FROM `skillspring-analytics.skillspring_analytics.fct_subscriptions` s
 WHERE s.customer_id=c.customer_id AND s.trial_started_at>=c.signup_at AND s.trial_started_at<c.window_end
 AND s.paid_started_at>=s.trial_started_at AND s.paid_started_at<c.window_end)
AND NOT EXISTS(SELECT 1 FROM payments p WHERE p.customer_id=c.customer_id AND p.attempted_at>=c.signup_at AND p.attempted_at<c.window_end);
CREATE TEMP TABLE diagnoses AS
SELECT c.*,
 COUNTIF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.invoice_status!='void') AS in_window_invoices,
 COUNTIF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.invoice_status!='void' AND i.failed_attempt_count>0) AS failed_in_window_invoices,
 SUM(IF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.invoice_status!='void',CAST(i.amount_due_minor_units AS NUMERIC),CAST(0 AS NUMERIC)))/100 AS in_window_billed_eur,
 COUNTIF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.invoice_status!='void' AND i.attempt_count=0) AS invoices_without_attempt,
 COUNTIF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.successful_attempted_at>=c.window_end AND i.successful_attempted_at<cutoff) AS later_collected_invoices,
 MIN(IF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.failed_attempt_count>0,i.first_attempted_at,NULL)) AS first_failed_at,
 COUNTIF(i.issued_at>=c.signup_at AND i.issued_at<c.window_end AND i.invoice_status='uncollectible') AS marked_uncollectible_invoices
FROM nonpayers c LEFT JOIN `skillspring-analytics.skillspring_analytics.fct_subscriptions` s USING(customer_id)
LEFT JOIN `skillspring-analytics.skillspring_analytics.int_invoice_payment_outcomes` i USING(subscription_id)
GROUP BY c.customer_id,c.acquisition_channel,c.signup_at,c.window_end,c.first_in_window_paid_at;
SELECT acquisition_channel,COUNT(*) AS nonpaying_paid_start_customers,
 COUNTIF(in_window_invoices=0) AS no_invoice_in_window_customers,
 COUNTIF(failed_in_window_invoices>0) AS customers_with_failed_invoice,
 COUNTIF(invoices_without_attempt>0) AS customers_with_unattempted_invoice,
 COUNTIF(later_collected_invoices>0) AS customers_collected_after_90d,
 COUNTIF(marked_uncollectible_invoices>0) AS customers_marked_uncollectible,
 COUNTIF(TIMESTAMP_DIFF(window_end,first_in_window_paid_at,HOUR)<120) AS paid_start_less_than_5d_before_window_end,
 SUM(in_window_billed_eur) AS billed_in_window_eur
FROM diagnoses GROUP BY acquisition_channel ORDER BY acquisition_channel;
