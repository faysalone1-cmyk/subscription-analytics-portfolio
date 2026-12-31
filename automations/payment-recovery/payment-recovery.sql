DECLARE cutoff DATE DEFAULT
  DATE('{{ $json.reporting_cutoff }}');

DECLARE maturity_days INT64 DEFAULT
  CAST('{{ $json.maturity_days }}' AS INT64);

DECLARE comparison_days INT64 DEFAULT
  CAST('{{ $json.comparison_days }}' AS INT64);

DECLARE latest_eligible_date DATE DEFAULT
  DATE_SUB(
    DATE_SUB(cutoff, INTERVAL 1 DAY),
    INTERVAL maturity_days DAY
  );

-- The source contains outcomes through June 2026.
ASSERT cutoff = DATE '2026-07-01'
  AS 'This source supports the July 1 snapshot cutoff.';

ASSERT maturity_days >= 5 AND comparison_days > 0
  AS 'Use at least 5 maturity days and a positive comparison window.';

WITH periods AS (
  SELECT
    'current' AS period,
    DATE_SUB(
      latest_eligible_date,
      INTERVAL (comparison_days - 1) DAY
    ) AS period_start,
    latest_eligible_date AS period_end

  UNION ALL

  SELECT
    'previous',
    DATE_SUB(
      latest_eligible_date,
      INTERVAL (2 * comparison_days - 1) DAY
    ),
    DATE_SUB(
      latest_eligible_date,
      INTERVAL comparison_days DAY
    )
),

counts AS (
  SELECT
    p.period,
    p.period_start,
    p.period_end,
    COUNT(i.invoice_id) AS eligible_invoices,
    COUNTIF(i.failed_attempt_count > 0) AS failed_invoices,
    COUNTIF(i.is_recovered_payment) AS recovered_invoices
  FROM periods AS p
  LEFT JOIN
    `YOUR_GCP_PROJECT_ID.skillspring_analytics.int_invoice_payment_outcomes` AS i
    ON DATE(i.issued_at) BETWEEN p.period_start AND p.period_end
    AND i.invoice_status != 'void'
  GROUP BY p.period, p.period_start, p.period_end
)

SELECT
  *,
  failed_invoices - recovered_invoices AS unrecovered_invoices,
  SAFE_DIVIDE(
    recovered_invoices,
    failed_invoices
  ) AS payment_recovery_rate
FROM counts
ORDER BY period_start DESC;
