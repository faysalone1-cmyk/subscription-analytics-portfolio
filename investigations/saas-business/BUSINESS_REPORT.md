# SkillSpring: SaaS growth, payments and retention investigation

**Business decision report | Generated EUR data, January 2025–June 2026**

**Source cutoff:** 2026-07-01 00:00:00 UTC, exclusive

**Scope:** five business questions, supported by seven analytical workstreams, executable BigQuery SQL, saved aggregate outputs and independent reconciliations.

## Executive recommendation

Prioritize payment-resolution and renewal-stage retention work, while testing acquisition and engagement hypotheses before changing spend or product policy. Referral generates higher observed 90-day cash value mainly through trial-to-paid progression. Existing retries recover substantial cash, but unresolved balances remain. Annual plans look stronger at day 90 largely before their first renewal. Early lessons are associated with later lesson use more clearly than subscription continuity.

These are findings from deterministic generated data for a fictional learning app. They support an analytical case study and a proposed decision process; they do not establish realized commercial impact or causal intervention effects.

| Decision area | Key evidence | Recommended response |
|---|---|---|
| Acquisition quality | Referral EUR 56.42 vs paid social EUR 43.46 net cash per acquired customer in 90 days | Investigate the conversion gap; add cost/margin evidence before reallocating spend |
| Churn | 3.73% cancellation churn and 0.79% payment lapse per opening customer-month | Separate customer-request, payment-failure and unresolved-lapse workstreams |
| Payment recovery | EUR 288,205.28 gross recovered after initial failure; EUR 155,258.16 mature unpaid | Preserve the evaluated retry baseline; prioritize unresolved balances by value/status |
| Product engagement | Later lesson activity increases across early-lesson groups; subscription retention stays near 91% | Test first-lesson support for later activity, with subscription/refund guardrails |
| Customer segments | Small country/goal/device contrasts; much larger annual/monthly day-90 retention contrast | Use matched cohorts and renewal exposure; avoid treating segment rankings as causal |

## 1. Which acquisition cohorts generate the highest customer value?

**Answer:** referral leads the observed 90-day cash-value comparison. This is a fixed-window proxy, not a fully observed or forecast lifetime value.

Among 41,642 customers with a full 90 days from signup, gross collections are EUR 2,099,186.93, refunds EUR 51,509.82, and net cash EUR 2,047,677.11. The average is EUR 49.17 per acquired customer, including zero-paying customers. Another 8,358 customers lack a complete window and are excluded.

| Acquisition channel | Eligible customers | Net cash / acquired customer |
|---|---:|---:|
| referral | 5,828 | EUR 56.42 |
| organic_search | 9,798 | EUR 52.37 |
| direct | 5,092 | EUR 48.30 |
| affiliate | 4,233 | EUR 47.48 |
| paid_search | 9,106 | EUR 47.13 |
| paid_social | 7,585 | EUR 43.46 |

Referral's payer share is 56.06%, versus 44.28% for paid social. Net cash per payer is much closer: EUR 100.65 versus EUR 98.15. Trial entry is almost identical (~90.1%); first-trial conversion within 14 days is 63.63% versus 50.50%. After matching acquisition month and initial-plan mix, the conversion gap remains 13.03 percentage points. Collection after paid start differs by less than one point.

Onboarding completion does not account for that gap: rates are 42.53% versus 41.26%, and conversion differences persist within completion groups. Pre-conversion lesson activity cannot explain the difference because the generator creates lesson sessions only after paid start. Using post-payment lessons to explain earlier conversion would leak outcomes into the analysis. The generator also explicitly assigns different channel conversion probabilities; this is not an empirically discovered real-world channel mechanism.

**Business response:** compare actual campaign intent, offer exposure, checkout and early trial experience in matched cohorts; test changes rather than assuming a cause. Add acquisition spend, referral incentives and servicing margins before judging profitable channel growth. Organic search contributes the largest total cash because it has the largest eligible customer population; total contribution and per-customer quality are different decisions.

**Evidence:** [cohort value](01-acquisition-cohort-findings.md), [funnel and plan mix](02-referral-paid-social-findings.md), [onboarding diagnostic](03-onboarding-engagement-findings.md).

## 2. What is associated with customer churn?

Across 17 month-to-month transitions, 162,784 opening-active customer-months produce 6,066 canceled-customer losses (3.73%) and 1,282 separate payment lapses (0.79%). These are repeated monthly exposures across 23,026 distinct customers, not lifetime churn probabilities.

| Canceled-customer reason | Losses | Share |
|---|---:|---:|
| Customer request | 3,353 | 55.28% |
| Payment failure | 2,713 | 44.72% |

A payment lapse means no active subscription but at least one past-due subscription at month end. Cancellation churn means no active/past-due subscription and at least one canceled subscription. A canceled individual subscription is not customer churn if another remains active. A person can lapse in one month and cancel later; do not sum these transitions as unique people.

