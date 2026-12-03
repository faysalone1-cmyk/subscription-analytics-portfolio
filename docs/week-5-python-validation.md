# Week 5 Python Metric Validation

Run date: 2026-12-02
Reporting cutoff: exclusive `2026-07-01 00:00:00 UTC`
Status: first Week 5 validation slice complete

## Purpose

`scripts/validate_week5_metrics.py` reads modeled BigQuery inputs, recomputes
three governed metrics in pandas and NumPy, and compares the results with their
published dbt marts. It exits with status 1 when a metric differs beyond its
tolerance or when reporting groups do not match. It only reads warehouse
tables.

## Reproduce

Install the pinned dependencies with `python -m pip install -r
requirements-analysis.txt`. Set `GOOGLE_CLOUD_PROJECT` to the project holding
the EU datasets and ensure Application Default Credentials can access them.
The local Cloud SDK config under `.tools/gcloud-config` is ignored by Git; the
script detects its ADC file when no explicit `GOOGLE_APPLICATION_CREDENTIALS`
is set.

```bash
GOOGLE_CLOUD_PROJECT=skillspring-analytics \
  ./.venv/bin/python scripts/validate_week5_metrics.py
```

The project ID can differ by environment. `BIGQUERY_DATASET` can override the
default `skillspring_analytics` dataset.

## Independent calculations

1. **Monthly active subscriptions, ending MRR, and ARR:** group
   `fct_subscription_mrr_monthly` by snapshot month in pandas, count eligible
   subscriptions, sum eligible MRR, and calculate ARR as twelve times MRR.
   Compare all three values to `mart_subscription_mrr_monthly`.
2. **Trial-to-paid conversion:** join subscriptions, customers, and lifecycle
   events; retain trials with a complete 14-day observation window; apply the
   first qualifying trial-conversion event; and aggregate eligible and
   converted subscriptions by trial month and acquisition channel.
3. **90-day retention:** assign each customer to their earliest paid start,
   retain starts with a complete 90-day window, and count customers with a
   lesson start or completion strictly after day 60 through day 90. Aggregate
   eligible and retained customers by paid-start month and acquisition channel.

For all three comparisons, counts and group keys must match exactly. Currency
and rate values use an absolute tolerance of `1e-8`. A passing result means the
Python implementation reproduces the mart from the same modeled inputs; it is
not a separate source-data lineage or proof that upstream raw data is correct.

## Captured result

Command completed successfully with exit code 0. All checks passed:

| Metric | Groups checked | Unmatched groups or values | Maximum absolute difference |
| --- | ---: | ---: | --- |
| Monthly active subscriptions, ending MRR, and ARR | 18 | 0 | Counts 0; MRR EUR `5.82e-11`; ARR EUR `4.66e-10` |
| Mature 14-day trial-to-paid conversion | 108 | 0 | Counts 0; rate 0 |
| 90-day paid-start customer retention | 96 | 0 | Counts 0; rate 0 |

The output is generated as JSON by the script. BigQuery Storage API was not
required; the client used the standard REST result path.

## Local comparison tests

Four `unittest` cases cover exact matches, values inside tolerance, values
outside tolerance, and missing reporting groups. Run them without BigQuery
credentials:

```bash
python -m unittest discover -s scripts/tests -p 'test_*.py'
```

All four cases passed locally. The credential-free GitHub Actions workflow now
runs this suite on pull requests as well as installing the pinned analysis
dependencies.

## Limitations and next work

The synthetic dataset is deterministic and ends on 2026-06-30. These checks
reimplement metric logic over the same warehouse facts and compare it to dbt
aggregations, so they can catch transformation and aggregation drift but cannot
detect errors shared by the modeled inputs and marts. The next Week 5 slice is
a segmented retention or funnel investigation with a chart, quantified
findings, and a decision-focused write-up.
