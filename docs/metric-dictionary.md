# SkillSpring metric dictionary

Status: Week 4 working specification. Definitions below are proposed governance
contracts for the existing synthetic SkillSpring dataset; they are not yet
published dbt metric models unless marked as existing evidence.

## Purpose and conventions

This dictionary gives Product, Growth, and Finance one shared definition for
subscription, payment, activation, and retention measures. It extends the
existing Week 3 dimensional lineage and is the specification for Week 4 metric
marts and reconciliation tests.

The source dataset is synthetic, denominated in EUR, and has a reporting cutoff
of 2026-06-30. Subscription status and customer attributes therefore describe
that snapshot, not live activity. Monetary subscription metrics are operational
run-rate measures, not statutory revenue recognition. Ratios must be computed
from summed numerators and denominators at the reporting grain; do not average
segment-level rates.

## Metric contracts

| Metric | Business definition and formula | Grain and source | Inclusion / exclusion rules | Owner | Validation contract | Status |
|---|---|---|---|---|---|---|
| Active subscriptions | Count subscription instances whose `current_status = 'active'` at the snapshot cutoff. | Snapshot date × approved segment; base grain `fct_subscriptions` (one row per subscription). | Counts subscriptions, not people. Excludes `trialing`, `past_due`, `canceled`, and `ended` states. | Product / Finance | Reconcile the segment sum to the direct fact count; assert one row per `subscription_id` and no duplicate customer enrichment. | Existing evidence: 17,701 at 2026-06-30. |
| Active customers | Count distinct customers with at least one active subscription at the cutoff. | Snapshot date × approved segment; derive from `fct_subscriptions` and join to `dim_customers` after deduplicating to customer grain. | A customer with multiple active subscriptions counts once. Do not assume this equals active subscriptions in other datasets. | Product | `active_customers <= active_subscriptions`; reconcile to a customer-level independently computed set. | Existing analysis shows both equal 17,701 in this synthetic snapshot. |
| Active customer penetration | Active customers divided by all eligible customers in a segment. | Snapshot date × segment; numerator at customer grain and denominator from `dim_customers`. | Include customers with no subscription in the denominator. Numerator is a distinct-customer count, not active subscription count. This is not conversion, retention, or causal channel impact. | Growth | Reconcile each segment's denominator to the dimension population; compute ratio from counts, not averaged rates. | Existing exploratory definition; governed mart pending. |
| Trial-to-paid conversion | Distinct trial-started subscription instances with a first paid start no later than 14 days after trial start, divided by eligible trial-started subscription instances. | Trial-start cohort × acquisition channel; subscription grain from `fct_subscriptions`, validated against `fct_subscription_events`. | Use a fixed 14-day window, matching the approved trial duration. Include only trial starts with a complete 14-day observation period by the reporting cutoff in both numerator and denominator. Count subscriptions, not customers. A later reactivation is not a trial conversion. Exactly 14 elapsed days is included. | Growth / Product | Numerator must be a subset of denominator; independently reproduce at subscription grain and reconcile paid-start milestones with lifecycle events. | 14-day window, mature-trial eligibility, reactivation exclusion, and inclusive day-14 boundary confirmed by Faisal on 2026-11-15. Implemented and validated in `mart_trial_to_paid_conversion`; 108 cohorts, 45,531 eligible trial subscriptions, and 25,590 conversions. |
| New MRR | Monthly recurring value added by subscriptions first becoming paid in the reporting month. Normalize annual plan price to monthly value using annual recurring price divided by 12. | Calendar month × approved segment; subscription paid-start and plan version from `fct_subscriptions` plus `dim_plan_versions`. | Exclude trials, one-off invoices, refunds, and non-recurring items. Use the applicable plan version and operational list price; no FX conversion is needed for the EUR-only dataset. MRR is recurring run rate, not invoice cash collected in that month. Sum all eligible subscription values when a customer has multiple subscriptions. | Finance | Reconcile to eligible paid-start subscriptions and plan-version price; compare summed monthlyized amount with an independent subscription-level calculation. | Implemented as trial-conversion new MRR in the portfolio-wide bridge; segment-level reporting pending. Updated bridge validation passed on 2026-11-12. |
| Expansion MRR | Increase in monthly recurring value for an existing paid subscription from a plan change effective in the month. | Calendar month × customer or plan segment; lifecycle transitions plus plan-version prices and subscription history. | Include upgrade-driven positive recurring-value changes. Exclude new subscriptions and reactivations; do not infer from invoice cash collections. | Finance | Each event delta equals new monthlyized plan value less prior monthlyized value; net movement reconciles to start/end MRR bridge. | Portfolio-wide bridge implemented and reconciled; segment-level reporting pending. Updated bridge validation passed on 2026-11-12. |
| Contraction MRR | Decrease in monthly recurring value for a continuing paid subscription from a downgrade effective in the month. | Calendar month × customer or plan segment; lifecycle transitions plus `dim_plan_versions`. | Include downgrade-driven negative recurring-value changes. Exclude churn, new subscriptions, reactivation, refunds, and payment timing. | Finance | Non-positive deltas only; reconcile to plan-change events and the MRR bridge. | Portfolio-wide bridge implemented and reconciled; segment-level reporting pending. Updated bridge validation passed on 2026-11-12. |
| Payment-status MRR change | Signed movement in eligible MRR when a paid subscription moves between active and past_due. | Calendar month × approved segment; lifecycle transitions and the plan version in effect on the event. | Active → past_due contributes negative MRR; past_due → active contributes positive MRR. It is a payment-status adjustment, not churn. A later cancellation while already past_due does not remove MRR a second time. | Finance / Payments | Recompute each signed event movement from plan-version price; reconcile payment-status changes with the bridge and ending MRR. | Implemented in the portfolio-wide monthly MRR bridge; segment-level reporting remains pending. |
| Churned MRR | Monthly recurring value removed when an active paid subscription is canceled in the reporting month. | Calendar month × customer or plan segment; active-to-canceled lifecycle transitions and the prior plan version. | Include only MRR that was active immediately before cancellation. Exclude trial cancellations and active-to-past-due payment failures. If a subscription was already past_due, its MRR was removed in the payment-status adjustment and is not counted again at cancellation. | Finance / Product | Reconcile active-to-canceled transitions and prior plan prices to the churn component; verify no past-due cancellation is counted twice. | Implemented in the portfolio-wide monthly MRR bridge; segment-level reporting remains pending. |
| Ending MRR | Sum of monthlyized recurring value for subscriptions active at the end of the reporting month. | Calendar month-end; `mart_subscription_mrr_monthly` at one row per calendar month, aggregated from subscription-level snapshots. | Include paid active subscriptions only. Exclude trialing, past-due, canceled, ended, one-time charges, tax, and refunds. Monthly plans use full monthly price; annual plans use annual price divided by 12. This is recurring run rate; the annual invoice remains a single full-value cash collection in payment metrics. Sum all eligible subscriptions for each customer; do not cap at one. | Finance | Beginning MRR + new + expansion + signed payment-status change − contraction − churn equals ending MRR with zero residual for this deterministic dataset. | Portfolio-wide monthly mart implemented and reconciled; segment-level reporting remains pending. |
| ARR | Ending MRR multiplied by 12. | Calendar month-end × same population as ending MRR. | Operational annualized run rate, not recognized or contracted revenue. Excludes one-time charges and does not extrapolate temporary payment events. | Finance | Must equal 12 × ending MRR from the same snapshot. | Implemented in the portfolio-wide monthly MRR mart; segment-level reporting remains pending. |
| Gross revenue retention (GRR) | Sum of each opening active customer's ending active MRR capped at that customer's opening active MRR, divided by opening active MRR. | Opening active customer cohort × month-to-month transition; `fct_subscription_mrr_monthly` aggregated to customer-month. | Excludes expansion and new customers. Active-to-past-due reduces active-MRR GRR; report payment lapses separately. | Finance / Product | Reconcile customer-level numerator/denominator and snapshot coverage; GRR must be between 0 and 100%. | Definition confirmed by Faisal on 2026-12-02; implemented and validated in `mart_customer_revenue_retention_monthly`. Overall MRR-weighted GRR 94.67%.
| Net revenue retention (NRR) | Ending active MRR for the opening active customer cohort divided by that cohort's opening active MRR. | Opening active customer cohort × month-to-month transition; customer-month aggregation of subscription snapshots. | Includes expansion from existing customers, excludes customers newly active only at month end. Active-to-past-due reduces active-MRR NRR; report payment lapses separately. May exceed 100%. | Finance / Product | Reconcile customer-level opening cohort and ending MRR; NRR must be non-negative. | Definition confirmed by Faisal on 2026-12-02; implemented and validated in `mart_customer_revenue_retention_monthly`. Overall MRR-weighted NRR 95.80%.
| Logo churn rate | Opening active customers with no active or past-due subscription at month end and at least one canceled subscription, divided by observed opening active customers. | Opening active customer cohort × month-to-month transition; customer-month aggregation of subscription snapshots. | Customer grain, not subscription grain. Customers with only past-due subscriptions are classified as payment lapses and excluded from churn numerator. | Product / Finance | Reconcile opening customer denominator, canceled customer numerator, and month-end snapshot coverage; rate must be between 0 and 100%. | Definition confirmed by Faisal on 2026-12-02; implemented and validated in `mart_customer_revenue_retention_monthly`. Overall count-weighted logo churn excluding past-due 3.73%.
| Invoice collection rate | Paid invoices divided by eligible invoices in an invoice-issue cohort. | Invoice issue month × acquisition channel; `int_invoice_payment_outcomes` at one row per invoice. | Exclude void invoices and invoices issued fewer than five days before the reporting cutoff. Include mature open or uncollectible invoices as not collected. Do not count attempts as invoices. | Finance / Payments | Numerator is a subset of denominator; reconcile invoice counts to `stg_invoices`; check no invoice fanout from attempts or refunds. | Implemented and validated in `mart_payment_health_monthly`; five-day maturity window approved by Faisal on 2026-11-11. |
| First-attempt payment success rate | Invoices paid on the first collection attempt divided by invoices with at least one collection attempt. | Invoice issue month × acquisition channel; `int_invoice_payment_outcomes`. | Numerator uses `is_paid_first_attempt`; denominator counts invoices with attempts, not attempt rows. Exclude invoices with no attempt or void invoices. | Payments | Reconcile invoice-level classification to `stg_payment_attempts`; numerator cannot exceed denominator. | Implemented and validated in `mart_payment_health_monthly`. |
| Payment recovery rate | Invoices recovered after one or more failed attempts divided by mature invoices with at least one failed attempt. | Invoice issue month × acquisition channel; `int_invoice_payment_outcomes`. | Use invoice grain. Require five full days after invoice issue before including the invoice. Exclude first-attempt successes and keep recovery distinct from total collection rate. | Payments | Reconcile recovered invoices to failed and successful attempt summaries; independently reproduce the count from attempt-level data. | Implemented and validated in `mart_payment_health_monthly`; five-day maturity window approved by Faisal on 2026-11-11. |
| Refund rate | Refunded paid invoices divided by collected invoices, with amount-based refund rate reported separately. | Invoice issue month × acquisition channel; `int_invoice_payment_outcomes`. | Invoice rate counts each invoice once when refunded. Amount rate is total refunded EUR / total collected EUR. Partial refunds count as refunded invoices; refunds do not erase original collection. | Finance / Payments | Check refunded amounts do not exceed collected amounts; reconcile invoice refund counts and EUR totals with `stg_refunds`. | Implemented and validated in `mart_payment_health_monthly`. |
| Onboarding completion rate | Customers completing onboarding after their first onboarding start and within seven elapsed days, divided by customers with a complete seven-day observation window after their first onboarding start. | First onboarding-start month × starting platform; `fct_product_events`, at customer grain. | Count each customer once at their first start. Require completion strictly after start and no later than seven elapsed days; exclude starts lacking a full seven-day observation window at the 2026-06-30 cutoff. Report event counts separately. Faisal approved the seven-day elapsed window on 2026-12-02. | Product | Validate first-start selection, completion ordering/window, mature denominator, distinct customer sets, and month/platform grain independently. | Working implementation and reconciliation passed 2026-11-30; seven-day window approved by Faisal on 2026-12-02; technically validated in the working mart. |
| 90-day retained customer rate | Eligible paid-start customers with at least one lesson start or lesson completion during days 61–90 after paid start, divided by paid-start customers with a complete 90-day observation window. | First paid-start cohort month × acquisition channel; `fct_subscriptions`, `fct_product_events`, and `dim_customers`. | Require full observation through day 90 before inclusion. Qualifying events are `lesson_started` and `lesson_completed`; onboarding-only activity does not count. Do not use current subscription status as a substitute for product retention. A customer is assigned once to their earliest paid start to avoid repeat subscriptions duplicating customer counts. | Product / Growth | Mature-cohort denominator excludes recent starts; independently recompute distinct retained customer IDs from event timestamps and verify no future events enter the window. | Implemented and independently validated in `mart_customer_retention_90d`; the 2026-11-18 selected build and BigQuery reconciliation passed with zero violations. |

