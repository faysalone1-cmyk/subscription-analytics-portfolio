# SkillSpring SaaS business investigation

**Five business questions answered with BigQuery SQL, validated results and business recommendations.**

[Read the final business report](BUSINESS_REPORT.md) · [Reproduce the evidence](REPRODUCING.md) · [AI-assisted workflow](AI_ASSISTED_WORKFLOW.md) · [Final SQL review](REVIEW_NOTES.md)

This case study extends the existing SkillSpring dbt/BigQuery foundation. It uses deterministic generated EUR data for a fictional learning app, January 2025–June 2026. Findings demonstrate analytical judgement and modern agent-assisted execution; they are not actual commercial outcomes or causal estimates.

## Findings at a glance

| Business question | Result |
|---|---|
| Which acquisition cohorts create more customer value? | Referral EUR 56.42 vs paid social EUR 43.46 per acquired customer over 90 days; the difference is concentrated in trial-to-paid progression |
| What is associated with churn? | 3.73% monthly cancellation churn and 0.79% payment lapse; annual renewal exposure changes the plan comparison |
| What is recovered and what remains unpaid? | EUR 288,205.28 gross recovery after initial failure; EUR 155,258.16 mature unpaid |
| Does early engagement relate to retention? | Early lesson use is associated with later product activity, without a consistent subscription-retention gradient |
| Which customer segments differ? | Country/goal/device contrasts are relatively small; annual/monthly day-90 retention contrasts require renewal-context interpretation |

## What the repository demonstrates

- Business-question decomposition and explicit metric/population contracts.
- SQL across customer, subscription, lifecycle, product-event, invoice, payment and refund grains.
- Mature cohort windows, zero-value customers, historical state reconstruction, and safe aggregation before joins.
- Separation of cash, MRR, unpaid balance, payment lapse, cancellation, product retention and subscription retention.
- Independent reconciliation, mix sensitivity, small-cell/common-support reporting and honest interpretation limits.
- Working with an AI coding agent while preserving human review and responsibility.

## Five questions, seven analytical workstreams

| Question | Detailed findings | Executable SQL |
|---|---|---|
| Acquisition value | [90-day value](01-acquisition-cohort-findings.md), [funnel/plan mix](02-referral-paid-social-findings.md), [onboarding diagnostic](03-onboarding-engagement-findings.md) | [Value](sql/01_customer_value_90d.sql), [funnel](sql/02_referral_paid_social_funnel.sql), [onboarding](sql/03_onboarding_engagement.sql) |
| Churn | [Tenure, plan, channel and payment status](06-customer-churn-findings.md) | [Churn](sql/06_customer_churn.sql) |
| Payment leakage | [Unpaid balance and retry recovery](05-payment-leakage-recovery-findings.md) | [Recovery](sql/05_payment_leakage_recovery.sql) |
| Product behavior | [Early paid engagement and later retention](04-paid-engagement-retention-findings.md) | [Engagement](sql/04_paid_engagement_retention.sql) |
| Customer segments | [Country, learning goal, device and initial plan](07-customer-segment-findings.md) | [Segments](sql/07_customer_segments.sql) |

## Quick local verification

From the repository root, using Python 3.11+:

```bash
python3 investigations/saas-business/scripts/verify_saved_evidence.py
```

This runs seven saved-output reconciliation suites using only the Python standard library. The dedicated GitHub investigation workflow also checks the release manifest, Python syntax, JSON and local links. It does not query BigQuery or recreate the source data. The separate [warehouse reproduction path](REPRODUCING.md) requires authorized BigQuery access.

## Contents

- `BUSINESS_REPORT.md`: executive findings, priorities, recommendations and limitations.
- `sql/`: executable analyses and independent warehouse controls.
- `results/`: aggregate outputs, schema discovery and query evidence; no customer-level source extracts or credentials.
- `scripts/`: reproducible saved-output summaries and reconciliation.
- `AI_ASSISTED_WORKFLOW.md`: task direction, agent execution, review responsibilities and evidence.
- `PUBLISHING.md`: isolated review/publication scope and remaining manual review.
- `INVESTIGATION_PLAN.md`: original analytical design and progress trail; extensions are distinguished from completed work.

## Status

The five-question descriptive investigation is complete, and local saved-evidence verification passes. The final package is prepared for draft pull-request review; owner approval and merge remain pending. No 180-day LTV forecast, causal intervention estimate, production deployment, or realized commercial impact is claimed.

[Return to the main SkillSpring project](../../README.md).
