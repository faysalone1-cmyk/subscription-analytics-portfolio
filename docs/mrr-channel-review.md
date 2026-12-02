# MRR by Acquisition Channel Review

Review date: 2026-11-17

## Grain and method

`mart_subscription_mrr_by_channel` reports one row per calendar month and
customer acquisition channel. It uses the existing subscription-month MRR
snapshot for ending balances and assigns lifecycle movement amounts to the
customer's acquisition channel. The channel set is crossed with all reporting
months so zero-activity segments remain explicit. Beginning MRR is the prior
month's ending balance within channel.

The bridge preserves the portfolio rules: new MRR from trial conversions,
expansion and contraction from plan changes, signed active-to-past-due and
recovery adjustments, and churn only from active-to-canceled transitions.
Annual prices are monthlyized using the plan version effective at the event.

## Validation evidence

`dbt build --select mart_subscription_mrr_by_channel` created the table with
108 month/channel rows and passed 17 attached data tests plus the model:
`PASS=18 WARN=0 ERROR=0 SKIP=0 NO-OP=0`. The build processed 25.1 MiB. The
singular reconciliation independently aggregates channel balances and
movements to month and compares all counts, bridge components, ending MRR, and
ARR with `mart_subscription_mrr_monthly`. It also checks each channel bridge,
ARR arithmetic, active-count bounds, and duplicate keys. All checks passed.

The result covers 18 months, six acquisition channels, and 438,205
subscription-month rows (180,485 active). No channel-month bridge had a
nonzero residual above EUR 0.000001. Channel totals reproduce every
portfolio-wide month and component.

## Interpretation and limitations

- Acquisition channel is a fixed customer attribute, not the channel that
  caused a later upgrade, recovery, or cancellation.
- The data is deterministic synthetic EUR activity through 2026-06-30.
- Segment reporting does not establish causal channel performance; acquisition
  mix and cohort maturity should be considered before comparing channels.
- The build validates the current full-refresh table, not incremental updates
  or production freshness monitoring.