## Decisions required before implementation

1. MRR uses the approved plan-version catalog price. The source contract has no
   subscription-level discount field, so discounts are not modeled; document
   this limitation if discussing net contracted value.

## First implementation slice

`fct_subscription_mrr_monthly` provides one row per subscription per calendar
month from its first lifecycle event through the June 2026 reporting cutoff. It
selects the latest lifecycle event by month-end, carries that status and plan
version forward, and assigns monthlyized recurring value only when status is
`active`. Annual prices are divided by 12 at full precision; presentation can
round after aggregation. Trials and past-due subscriptions remain visible with
zero MRR so their state is auditable. This is the detailed snapshot foundation
for the validated portfolio-wide monthly mart; customer-segment reporting remains pending.

The first build produced 438,205 subscription-month rows over 18 months and
passed one model plus 19 data tests. The June 2026 snapshot contained 46,810
subscriptions, including 17,701 active subscriptions, with MRR of EUR
357,646.576667955. An independent calculation from `fct_subscriptions` and
`dim_plan_versions` produced the same active count and MRR (difference EUR 0).
The business-rule test also confirmed that each snapshot uses the latest event
and that the June status and plan agree with the current subscription fact.

`mart_subscription_mrr_monthly` aggregates the detailed snapshots to one row
per month and produces a beginning-to-ending MRR bridge plus ARR. Trial
conversions add new MRR; active plan changes create expansion or contraction;
active-to-past-due and past-due-to-active transitions contribute signed payment
status changes; and active-to-canceled transitions contribute churned MRR.
Cancellation after a prior past-due transition does not remove MRR a second
time. The selected build passed one mart plus 16 tests. The updated
event-component reconciliation also passed on 2026-11-12 (17 total dbt
operations, 15.77 seconds). All 18 monthly bridge
residuals are zero, and ARR equals 12 times ending MRR. June ARR is EUR
4,291,758.92001546. The event-component reconciliation recomputes movements
from lifecycle events and plan-version prices. This mart is portfolio-wide; segment breakouts
and channel-level movement reconciliation. The 90-day retention mart is
documented below; additional segment breakouts and activation metrics remain
to be implemented.

