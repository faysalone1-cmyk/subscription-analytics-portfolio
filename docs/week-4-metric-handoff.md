# Week 4 Metric Governance Handoff

Review date: 2026-12-02

## Current position

Week 4 metric work is implemented and validated against the deterministic synthetic dataset through 2026-06-30:

- `mart_subscription_mrr_monthly` provides a portfolio-wide MRR bridge and ARR. All 18 monthly bridge residuals are zero; ARR equals 12 × ending MRR.
- `mart_payment_health_monthly` reports invoice collection, first-attempt success, recovery, and refunds at invoice-month × channel grain. Its independent controls returned zero violations.
- `mart_trial_to_paid_conversion` uses the approved mature 14-day subscription window and excludes reactivations; independent event reconciliation passed.
- `mart_subscription_mrr_by_channel` reconciles all channel movement components to the portfolio bridge.
- `mart_customer_retention_90d` reports mature customer cohorts; independent customer-count/rate and bounds checks passed.
- `mart_onboarding_activation` measures customer completion within seven elapsed days from the first onboarding start, with a mature denominator. Faisal confirmed the seven-day window on 2026-12-02.
- `mart_customer_revenue_retention_monthly` reports approved opening-cohort GRR, NRR, and logo churn. Its selected build created 17 month transitions, processed 17.6 MiB, and passed eight attached tests. Independent reconciliation returned zero violations. The full marts test selection passed 189/189 with no warnings or errors.

The customer retention portfolio-wide weighted rates are GRR 94.67%, NRR 95.80%, and logo churn excluding past-due 3.73%. The active-MRR GRR/NRR contract counts active-to-past-due as an active-MRR loss and reports payment lapses separately. Full definitions, counts, and limitations are in `docs/retention-rate-feasibility.md` and `docs/metric-dictionary.md`.

These are reproducible analytics examples on synthetic EUR data. They do not establish live product performance, incremental-model behavior, or freshness monitoring.

## Validation evidence

- `dbt parse --no-partial-parse` passed with 23 models, 273 declared data tests, and 9 sources.
- `dbt build --select mart_customer_revenue_retention_monthly` created the table with 17 rows; all eight attached tests passed (`PASS=9 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=9`).
- `dbt test --select path:models/marts` passed all 189 selected tests (`PASS=189 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=189`).
- Independent BigQuery reconciliation for the new customer-month retention mart returned zero violations.
- `git diff --cached --check` passed after removing one trailing-space issue.

## Remaining Week 4 work

1. Review the complete staged diff for scope, documentation consistency, and repository hygiene.
2. Prepare and review the Week 4 pull request.
3. Begin Week 5 Python analysis after the Week 4 handoff is closed.

No new focused hours were reported in this session; the last confirmed cumulative effort remains 50 hours 40 minutes.
