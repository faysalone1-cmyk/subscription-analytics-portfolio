# 90-Day Customer Retention Mart Review

## Metric and grain

`mart_customer_retention_90d` reports one row per first paid-start month and
customer acquisition channel. Each customer is assigned to their earliest
observed paid start so that a customer with multiple subscriptions is counted
once. The denominator includes only customers whose 90-day observation period
is complete by the 2026-06-30 cutoff. A customer is retained when at least one
`lesson_started` or `lesson_completed` event occurs after day 60 and through
day 90, inclusive of the day-90 timestamp. Onboarding events and current
subscription status do not define retention.

## Validation evidence — 2026-11-18

- `dbt parse --no-partial-parse` passed with 21 models, 258 data tests, and 9 sources.
- Selected BigQuery build created 96 cohort-channel rows and processed 68 MiB.
- The model and seven attached data tests passed: `PASS=8 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=8`.
- Independent query: [`sql/validation/customer_retention_90d_validation.sql`](../sql/validation/customer_retention_90d_validation.sql).
- Distinct customer count/rate reconciliation and mart key/rate bounds each returned zero violations.
- The mart contains 20,988 eligible customers and 17,292 retained customers; the count-weighted rate is 82.39%.

## Interpretation and limitations

This is a descriptive result on deterministic synthetic data. It measures
lesson activity during the defined window, not uninterrupted subscription,
causal product impact, or retention beyond day 90. The earliest observed paid
start is used as the customer cohort anchor. The reporting cutoff controls
both denominator maturity and qualifying event observation.