Pooled annual-plan churn is 0.48%, versus 5.58% for monthly plans. But when an already-billed period is due to end in the reporting month, annual churn is **12.66%**. Most annual calendar months have no renewal exposure. Within monthly plans, churn is comparatively flat across tenure (5.36%–5.76%). Channel rates range from 3.39% to 3.90%, and observed mix adjustment does not create a compelling channel winner.

**Business response:** prepare annual renewal value communication and payment readiness near actual expiry; separate voluntary-retention work from payment-failure resolution. Obtain genuine cancellation feedback before asserting dissatisfaction, price or content causes. Annual and monthly renewal-event rates have different frequencies; neither is an equal-horizon annual survival estimate.

**Evidence:** [churn, tenure, opening plans and channel comparisons](06-customer-churn-findings.md).

## 3. How much remains unpaid, and how much is recovered?

| Payment measure | Amount |
|---|---:|
| Total outstanding at cutoff, including recent invoices | EUR 158,674.60 |
| Mature outstanding: 4,397 invoices | EUR 155,258.16 |
| Of mature outstanding, marked uncollectible | EUR 154,754.39 |
| Of mature outstanding, still open | EUR 503.77 |
| Recent outstanding with incomplete recovery observation | EUR 3,416.44 |
| Gross collected through retries after initial failure | EUR 288,205.28 |
| Recovered cash after refunds observed by cutoff | EUR 280,813.08 |

The mature population contains 126,500 non-void invoices. Initially failed value reconciles exactly: **EUR 443,463.44 = EUR 288,205.28 recovered + EUR 155,258.16 unpaid**. Recovery is 65.00% by value and 65.32% by invoice count. Mature unpaid value is 3.50% of billed value.

The first retry collects EUR 212,303.97; the second adds EUR 75,901.31. All mature unpaid invoices received the modeled three total attempts, so missing retry execution is not the observed cause. Annual invoices represent 7.51% of mature invoice count but 44.56% of unpaid value, making high-value triage relevant without proving worse annual collection risk.

**Business response:** preserve both retries as the baseline for evaluation, prioritize unresolved invoices by value/status, and test appropriate customer-action assistance subject to processor guidance. Add processing/contact costs and customer-experience measures before deciding whether extra intervention is worthwhile. The lower conditional success of the final attempt is partly selection of harder remaining cases, not proof of ineffectiveness.

Unpaid balances are not recognized-revenue loss or guaranteed permanent loss. A source-system uncollectible status is not an independent accounting write-off determination. Observed retry collections are not incremental profit versus a no-retry counterfactual. Refunds reduce retained cash separately; they do not reopen invoice balances under this contract.

**Evidence:** [cash bridges, attempt stages, failure reasons and acquisition non-payer follow-up](05-payment-leakage-recovery-findings.md).

## 4. Which early behaviors relate to later retention?

Measure behavior in the first seven days after each customer's earliest paid start; then evaluate day-90 subscription states and lesson activity strictly after day 60 through day 90. The main behavior comparison conditions on being subscribed at day 7. Early losses are shown separately: 106 referral and 141 paid-social customers, with some later returning.

| Day-7-subscriber measure | Referral | Paid social |
|---|---:|---:|
| Started at least one lesson in week one | 54.18% | 54.27% |
| Subscription retained at day 90, active or past-due | 90.99% | 90.98% |
| Product retained in days 61–90 | 84.34% | 86.38% |
| Product retention: no week-one lessons | 78.83% | 82.08% |
| Product retention: two or more week-one lessons | 90.27% | 91.03% |

The product-activity association persists in descriptive month/plan comparisons. Subscription retention has no consistent positive gradient across lesson groups. Referral's better acquisition conversion therefore does not imply better post-payment product use or subscription retention.

**Business response:** test first-lesson support for customers without early activity, measuring later usage as an outcome and subscription retention/refunds separately. Do not promise the observed between-group gap as experiment uplift or call this a validated churn prediction model. The generator uses shared latent engagement assumptions for activity/churn and generates activity only while access remains; feature/outcome separation does not remove all confounding or selection.

**Evidence:** [paid engagement, landmark exclusions and later outcomes](04-paid-engagement-retention-findings.md).

## 5. How do conversion and retention vary across customer segments?

Across all channels, mature 14-day trial conversion is 56.20% (25,590/45,531). Among 20,988 mature first-paid customers, day-90 subscription retention is 87.78% and product retention 82.39%. Active-only subscription retention is 86.89%, with 186 past-due-only customers kept separate.

| Initial plan | Trial conversion | Day-90 subscription retention | Later product activity |
|---|---:|---:|---:|
| Standard monthly | 56.28% | 84.39% | 79.92% |
| Premium monthly | 56.13% | 83.75% | 79.68% |
| Standard annual | 56.00% | 96.02% | 88.75% |
| Premium annual | 56.40% | 96.66% | 87.72% |

Country conversion spans 55.72%–58.28%, learning-goal conversion 55.20%–56.86%, and signup-device conversion 55.95%–56.50%. Subscription-retention spreads for these families are about 2.03, 0.51 and 0.42 points respectively. Mix-adjusted device/goal differences remain small or reorder; country contrasts remain diagnostic candidates, not proven targeting opportunities.

