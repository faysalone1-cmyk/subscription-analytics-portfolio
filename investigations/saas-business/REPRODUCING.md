# Reproduce the investigation

## Route 1 — Review saved evidence without cloud access

Requirements: Python 3.11+ and this repository. No third-party Python packages or account credentials are needed.

From the repository root:

```bash
python3 investigations/saas-business/scripts/verify_saved_evidence.py
```

Expected: seven suites report PASS. They regenerate aggregate-output reconciliations, common-support/mix sensitivities and the acquisition funnel's descriptive decomposition in a disposable temporary copy. Published numerical evidence remains unchanged; only the deterministic suite-status file `results/offline_verification.json` is written back. Individual summary scripts, if run directly, write their own derived outputs and require deliberate review before replacing historical artifacts.

This confirms consistency of saved outputs and the reproducibility of reported transformations. It does not rerun SQL, refresh source data, establish causal effects, or prove that every source record is correct. Recorded live SQL assertions and independent mart comparisons are separate evidence.

## Route 2 — Re-execute SQL against an authorized warehouse

Use an existing authorized Google Cloud CLI installation with `bq` on PATH. The warehouse must contain the SkillSpring source data and dbt models; this investigation does not provision infrastructure or install software.

Required EU datasets: `skillspring_raw` and `skillspring_analytics`. SQL defaults to project `skillspring-analytics`; the optional runner replaces this project identifier for your own compatible warehouse. Existing project setup and data/model rebuild instructions are in the [main README](../../README.md), [source contract](../../docs/source-data-contract.md) and [metric dictionary](../../docs/metric-dictionary.md). Verify table availability first: sandbox objects can expire, and a current local model file alone is not proof of a built table.

Minimum source/model dependencies across the analyses:

- Raw: `customers`, `invoices`, `payment_attempts`, `refunds`.
- Analytics: `dim_customers`, `dim_plan_versions`, `fct_subscriptions`, `fct_subscription_events`, `fct_product_events`, `fct_subscription_mrr_monthly`, `int_invoice_payment_outcomes`.
- Independent controls: `mart_trial_to_paid_conversion`, `mart_customer_retention_90d`, `mart_customer_revenue_retention_monthly`.

Check schemas using `sql/00_schema_readiness.sql`. Analyses use raw cash-event sources directly where historical staging views were unavailable; rebuilding missing models follows the existing dbt workflow and is not performed automatically by the investigation scripts.

The provided runner executes an explicitly selected read-only analysis and writes normalized JSON to `results/reruns/`, leaving the checked-in evidence untouched:

```bash
python3 investigations/saas-business/scripts/run_warehouse_analysis.py --list
python3 investigations/saas-business/scripts/run_warehouse_analysis.py \
  --analysis acquisition_value --project skillspring-analytics
```

Repeat with `acquisition_funnel`, `onboarding`, `paid_engagement`, `payments`, `nonpayer_followup`, `churn`, `churn_validation`, `segments` and `segment_validation` as needed. The scripts use session temporary tables; no permanent analytical tables are created. Review BigQuery processing/billing estimates and limits in your environment before execution. Authentication and the cost of warehouse queries belong to the operator's project. Do not copy credential files into the repository.

If running manually, for example:

```bash
bq --project_id=skillspring-analytics --location=EU --format=json query \
  --use_legacy_sql=false --maximum_bytes_billed=2000000000 --max_rows=20000 \
  < investigations/saas-business/sql/05_payment_leakage_recovery.sql
```

BigQuery CLI script output can contain assertion/temporary-table messages before the final result array. The optional runner normalizes that result. The query processing limit applies to statements in scripts; it is not a forecast of the full investigation's cost.

A successful rerun on different source versions need not reproduce the original numbers. Record source/cutoff/schema changes and compare deliberately. Do not overwrite historical evidence or automatically replace the published conclusions. Saved-output suites intentionally check the original files; refreshing the case study requires a coordinated evidence/report review.

## Definitions that must stay fixed for comparison

| Analysis | Grain and time contract |
|---|---|
| Acquisition value | Customer; cash events in [signup, signup + 90 days), including zero-value customers |
| Acquisition funnel | Customer-first-trial diagnostic within acquisition windows; separate mature 14-day conversion check |
| Onboarding diagnostic | First trial; behavior before day-7 landmark, outcome through day 14; early converters excluded explicitly |
| Paid engagement | Earliest paid customer; week-one features, day-7 subscriber landmark, day-90 state and days-61–90 activity |
| Payment recovery | Invoice; voids excluded, governed five-day calendar maturity; retries aggregated before joining refunds |
| Churn | Opening-active customer-month; cancellation, past-due lapse and active-retained outcomes kept exclusive |
| Segments | Subscription-grain mature trial conversion; customer-grain first-paid retention, including early losses |

Source cutoff: 2026-07-01 UTC, exclusive. Product retention uses events strictly after day 60 through day 90 and before cutoff. Plan fields are initial/opening attributes, never future current-plan assignments. No current business freshness or production deployment is implied.


## Maintaining the review manifest

After intentional changes, run the seven saved-output suites, refresh the manifest, then inspect the diff and verify it:

```bash
python3 investigations/saas-business/scripts/verify_saved_evidence.py
python3 investigations/saas-business/scripts/refresh_release_manifest.py
python3 investigations/saas-business/scripts/verify_release.py
```

Refreshing hashes records current file bytes; it does not establish analytical correctness or authorize publication. Review the underlying changes before accepting an updated manifest. The dedicated investigation CI runs verification, never automatic hash refresh.


Primary aggregate JSON files use compact serialization to keep Git diffs manageable; their parsed values are unchanged. GitHub marks these machine-generated evidence files as generated. Review the SQL, findings and verification outputs, then use a JSON viewer or the Python summary scripts for detailed aggregate inspection.


### Cross-platform evidence integrity

GitHub runs can serialize recomputed floating-point summaries slightly differently from a local Python version even when all numerical tolerance checks pass. The master verifier therefore runs regeneration in a temporary copy. Release hashes still validate the exact published bytes; numerical checks still run independently. Do not refresh hashes automatically in CI or treat representation-only drift as changed business findings.
