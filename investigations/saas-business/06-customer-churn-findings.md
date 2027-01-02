# Customer churn: tenure, plan, acquisition channel and payment lapses

## Executive finding

Across 17 monthly transitions (February 2025–June 2026), 162,784 opening-active customer-months produced 6,066 canceled-customer losses (3.73%) and 1,282 separate payment lapses (0.79%). The opening population contains 23,026 distinct customers; customer-month exposures and losses are not unique-person lifetime risks.

Of the 6,066 canceled-customer losses, 3,353 carry a customer-request reason and 2,713 a payment-failure reason. A canceled status is therefore not synonymous with voluntary churn. Payment lapses are customers currently without active MRR but still holding a past-due subscription; payment-failure cancellations are already canceled. The categories are exclusive within a month, but the same person can lapse in one month and cancel in a later month.

Plan renewal exposure is the most important comparison adjustment. Annual plans have low pooled monthly churn because most months contain no renewal. Within months with a known billed period ending, annual-plan cancellation churn is 12.66%, versus 5.58% for monthly plans. Channel differences are much smaller and do not support budget reallocations or causal claims.

All results describe deterministic synthetic SkillSpring data through June 2026. They demonstrate an analytical workflow, not real commercial performance. Exact execution timestamps are available in the recorded BigQuery jobs.

## Definitions and method

1. Aggregate subscription-month snapshots to one row per customer per month before pairing months. Opening customers have positive active MRR at the preceding month end. Exclude the last snapshot month as an opening month because no following month is observed.
2. An opening customer is active-retained when ending active MRR is positive, even if another subscription canceled.
3. If ending active MRR is zero and any subscription is past_due, classify as payment lapse.
4. If ending active MRR is zero, no subscription is past_due, and at least one is canceled, classify as cancellation churn. Other zero-active states and missing ending snapshots are explicit validation failures; none were observed.
5. Attribute cancellation reasons from paid-state (`active`/`past_due`) cancellation events during the reporting month. Keep customer-request, payment-failure, mixed and unattributed buckets separate; all observed losses were attributed to the first two. Exclude trial-only cancellation events from reason attribution. Reason labels are simulated system records, not evidence about customer dissatisfaction, price sensitivity or product-market fit.
6. Tenure is completed elapsed days since the customer's earliest paid start at reporting-month opening, not current-subscription age or uninterrupted paid tenure. Reactivations retain their earlier first-paid date. Opening plan uses active plan(s) at the opening snapshot, never the future current plan. Multi-plan/mixed-interval customers would receive explicit labels; none occur in these outputs.

The grain is customer-month, not subscription or invoice. Compute rates from summed numerators/denominators; never average segment percentages. Monthly opening-cohort churn does not capture people who become paid and cancel before their first month-end opening eligibility. The prior day-7 analysis explicitly reported 106 referral and 141 paid-social early losses; those are a separate cohort measure and must not be added to these monthly rates.

## Outcomes and payment distinction

| Month-end outcome | Customer-months | Share of opening exposures |
|---|---:|---:|
| Active retained | 155,436 | 95.49% |
| Canceled customer | 6,066 | 3.73% |
| Payment lapse, not canceled | 1,282 | 0.79% |

Rounded percentages need not sum to exactly 100%.

| Cancellation reason | Canceled-customer losses | Share of canceled losses |
|---|---:|---:|
| Customer request | 3,353 | 55.28% |
| Payment failure | 2,713 | 44.72% |

Payment-related canceled losses and current lapses must remain distinct: the former are already canceled while the latter remain past-due. Their sum is not a count of unique affected customers, and adding them across months can count different stages of the same customer's lifecycle.

Across monthly opening cohorts, GRR is 94.67% and NRR 95.80% under the active-MRR definition. Sum of opening MRR attached to canceled-customer outcomes is EUR 126,983.31; the corresponding payment-lapse amount is EUR 26,731.72. These are cumulative month-transition exposure measures, not cash loss, recognized revenue, a single current-month MRR balance, or the portfolio event-based churn-MRR bridge. They must not be annualized as realized savings.

## Tenure

| Paid tenure at month opening | Opening customer-months | Cancellation churn | Payment lapse |
|---|---:|---:|---:|
| 00-29 days | 22,581 | 3.76% | 0.89% |
| 030-089 days | 38,651 | 3.77% | 0.79% |
| 090-179 days | 43,466 | 3.61% | 0.81% |
| 180-364 days | 48,518 | 3.92% | 0.75% |
| 365+ days | 9,568 | 3.03% | 0.66% |

The pooled 180–364-day group has the highest rate (3.92%), but it includes annual subscriptions approaching their first renewal. After restricting to monthly plans, churn is much flatter:

| Tenure | Monthly-plan opening customer-months | Monthly-plan cancellation churn |
|---|---:|---:|
| 00-29 days | 15,853 | 5.36% |
| 030-089 days | 26,353 | 5.53% |
| 090-179 days | 28,123 | 5.58% |
| 180-364 days | 28,129 | 5.76% |
| 365+ days | 5,193 | 5.58% |

This is not evidence of a dramatic early-versus-late tenure effect. The apparent lower churn of the oldest pooled cohort is partly plan/renewal composition. First-year annual renewals often fall in the 180–364-day bucket when tenure is measured at the start of the reporting month; do not treat the whole six-to-twelve-month band as equally high risk.

## Opening plan and renewal exposure

| Opening active plan | Opening customer-months | Canceled losses | Cancellation churn | Payment lapse |
|---|---:|---:|---:|---:|
| premium_annual | 21,467 | 113 | 0.53% | 0.03% |
| premium_monthly | 40,674 | 2,274 | 5.59% | 1.18% |
| standard_annual | 37,666 | 169 | 0.45% | 0.05% |
| standard_monthly | 62,977 | 3,510 | 5.57% | 1.23% |

