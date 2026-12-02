# Trial-to-Paid Conversion Review

Review date: 2026-11-16

## Definition and grain

`mart_trial_to_paid_conversion` reports one row per trial-start month and
acquisition channel. The unit counted is a subscription instance, not a
customer. The denominator includes only trial starts whose full 14-day
observation window ended by the 2026-06-30 cutoff. A first `trial_converted`
lifecycle event from `trialing` to `active` is a conversion when it occurs no
earlier than trial start and no later than 14 elapsed days after trial start;
exactly 14 days is included. Later reactivations do not count as conversions.

## Validation evidence

The selected dbt build created the table with 108 cohort/channel rows and
passed the model plus seven data tests: `PASS=8 WARN=0 ERROR=0 SKIP=0 NO-OP=0`
in 6.32 seconds, processing 8.2 MiB. The singular test independently derives
cohort values from eligible subscription rows and lifecycle conversion events,
compares `paid_started_at` to the first event timestamp, and checks rate bounds
and duplicate cohort keys.

The separate query
[`sql/validation/trial_conversion_validation.sql`](../sql/validation/trial_conversion_validation.sql)
returned zero violations for all three controls: cohort totals/rates against
lifecycle events, mart key and rate bounds, and paid-start/event timestamp
alignment.

Across 18 months and six acquisition channels, there were 45,531 eligible
trial subscriptions and 25,590 conversions, for a count-weighted rate of
56.20%. The weighted rate is calculated from total conversions divided by
total eligible trials, not by averaging cohort rates.

## Limitations

- Results describe deterministic synthetic data, not a live product.
- Cohorts use acquisition channel recorded for the customer.
- Trial maturity is evaluated against the fixed 2026-06-30 reporting cutoff.
- The mart validates the current full-refresh output; it does not validate
  incremental processing or operational freshness.
- Conversion does not mean customer-level conversion: customers with multiple
  subscription instances may contribute multiple trials.