**Business response:** use the plan-renewal investigation to guide retention priorities. Investigate country/technical funnel differences with actual telemetry and economics before investment changes. Device is signup device, not necessarily later platform; country is not language; learning goal is not occupation or industry. Avoid forcing annual migration or deprioritizing audiences based on descriptive rankings.

**Evidence:** [full country, goal, device and initial-plan tables](07-customer-segment-findings.md).

## Prioritized action and measurement plan

These are proposed actions and tests, not interventions already performed. Suggested owners describe a real SaaS operating model, not named people assigned to this fictional project.

| Priority | Proposed action | Suggested owner | Success measure | Guardrails / missing evidence |
|---|---|---|---|---|
| 1 | Review high-value unresolved payment cases; test customer-action assistance | Payments / Finance | Mature invoice-cohort net collection and time to recovery | Fees, contact cost, refunds, customer friction, processor guidance |
| 1 | Test annual renewal preparation near known expiry | Product / Lifecycle | Renewal-eligible customer retention and active MRR | Payment failures, refunds, complaints; complete renewal schedule |
| 2 | Diagnose and test the paid-social trial-to-paid funnel | Growth / Product | Mature 14-day trial conversion in predefined cohorts | Net cash, refunds, acquisition costs and margins; no assumed uplift |
| 2 | Test first-lesson support among zero-activity paid customers | Product / Lifecycle | Later product activity, measured after feature/intervention window | Subscription retention, refunds; randomized exposure and power planning |
| 3 | Investigate segment-specific funnels before allocation changes | Analytics / Growth | Replicated, cohort-consistent gaps with adequate denominators | Multiple comparisons, telemetry, local economics and selected paid populations |

Do not treat these priorities as quantified ROI rankings: the data lacks intervention cost and causal benefit estimates. Candidate experiments need predefined eligibility, assignment, primary metric, maturity, guardrails and sample-size planning before execution.

## Limitations and boundaries

- **Generated data and built-in mechanisms:** channel conversion adjustments, billing-cycle churn probabilities and latent engagement are encoded by the generator. Recommendations are demonstrations of evidence-based decision design, not discoveries about real customers.
- **Fixed horizon:** January 2025–June 2026 observation. Complete windows avoid one censoring problem but exclude recent cohorts. The 90-day cash measure is not full LTV; 180-day validation and lifetime forecasting remain optional extensions and were not completed.
- **Different populations:** acquired customers, trial subscription instances, first-paid customers, day-7 subscribers, invoices and opening-active customer-months are different units. Their totals must not be added or their rates compared as if denominators matched.
- **Cash versus recurring revenue:** cash collections/refunds, invoice balances and MRR measure different things. Acquisition cash covers customer-specific first-90-day windows; payment totals cover invoice cohorts through cutoff. They are overlapping views, not additive project benefits.
- **Payment observation:** maturity follows the governed calendar rule (invoice date + five days <= June 30). Recent invoices and later refunds are incompletely observed. Unpaid is not necessarily permanently lost.
- **Retention semantics:** active/past-due state at day 90 can include reactivation; it is not uninterrupted survival. Monthly opening-cohort churn misses losses before first opening eligibility; the separate early-loss measure makes those visible.
- **Annual exposure:** most annual customers have not reached renewal by day 90. Known billed-period expiry is a proxy, not a complete renewal schedule. Equal day-90 status does not establish equal long-term renewal behavior.
- **Association and uncertainty:** cohort/mix standardization is descriptive, not randomization or causal mediation. Small cells, common-support exclusions, unobserved intent and conversion/landmark selection matter. No formal significance or multiple-comparison procedure was applied to the descriptive segment screens.
- **Missing economics and context:** no CAC, margins, processing/contact costs, real cancellation feedback, checkout telemetry, language, occupation or industry. No net profit, optimal budget, preventable-loss amount or causal uplift is claimed.
- **Warehouse freshness:** results are saved outputs of recorded authenticated BigQuery jobs, not a live dashboard. Schema availability varied during execution; raw sources were used where staging views were absent. This report does not imply a new warehouse rebuild or query run.

## Validation and technical evidence

All investigation SQL jobs completed their recorded assertions; these include repeated source controls and are not a count of unique dbt tests. Key evidence includes exact invoice cash bridges, event-to-trial reconciliation, independent historical-state reconstruction, all 17 monthly churn cohorts matching the governed retention mart, and all 108 conversion plus 96 product-retention segment cells matching their live marts.

Seven offline reproduction/reconciliation suites regenerate saved-output checks without cloud credentials or third-party packages. Offline validation confirms internal consistency of saved outputs; it does not refresh warehouse data or prove live credentials. See [reproduction instructions](REPRODUCING.md), [evidence artifacts](results/), and [AI-assisted workflow and contribution boundaries](AI_ASSISTED_WORKFLOW.md).

## Decision requested

Accept the investigation as a completed descriptive portfolio case study, then review the scoped Git package. For a real business, sponsor payment/renewal diagnostics and controlled tests before acting on channel or engagement hypotheses. GitHub publication and any experiments remain separate actions; neither has been performed by assembling this report.