To assess renewal exposure, identify customers with an invoice already issued before the reporting month whose billed period ends during that month. This is a known-period-end proxy, not a complete contractual renewal schedule. Plan changes or unusual billing arrangements could affect its accuracy. It does not depend on observing a successful renewal invoice, so customers who cancel before renewing remain in the risk set.

| Opening plan, known period end due this month | Opening customer-months | Cancellation churn | Payment lapse |
|---|---:|---:|---:|
| premium_annual | 813 | 13.90% | 0.86% |
| premium_monthly | 40,674 | 5.59% | 1.18% |
| standard_annual | 1,415 | 11.94% | 1.34% |
| standard_monthly | 62,977 | 5.57% | 1.23% |

Pooled annual due-period churn is 282 / 2,228 = 12.66%; annual months without a known due period show zero losses in this simulation. Monthly-plan churn is 5,784 / 103,651 = 5.58%, with all monthly exposures classified as period-end due. This does not mean annual retention is worse over an equal year: one annual renewal and twelve monthly renewals have different exposure frequencies. Do not compare these as annualized survival probabilities.

Annual due-period losses include 241 customer-request and 41 payment-failure cancellations, making renewal-stage value/offer communication an investigation priority. These are simulated reason labels and do not establish which message or offer would improve retention.

## Acquisition channel

| Channel | Opening customer-months | Cancellation churn | Payment lapse |
|---|---:|---:|---:|
| affiliate | 15,949 | 3.39% | 0.79% |
| direct | 19,688 | 3.65% | 0.80% |
| organic_search | 40,764 | 3.67% | 0.81% |
| paid_search | 34,240 | 3.90% | 0.79% |
| paid_social | 26,408 | 3.76% | 0.78% |
| referral | 25,735 | 3.82% | 0.73% |

The cancellation-rate spread is about 0.51 percentage points: affiliate 3.39% to paid search 3.90%. Referral is 3.82% and paid social 3.76%, so earlier referral conversion superiority does not carry over to a clear monthly churn advantage.

A descriptive sensitivity check gives all six channels the same reporting-month × tenure × opening-billing-interval × renewal-exposure weights. There are 132 common strata out of 133, covering 162,782 of 162,784 customer-months. Minimum channel cell size is 17. This uses billing interval rather than exact tier/version and does not adjust for all customer attributes or prior behavior.

| Channel | Common-mix cancellation churn |
|---|---:|
| affiliate | 3.43% |
| direct | 3.62% |
| organic_search | 3.66% |
| paid_search | 3.90% |
| paid_social | 3.71% |
| referral | 3.87% |

The overall interpretation is unchanged: channel differences are modest compared with renewal exposure. No confidence interval, causal effect or significance test was estimated, and small descriptive differences must not drive spend decisions.

## What the business should do

1. **Split retention management into customer-request, payment-related cancellation and unresolved payment-lapse workstreams.** A generic churn campaign would miss the fact that 44.72% of canceled losses already carry a payment-failure reason. Connect payment-related cases to the validated retry and assistance investigation, without double-counting them as new invoice loss.
2. **Prioritize annual renewal preparation near actual period expiry.** Investigate renewal reminders, value summaries and payment-method readiness before the known end date. Test interventions rather than promising a reduction from the observed 12.66% rate. Do not target every 180–364-day customer indiscriminately.
3. **For monthly plans, test ongoing value and payment-support interventions across tenure.** Observed churn is around 5.4%–5.8% across tenure groups; the data does not establish a single onboarding-only failure point. Combine genuine cancellation feedback with product behavior rather than inventing dissatisfaction reasons from status.
4. **Do not shift acquisition budgets on these churn rankings.** Evaluate acquisition costs, conversion, fixed-window cash value and long-horizon customer survival together. Channel attribution is not randomized and paid cohorts are selected by conversion.
5. **Monitor unique customer transitions and repeated customer-month exposure separately.** Track active → past_due → canceled paths and subsequent recovery/reactivation, preserving original plan/renewal risk sets. Continue reporting early losses before first month-end so opening-cohort metrics do not hide them.
6. **Treat the patterns as generated-data evidence.** The generator explicitly varies churn probability by billing interval and latent engagement; payment failures and access endings are also modeled. Observed plan/reason patterns reflect those assumptions, not discovered causal behavior of real customers. Any estimated intervention benefit requires new evidence.

## Validation and reproduce

All 8 analysis assertions and 1 independent lifecycle-validation assertion passed. The independent job reconstructed 438,205 subscription-month states from lifecycle history and verified snapshot event IDs/statuses/timestamps. All 17 monthly opening populations, churn counts, payment lapses, opening MRR, GRR and NRR reconcile to the live governed retention mart. Missing ending snapshots and unexplained zero-active statuses are zero.

The saved-output validation independently checks counts and monetary aggregation across tenure, plan, channel, billing, renewal and month slices; the three exclusive outcomes; reason partitions; detailed-stratum sums; and common-support weights. All passed.

- Main SQL: `sql/06_customer_churn.sql`.
- Independent SQL: `sql/06_churn_validation.sql`.
- Results: `results/06_customer_churn.json` and `results/06_governed_validation.json`.
- Query execution evidence: `results/06_execution_evidence.json`.
- Reproduce reconciliation/sensitivity: `scripts/summarize_customer_churn.py`; output `results/06_churn_reconciliation.json`.

Only query-session temporary tables were created. Existing unrelated changes were preserved. No files were staged, committed or published to GitHub.
