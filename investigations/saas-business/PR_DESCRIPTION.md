# Add five-question SaaS business investigation

The existing warehouse models expose metrics, but the portfolio needs a reviewable business investigation connecting them to decisions. This change adds acquisition value, churn, payment leakage/recovery, early paid engagement and customer-segment analyses with executable SQL, saved aggregate outputs and a consolidated business report.

## Findings and scope

- Acquisition: referral generates EUR 56.42 versus EUR 43.46 observed 90-day net cash per acquired customer; the difference is concentrated in trial-to-paid progression.
- Payments: EUR 288,205.28 gross recovered after initial failure; EUR 155,258.16 mature unpaid.
- Churn: cancellation loss is 3.73% per opening-active customer-month, with payment lapses reported separately and annual renewal exposure explicit.
- Product/segments: early lessons are associated with later activity, without a consistent subscription-retention gradient; segment differences are descriptive.

The report distinguishes cash from MRR, fixed-window value from full LTV, subscription state from product activity, and generated patterns from causal or realized commercial impact. The AI-assisted workflow and selected-SQL review are documented.

## Validation

- All seven offline saved-output reconciliation suites passed locally.
- Release manifest, Python syntax, JSON and local links passed review.
- Added a credential-free investigation workflow to run those checks in CI.
- Historical live query evidence includes cash bridges, lifecycle-state reconstruction, all 17 monthly churn cohorts, and 108 conversion plus 96 product-retention cells reconciled to governed marts. Warehouse SQL was not rerun for PR preparation.

Scope is the investigation folder, root README navigation, investigation CI and generated-evidence diff attributes. Unrelated dashboard/AI-cost/source changes are excluded. This is a draft for owner review; no merge or commercial intervention is requested.
