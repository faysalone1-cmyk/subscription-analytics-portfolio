# Customer segments: conversion and retention

## Executive finding

Country, learning goal and signup-device differences are relatively modest descriptive contrasts. Initial plan shows much larger day-90 retention differences: annual plans retain roughly 96% of first-paid customers in an active/past-due state versus roughly 84% for monthly plans. Conversion is almost identical across plans (56.00%–56.40%).

Do not infer that moving customers to annual plans causes improved loyalty. Most annual subscribers have not reached their first renewal by day 90. The completed churn analysis shows much higher annual cancellation rates near actual renewal than their pooled calendar-month rates suggest.

This completes the requested segment comparison on the synthetic SkillSpring data through June 2026. Exact execution times are in the recorded BigQuery job metadata; no current local date is assumed. The findings demonstrate analysis, not actual commercial performance or causal uplift.

## Metric contracts, populations and segment meanings

| Metric | Eligible population | Successful outcome | Overall rate |
|---|---:|---|---:|
| Trial conversion within 14 days | 45,531 mature trial subscription instances | 25,590 trial_converted events within the inclusive 14-day window | 56.20% |
| Subscription retained at day 90 | 20,988 first-paid customers with a full 90 days | 18,423 have any active or past-due subscription at day 90 | 87.78% |
| Product retained in days 61–90 | Same 20,988 mature first-paid customers | 17,292 have a lesson start/completion strictly after day 60 through day 90 | 82.39% |

Conversion uses the governed mart's subscription-level trial population, not the earlier referral/paid-social customer-first-trial diagnostic. Only trialing → active trial-converted events qualify; reactivation is not counted as a conversion event. A customer can contribute multiple trial instances, so a conversion denominator is not a unique customer count.

Retention anchors every customer once to their earliest paid-start timestamp across all subscriptions. It includes early losses; it is not conditional on surviving to day 7. A new subscription or reactivation counts toward subscription retention if active/past_due at day 90; it is not uninterrupted survival of the original subscription. Historical states are selected from lifecycle events at the outcome instant, not inferred from the current snapshot.

Active-only subscription retention is 18,237 / 20,988 = 86.89%; another 186 customers are past-due-only (0.89%). Keeping these outcomes separate prevents treating unresolved payment status as active collection. Subscription retention and product activity are different measures and cannot share numerators.

Require complete observation through the exclusive 2026-07-01 cutoff: 1,279 recent trials and 4,360 recent first-paid customers are excluded. Report denominator counts alongside rates. Annual rates below include first-week payment losses, unlike the prior day-7-subscriber comparison where annual survivors remained subscribed at day 90.

Segment definitions:
- Country and learning goal are signup attributes from the governed customer dimension. Learning goal is not occupation/industry; country is not a language field.
- Device is the customer's **signup device** (Android, iOS or web), not necessarily the device/platform used later. Cross-device behavior cannot be inferred from this field.
- Plan is the initial plan of the trial instance for conversion, and the initial plan of the first-paid subscription for retention. It is not the future/current plan or an assumption that the customer never switched. Annual invoices and monthly recurring value are distinct metrics.

## Country comparison

| Country | Eligible trials | Conversion | Mature first-paid customers | Subscription retention | Product retention |
|---|---:|---:|---:|---:|---:|
| Germany | 9,976 | 55.89% | 4,558 | 87.87% | 82.38% |
| Spain | 5,477 | 56.47% | 2,531 | 86.84% | 82.46% |
| Finland | 5,915 | 55.76% | 2,723 | 88.87% | 82.08% |
| France | 6,463 | 55.72% | 2,953 | 87.03% | 81.88% |
| Ireland | 3,200 | 58.28% | 1,493 | 87.81% | 82.85% |
| Italy | 5,448 | 55.82% | 2,505 | 87.62% | 82.71% |
| Netherlands | 4,460 | 56.70% | 2,085 | 88.20% | 82.59% |
| Sweden | 4,592 | 56.34% | 2,140 | 88.08% | 82.52% |

Ireland has the highest observed conversion at 58.28%, versus 55.72% in France, a 2.56-point range. Subscription retention spans 86.84% (Spain) to 88.87% (Finland); product retention varies by less than one percentage point (81.88%–82.85%). These metrics do not identify a universally superior country.

When cohort month, channel and initial billing interval share the same distribution, Ireland conversion remains highest (58.57%) and Spain subscription retention remains relatively low (86.82%); France is 86.73% under that sensitivity check. Treat those as diagnostic candidates, not established causes or a country expansion/withdrawal decision. Compare billing outcomes, customer mix and local economics before acting; preferred language and localization exposure are not present in the current data.

## Learning goal comparison

| Learning goal | Eligible trials | Conversion | Mature first-paid customers | Subscription retention | Product retention |
|---|---:|---:|---:|---:|---:|
| academic | 9,119 | 55.66% | 4,208 | 87.88% | 82.22% |
| career | 16,123 | 56.47% | 7,428 | 87.84% | 82.18% |
| language | 12,635 | 56.86% | 5,869 | 87.87% | 82.71% |
| personal | 7,654 | 55.20% | 3,483 | 87.37% | 82.52% |

Language-focused customers have the highest conversion (56.86%), and personal-goal customers the lowest (55.20%), but raw subscription retention differs by only 0.51 points across all four goals. Under common cohort/channel/billing weights, subscription rates cluster between 87.66% and 87.87%; the raw ordering is not stable. This does not support deprioritizing a learning-goal audience or attributing a retention problem to that goal. Goal-specific content or onboarding remains a testable hypothesis, not a proven intervention.

## Signup device comparison

