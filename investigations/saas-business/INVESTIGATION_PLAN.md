# SaaS business investigation

Started: 2026-12-16. Archive of the original investigation design and subsequent evidence log. The five-question descriptive scope is complete; 180-day/lifetime extensions remain outside the completed baseline.

## Decision and working approach

Use the completed SkillSpring analytical foundation to identify acquisition quality, churn risk, payment leakage, behavioral associations, and segment opportunities. Each investigation delivers executable BigQuery SQL, dated results, reconciliations, business interpretation, recommendations, limitations, and a next decision. Existing portfolio work and unrelated local changes remain intact.

Data: deterministic generated EUR activity from January 2025 through June 2026. Analysis cutoff is 2026-07-01 00:00:00 UTC, exclusive, even when queries run later. Verify warehouse availability and source coverage before execution; elapsed calendar time does not extend the dataset. Findings demonstrate analytical reasoning and cannot establish actual commercial impact.

Start with a customer spine, assign each customer once to signup/acquisition cohort, and keep invoice, attempt, subscription, event, and customer grains separate until aggregated. Use full elapsed observation windows and report excluded recent cohorts. Keep historical segment attributes and event-time plan versions; never assign historical outcomes using a future current plan.

## Investigation 1 — Which acquisition cohorts generate the highest customer value?

Decision: which cohorts merit further acquisition-quality investigation?

Subquestions:
1. Which signup-month × acquisition-channel cohorts have the highest observed 90-day net collected cash per acquired customer?
2. Does the ranking change per paying customer, by plan mix, or within comparable signup months?
3. Are high totals driven by more customers, higher collection, annual prepayments, or fewer refunds?
4. Do 180-day outcomes for sufficiently mature cohorts corroborate the 90-day ranking?

Primary definition: customer value over the first 90 elapsed days after signup, including zero-value customers. Attribute successful collections by successful-attempt timestamp and subtract refunds by refund timestamp, with each inside the customer's observation window. Aggregate collections and refunds separately to customer grain before combining. Also show billed amounts, payer counts, refund cash, and cohort sizes. If refunds on earlier invoices exceed collections within the window, negative net cash is possible and must be investigated rather than clipped.

Required models: dim_customers; fct_subscriptions to map invoice ownership; int_invoice_payment_outcomes for successful collection and refund-linked invoice provenance; stg_refunds plus stg_payment_attempts for individual refund timestamps. Validate their schemas before finalizing executable value SQL.

Checks: one customer/cohort assignment, unique invoice and successful payment keys, no event fanout, gross minus refunds equals net, zero-value customers retained, maturity and event boundaries, all-customer cohort totals reconcile. Show coverage excluded for incomplete windows. Check annual/monthly mix and acquisition cohort composition before ranking.

Interpretation limits: this measures observed cash value, not recognized revenue, profit, or full lifetime value. Annual prepayment inflates early cash relative to monthly plans. There are no acquisition-cost or margin fields, so do not claim CAC, LTV:CAC, profitability, or optimal spend. Forecast lifetime value only as a separate modeled extension with explicit assumptions and validation.

## Investigation 2 — What factors are associated with churn?

Decision: which at-risk segments and lifecycle points warrant intervention testing?

Subquestions: How does monthly logo churn vary by tenure, channel, original plan, country, learning goal, and prior behavior? How much loss is cancellation versus payment lapse? Is churn concentrated at first renewal or later renewals? How do reactivation and multiple subscriptions affect counts?

Definition: reuse approved opening-active-customer cohort. Churn means no active or past-due subscription at month end plus at least one canceled subscription. Report payment lapse separately. Do not equate any subscription cancellation with customer churn. Show counts, denominators, monthly rates, MRR lost, and within-month comparisons; avoid pooled rankings driven by tenure mix.

Required models: fct_subscription_mrr_monthly, fct_subscription_events, dim_customers, dim_plan_versions; mart_customer_revenue_retention_monthly for reconciliation. Feature values must precede the outcome interval. Aggregate all subscriptions for a customer before labeling outcomes.

Checks: opening cohort membership, month-end coverage, mutually exclusive outcome labels, duplicate customer-months, counts reconcile to governed mart, no future information leakage. Distinguish descriptive associations from causal drivers. No explicit cancellation-reason evidence means reasons cannot be invented from status alone.

