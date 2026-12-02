# Monthly Payment Health Review

Review date: 2026-11-12
Status: Implemented and validated in the authenticated EU BigQuery project

## Purpose and grain

`mart_payment_health_monthly` reports one row per invoice issue month and customer acquisition channel. It aggregates from `int_invoice_payment_outcomes` after attempt and refund activity has been reduced to one row per invoice. Payment-attempt rows are not counted as invoices. The source population is synthetic EUR activity through 2026-06-30.

## Metric rules reviewed

- **Mature collection:** paid, non-void invoices issued at least five full days before the 2026-06-30 cutoff divided by all mature, non-void invoices.
- **First-attempt success:** invoices paid on their first attempt divided by non-void invoices with at least one attempt. This operational rate does not require the five-day maturity window.
- **Mature recovery:** invoices recovered after failed attempts divided by mature, non-void invoices with at least one failed attempt.
- **Invoice refund rate:** collected, non-void invoices with a refund divided by collected, non-void invoices; a partial refund counts once.
- **Refund amount rate:** refunded EUR divided by gross collected EUR for collected, non-void invoices.

Full-period rates use summed numerators and denominators. They are not unweighted averages of month or channel percentages.

## Validation evidence

The selected authenticated dbt build created one table with 108 month/channel rows. All 15 attached data tests passed: `PASS=16 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=16`, in 9.63 seconds, processing 12.9 MiB.

The independent query [`sql/validation/payment_health_monthly_validation.sql`](../sql/validation/payment_health_monthly_validation.sql) reconstructs attempt outcomes from `stg_payment_attempts` and refunds from `stg_refunds`, then compares that result to the published mart. All three controls returned zero violations:

| Control | Result |
|---|---:|
| Month/channel coverage compared with invoice outcomes | 0 violations |
| Invoice-level metric and rate reconciliation | 0 violations |
| Duplicate month/channel keys | 0 violations |

The mart covers 128,633 invoices over 18 months and six channels. Full-period weighted results are 96.52% mature collection (122,103 / 126,500), 89.99% first-attempt success, 65.32% mature recovery, 2.87% invoice refund rate, and 2.31% refund amount rate.

## Limitations and interpretation

- These results describe the project's deterministic synthetic data, not a live company's payment performance.
- Cohorts are assigned by invoice issue date, even when a retry, collection, or refund happens later.
- Invoices issued within five days of the data cutoff are omitted from mature collection and recovery denominators; the first-attempt rate uses its own attempted-invoice denominator.
- The query verifies the current full-refresh result. It does not establish incremental-model behavior or production freshness monitoring.
- Channel comparisons should include denominators; small groups can be noisy. Portfolio-wide rates are weighted ratios, not averages of channel rates.

## Reproduction

From the repository root, with the local dbt environment and Google Application Default Credentials configured:

```bash
dbt build \
  --project-dir dbt \
  --profiles-dir .tools/dbt \
  --select mart_payment_health_monthly

bq query \
  --location=EU \
  --use_legacy_sql=false \
  --maximum_bytes_billed=2000000000 \
  < sql/validation/payment_health_monthly_validation.sql
```

Credential files, local profiles, generated data, and virtual environments are excluded from the repository.