| Signup device | Eligible trials | Conversion | Mature first-paid customers | Subscription retention | Product retention |
|---|---:|---:|---:|---:|---:|
| android | 17,642 | 55.95% | 8,128 | 87.94% | 82.92% |
| ios | 16,499 | 56.28% | 7,583 | 87.52% | 81.88% |
| web | 11,390 | 56.50% | 5,277 | 87.89% | 82.30% |

Conversion varies by 0.55 points and subscription retention by 0.42 points. Product retention is 82.92% for Android versus 81.88% for iOS. Common cohort/channel/billing weights reduce the subscription spread to 0.13 points (87.72%–87.85%); the product gap remains about 0.81 points. Do not infer platform defects or prioritize a rebuild from these differences. A technical explanation would require observed crash, latency, funnel-step or payment-error telemetry by actual platform.

## Initial plan comparison

| Initial plan | Eligible trials | Conversion | Mature first-paid customers | Subscription retention | Product retention |
|---|---:|---:|---:|---:|---:|
| standard_monthly | 20,887 | 56.28% | 9,663 | 84.39% | 79.92% |
| premium_monthly | 11,035 | 56.13% | 5,058 | 83.75% | 79.68% |
| standard_annual | 8,781 | 56.00% | 4,019 | 96.02% | 88.75% |
| premium_annual | 4,828 | 56.40% | 2,248 | 96.66% | 87.72% |

Conversion is virtually flat across the four plans. The annual/monthly retention contrast is much larger than the premium/standard contrast. Within each billing interval, matching cohort month/channel does not change that tier interpretation: monthly premium/standard subscription retention is 83.86%/84.39%, while annual premium/standard is 96.58%/96.00%. Product retention remains about 79.7%–80.0% for monthly and 87.7%–88.7% for annual tiers.

No all-plan annual/monthly standardization holding billing interval fixed is possible: plan and billing interval are structurally linked. Compare premium versus standard *within* billing interval, then use renewal-aligned outcomes to assess annual versus monthly durability. The prior churn analysis measured annual due-period cancellation at 12.66%, versus 5.58% for monthly opening cohorts. Those are different risk sets/frequencies from day-90 retention; they explain why early annual retention is not evidence that yearly plans eliminate churn.

## Mix and small-cell checks

Primary tables retain every individually mature trial/customer, including a partial recent cohort. Sensitivity uses fully observed calendar cohorts only: conversion January 2025–May 2026 (44,134 trials), retention January 2025–March 2026 (20,944 first-paid customers). It gives target segments the same pooled cohort-month × acquisition-channel × initial-billing-interval weights.

- Country conversion has complete common support. Country retention shares 20,814 / 20,944 customers in common strata; 130 customers are excluded from this sensitivity only, not from primary totals. Some country cells contain one customer.
- Learning-goal/device sensitivities cover the full mature-calendar populations; minimum retention cell sizes are two/three respectively. Broad pooled segments exceed the predeclared 100-entity screening threshold, but many detailed adjustment cells do not.
- Plan sensitivity compares premium and standard within monthly and yearly billing intervals. It covers the full calendar-eligible populations; minimum retention cell sizes are 17 monthly and six yearly.
- Exact common-support counts, standardized rates and exclusion coverage are saved in the reconciliation artifact. These are exploratory adjustments for observed mix, not causal models. They do not adjust for all price versions, engagement, campaign selection, experiment exposure, or unobserved intent.
- Multiple segment/outcome comparisons were screened without a formal significance or multiple-comparison procedure. Point-estimate rankings are not evidence of statistically established winners or absence of an effect.

## What the business should do

1. **Keep renewal exposure as the main plan-based retention priority.** Prepare annual renewal communication and payment readiness near actual expiry; test monthly-plan engagement and payment-support interventions. Do not force annual migration based on a 90-day comparison or claim causal loyalty improvement.
2. **Use country differences to choose diagnostics, not allocation decisions.** Inspect Ireland's conversion and Spain/France's subscription retention within comparable cohorts. Check local acquisition costs and failed collections before an expansion decision; no country-language inference is supported.
3. **Avoid major device or learning-goal changes from these small gaps.** Goal-specific personalization and platform funnel investigations can be tested, but the current data does not establish a product failure or intervention uplift.
4. **Use separate dashboard denominators for conversion, subscription retention and product retention.** Carry numerator, denominator, maturity exclusions and active/past-due distinctions through every segment view. A customer with no late lesson use can still hold an active subscription.
5. **Validate causal and economic decisions with new evidence.** Synthetic customer attributes, conversion/churn probabilities and access-limited product activity are simulation outputs. Channel/plan/customer selection can influence segment associations. Acquisition spend, margins, technical telemetry and true cancellation feedback are missing; no profitable-growth or causal-effect claim is justified.

## Validation and reproduce

All 8 SQL assertions passed: unique customer/subscription/plan keys, complete segment mappings, valid and observed historical states, and no customer-enrichment fanout. Every segment family reconciles to its metric's overall numerator/denominator and maturity exclusions; detailed strata reconcile to pooled rows; active-only plus past-due-only counts reconcile to subscription retention.

All 108 cohort-channel conversion cells and 96 product-retention cells independently match the live governed marts exactly. Subscription-retention total, active-only count and past-due-only count also reproduce the prior paid-engagement analysis's full-mature population across all six channels. All reconciliation checks passed. The marts were read, not rebuilt.

- Main SQL: `sql/07_customer_segments.sql`.
- Independent SQL: `sql/07_segment_mart_validation.sql`.
- Results: `results/07_customer_segments.json` and `results/07_segment_mart_validation.json`.
- Execution metadata: `results/07_execution_evidence.json`.
- Reproduce saved-output checks and sensitivity: `scripts/summarize_customer_segments.py`; output `results/07_segment_reconciliation.json`.

Only query-session temporary tables were created. Existing unrelated changes were preserved. No files were staged, committed or published to GitHub.