## Investigation 3 — How much cash is uncollected and recovered through retries?

Decision: where should payment recovery be investigated or improved?

Subquestions: How much initially failed invoice value was subsequently collected? How much remains unpaid at cutoff? Which channels, billing intervals, failure codes, and retry numbers account for the difference? How long does recovery take? How do refunds change retained cash?

Definition: invoice-issue cohorts, excluding void invoices and requiring five elapsed days of observation. Separate first-attempt collections, recovery after failure, mature unpaid outstanding amounts, and uncollectible amounts. Failed attempted amounts must never be summed as unique revenue loss: retries can repeatedly attempt the same invoice. Outstanding at cutoff is not necessarily permanent loss. Recovery is observed collection after failure, not proof of incremental retry impact.

Required models: int_invoice_payment_outcomes, stg_payment_attempts, stg_invoices, stg_refunds, fct_subscriptions, dim_plan_versions. Reconcile eligible invoice-month aggregates to mart_payment_health_monthly. Investigate actual available failure-code columns first.

Checks: invoice uniqueness, attempt ordering, at most one successful collection per invoice under the source contract, recovery classifications, five-day boundary, void exclusion, outstanding never double-counts attempts, amount due versus collected and remaining balance, net cash equals collections minus refunds. Report amount-weighted and count-weighted rates separately.

## Investigation 4 — Which early product behaviors correlate with subscription retention?

Decision: which onboarding or engagement hypotheses should be tested?

Subquestions: Do early lesson starts, completions, active days, session counts, and onboarding completion distinguish retained customers? Is the relationship consistent across tenure, plan, channel, and cohort? Is greater activity associated with subscription retention as well as later product activity?

Design: first paid-start customers with full 90-day observation. Measure behaviors in [paid start, paid start + 7 days); define a day-7 landmark cohort still subscribed then, and assess day-90 active and active-or-past-due subscription outcomes separately. Label the survivor restriction and excluded early churn explicitly; early churn is a separate outcome, not silently discarded. Count subscriptions covering the day-90 instant using lifecycle event history, including reactivations according to the declared customer-level rule.

Secondary outcome: reuse the governed product-retention definition, qualifying lesson activity strictly after day 60 through day 90. Label this product retention; it is not subscription retention.

Required models: fct_product_events, fct_subscriptions, fct_subscription_events, dim_customers, dim_plan_versions; mart_customer_retention_90d for the product-outcome reconciliation. Predefine behavior bins and minimum reporting sizes before ranking.

Checks: one first-paid customer anchor, strict feature/outcome separation, zero-behavior customers retained, timestamp boundaries, complete windows, event aggregation before customer joins, subscription state at landmark/outcome from events. Control or stratify by cohort/channel/plan; report counts and uncertainty. Association is not causation. Avoid treating simulated behavior patterns as evidence for an actual product intervention.

## Investigation 5 — How do conversion and retention vary across segments?

Decision: which segment gaps deserve investigation or an experiment?

Subquestions: Where are conversion rates lower? Are the same segments weak in subscription retention, product retention, GRR, or NRR? Do apparent differences survive cohort and plan comparisons? Are gaps due to acquisition mix or small denominators?

Segments: channel, signup country/region, learning goal, device/platform where available and correctly timed, initial plan/billing interval, and cohort month. Country is not language; learning goal is not occupation or industry. Unavailable attributes must be reported as gaps.

Definitions: governed 14-day mature trial conversion at subscription grain, excluding reactivation; first-paid-customer product retention with 90-day maturity; separately defined subscription day-90 retention; approved customer-month GRR/NRR/logo churn. Never combine these different denominators into one ambiguous retention rate.

Required models: marts for aggregate reconciliation; customer/subscription/event facts for segment detail absent from marts. Carry numerator and denominator through every grouping and compute rates from sums.

Checks: segment totals reconcile to the same eligible population, unknowns visible, no dimension fanout, mature-window boundary checks, segment eligibility consistent, limited predeclared comparisons, small-cell flags, no averaging percentages. No claim of a meaningful gap solely from ranking point estimates.

## Delivery sequence and review gates