`mart_payment_health_monthly` adds one row per invoice-issue month and customer
acquisition channel. It contains 108 rows across 18 months and all six channels,
covering 128,633 invoices. Collection and recovery use the approved five-day
maturity rule and exclude void invoices. The first-attempt rate uses attempted
non-void invoices, while refund rates use collected non-void invoices. Across
the full invoice population, count-weighted mature collection was 96.52%
(122,103 / 126,500), first-attempt success was 89.99%, mature recovery was
65.32%, and invoice refund rate was 2.87%. The amount-based refund rate was
2.31%. These overall rates are ratios of summed numerators and denominators,
not averages of monthly or channel rates. The selected dbt build passed one
table and 15 tests; three independent BigQuery controls for coverage, metric
reconciliation, and duplicate grain keys returned zero violations.

## Implementation and evidence sequence

1. Resolve the decisions above with the business owner and retain this document
   as the approved metric contract.
2. Build metric marts at a declared reporting grain, keeping invoice, attempt,
   subscription, event, and customer grains separate until safely aggregated.
3. Add dbt tests for keys, accepted states, maturity, and metric bridge rules.
4. Add independent BigQuery reconciliations for subscription MRR, invoice
   outcomes, and customer-level activation/retention.
5. Record the exact build, query outputs, row counts, violations, and known
   limitations in the metric review evidence.

`mart_customer_retention_90d` assigns each customer to their earliest observed
paid start, then counts the customer once in a mature paid-start-month and
acquisition-channel cohort. A qualifying `lesson_started` or
`lesson_completed` event must occur after day 60 through day 90, inclusive of
the day-90 timestamp, and before the 2026-07-01 reporting cutoff. The selected
dbt build produced 96 cohort-channel rows and passed the model plus seven data
tests (8/8 operations, 68 MiB processed). The independent BigQuery query
reconciled distinct customer counts and rates and checked key and rate bounds;
both checks returned zero violations. The mart contains 20,988 eligible
customers and 17,292 retained customers, a count-weighted 82.39% rate. These
results describe deterministic synthetic data; the earliest-paid-start rule
is an explicit customer-level cohort convention, not a claim about causal
retention or subscription status.
