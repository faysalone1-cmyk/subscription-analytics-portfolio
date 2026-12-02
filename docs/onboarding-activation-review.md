# Onboarding Activation Mart Review

## Working definition and grain

`mart_onboarding_activation` counts each customer once at their earliest
`onboarding_started` event. It groups customers by onboarding-start month and
the platform recorded on that first start. A customer is activated if an
`onboarding_completed` event occurs strictly after the start and no later than
seven elapsed days afterward. The denominator includes only customers with a
complete seven-day observation window by the 2026-06-30 data cutoff.

The seven-day window is a proposed working assumption, not an approved Product
policy. The mart and evidence validate that definition so it can be reviewed;
the metric should not be presented as a governed KPI until the owner approves
the window.

## Validation evidence — 2026-11-30

- `dbt parse --no-partial-parse` passed with 22 models, 265 data tests, and 9 sources.
- Selected BigQuery build created 54 month/platform rows and processed 103.2 MiB.
- The model and seven attached data tests passed: `PASS=8 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=8`.
- Independent query: [`sql/validation/onboarding_activation_validation.sql`](../sql/validation/onboarding_activation_validation.sql).
- Customer count/rate reconciliation and rate/count-bound checks both returned zero violations.
- The mart contains 44,432 eligible customers and 18,309 activated customers; the count-weighted rate under the proposed window is 41.21%.

## Interpretation and limitations

The metric is descriptive of deterministic synthetic data and the defined
observation cutoff. It counts completion, not downstream engagement, paid
conversion, or causal onboarding impact. Repeat onboarding sessions do not
create extra customer rows; only first start and first qualifying completion
are relevant.