1. Run schema and data-readiness SQL; confirm tables, observation coverage, currencies, and approved definitions. Save dated outputs.
2. Finish Investigation 1 SQL and inspect customer-level samples before cohort aggregation. Validate cash attribution and maturity before publishing cohort rankings.
3. Complete payment leakage (3), which strengthens interpretation of observed customer value.
4. Build customer-month churn outcomes (2), then reuse outcome logic for behavior (4) and segment comparisons (5).
5. Produce one final business memo prioritizing findings by evidence, affected customers/cash, uncertainty, proposed action, and validation needed. No invented incremental uplift.

Each question gets a SQL file, a validation SQL file, a results artifact, and a findings document. Recommendations should distinguish actions supported by the analysis from experiments requiring further evidence. Record exact query date, cutoff, source tables, eligibility, reconciliation outputs, and excluded rows. Review changes in Git before any commit; no publication is implied.

Initial review threshold: flag cells under 100 eligible customers/invoices as small for descriptive screening. This is a reporting convention, not a significance threshold or guarantee of adequate statistical power. Use cohort-consistent comparisons and show uncertainty before prioritizing action.

## Current evidence status

Investigation 1 baseline findings are in [01-acquisition-cohort-findings.md](01-acquisition-cohort-findings.md), supported by SQL and result artifacts. The warehouse was checked on 2026-12-16: raw sources were available; some staging views and marts were absent. This calculation used raw cash events and existing customer/subscription dimensions without rebuilding the warehouse. Other investigations still require their own availability and validation checks. Existing files describe an earlier dashboard-completion status; the user's completed-project update is the current direction and this investigation does not reopen that work.


## Acquisition follow-up — 2026-12-17

[Referral versus paid-social funnel](02-referral-paid-social-findings.md) locates the payer gap primarily at trial-to-paid progression. Initial plan and acquisition-month standardization preserves the first-trial conversion difference. All 19 SQL assertions and output reconciliations passed. Recommendations remain diagnostic/experimental, not causal budget-allocation claims. No GitHub publication performed.


## Onboarding and pre-conversion engagement follow-up

[Onboarding and engagement findings](03-onboarding-engagement-findings.md) show that the conversion gap persists within onboarding groups and after descriptive cohort/plan/onboarding standardization. Trial lesson activity is absent by generator design; post-payment lessons must not be used to explain conversion. SQL, saved outputs, and a reproducible reconciliation script are included. Five SQL assertions and output checks passed. No GitHub publication performed.


## Early paid engagement and later retention

[Paid engagement and retention findings](04-paid-engagement-retention-findings.md) distinguish day-90 subscription states from lesson activity in days 61–90. First-week paid lesson use is associated with later product activity, without a consistent subscription-retention gradient. The day-7 subscriber landmark, early losses, first-paid cohort maturity, plan/paid-month sensitivity, and simulation limitations are explicit. Twelve live SQL assertions and output reconciliations passed. Saved results and reproducible summary code are included; no GitHub publication performed.


## Payment leakage and retry recovery completed

[Payment leakage findings](05-payment-leakage-recovery-findings.md) quantify total versus mature outstanding value, gross/net retry recovery, attempt-stage contributions, initial failure reasons, invoice-value concentration, and the original non-paying paid-start groups. Fourteen SQL assertions and output reconciliations passed. Distinctions between unpaid cash, status-based uncollectibility, refunds and incremental uplift are explicit. Source data remains synthetic and cutoff-bound; no GitHub publication performed.


## Customer churn investigation completed

[Customer churn findings](06-customer-churn-findings.md) compare monthly opening-active cohorts by tenure, opening plan, renewal exposure and acquisition channel. Customer-request cancellations, payment-failure cancellations and current payment lapses remain distinct. All 17 monthly cohorts reconcile to the live governed retention mart, and subscription snapshots independently match lifecycle history. Eight analysis assertions plus one independent validation assertion and saved-output checks passed. Recommendations prioritize renewal exposure and reason-specific workstreams; no GitHub publication performed.


## Customer segment investigation completed

[Customer segment findings](07-customer-segment-findings.md) compare mature trial conversion, day-90 subscription retention and days-61–90 product retention by signup country, learning goal, signup device and initial plan. Eight SQL assertions and output checks passed; all 108 conversion and 96 product-retention mart cells reconciled live. Mix sensitivity, common support, small cells, annual renewal exposure and differing denominators are explicit. No GitHub publication performed. Cross-investigation synthesis and final portfolio review remain separate work.
