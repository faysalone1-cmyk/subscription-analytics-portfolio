# Referral versus paid social: locating the payer gap

Executed: 2026-12-17. Full BigQuery sources; generated observation cutoff 2026-07-01 exclusive. Same eligible acquisition population and 90-day cash window as Investigation 1. No GitHub publication or commits.

## Finding

The descriptive payer gap is concentrated at trial-to-paid progression. Trial entry and initial plan mix are nearly identical. Collection after paid start contributes a smaller gap. The analysis locates the stage where outcomes diverge; it does not establish why they diverge or that the channel causes the difference.

## Customer-level 90-day funnel

| Stage | Referral | Paid social |
|---|---:|---:|
| Eligible acquired customers | 5,828 | 7,585 |
| Entered a trial within 90 days | 5,251 | 6,835 |
| Reached a paid start on an in-window trial within 90 days | 3,377 | 3,504 |
| Made a successful non-void payment within 90 days | 3,267 | 3,359 |
| Trial entry / acquired customers | 90.10% | 90.11% |
| Paid start / trial-entered customers | 64.31% | 51.27% |
| Any successful payment / paid-start customers | 96.74% | 95.86% |
| Overall payers / acquired customers | 56.06% | 44.28% |

The three conditional funnel rates multiply exactly to the overall payer rate; subset assertions verified that all payers belong to the paid-start and trial groups. Customer counts are deduplicated across subscriptions. A paid-start milestone is not proof of a collected payment.

These rates are customer-level first-90-day progression, not the subscription-grain 14-day conversion mart. The collection measure means any successful payment by signup + 90 days among paid-start customers. It is not first-invoice success, invoice collection rate, or retry recovery; those require invoice-level follow-up. Later paid starts have less time for collection within this fixed acquisition window.

## Independent first-trial conversion check

Choose each customer's first trial in the acquisition window, with ties broken by subscription ID. Require the complete 14-day trial window to fall within the customer's first 90 days; every observed trial here meets that condition (zero exclusions). Count only `trial_converted` events transitioning trialing → active within the inclusive 14-day window. Reactivation events are not trial conversion. Event classifications exactly match first-trial paid-start milestones in this population.

| Channel | Converted first trials / mature first trials | 14-day conversion |
|---|---:|---:|
| Referral | 3,341 / 5,251 | 63.63% |
| Paid social | 3,452 / 6,835 | 50.50% |

The 13.12-point first-trial conversion gap corroborates the broader 90-day progression gap. Restricting to first trials gives a customer-level diagnostic; it intentionally differs from the governed mart's all-eligible-subscription population.

## Initial plan mix and within-plan conversion

Initial plan refers to the plan version selected on the customer's earliest trial, not the current plan. Customers without a trial have no selected plan and remain in the acquisition funnel but are excluded from trial-plan mix percentages. Outcome cash includes all customer subscriptions and plan changes during 90 days; it is not revenue earned solely on the initial plan.

| Initial plan | Referral trial mix | Paid-social trial mix | Referral 14-day conversion | Paid-social 14-day conversion |
|---|---:|---:|---:|---:|
| standard_monthly | 46.51% | 45.81% | 64.17% | 50.50% |
| premium_monthly | 23.33% | 24.42% | 62.94% | 51.05% |
| standard_annual | 19.12% | 19.01% | 61.75% | 50.89% |
| premium_annual | 11.05% | 10.77% | 66.03% | 48.64% |

Annual initial plans represent 30.17% of referral trials versus 29.77% of paid-social trials. Referral conversion is higher within all four plan groups; a higher annual-plan mix does not account for the overall conversion gap.

## Common month and plan mix sensitivity

Use January 2025–March 2026 only, excluding the partial April acquisition month from standardized comparison. Form 60 common signup-month × initial-plan strata (15 months × 4 plans), with both channels present in every stratum. Weight each channel's first-trial conversion by the pooled trial population distribution across these strata.

Standardized first-trial conversion: referral **63.56%**, paid social **50.53%**, gap **13.03 percentage points**. Referral's unadjusted first-trial conversion is higher in every one of the 15 full signup months.

The gap persists after matching acquisition-month and plan-code weights. Historical version-level outputs are included in the result artifact, but the joint standardization uses stable plan code, not exact version. It does not adjust for all price versions, customer profiles, onboarding exposure, campaigns, or intent. Seventy-six of the 120 channel-specific month-plan cells have fewer than 100 trials (minimum 32), so individual-cell rankings should not drive decisions. No significance test or causal estimate was made.

## Optional arithmetic decomposition

To quantify the customer-level payer-rate difference, replace each of the three conditional rates from paid social with referral's rate, average marginal changes over all six replacement orders, and sum the changes. This is a symmetric descriptive decomposition of a product, not an attribution of causal effects or achievable uplift.

- Trial entry: -0.007 percentage points.
- Paid start among trial customers: 11.321 percentage points.
- Successful payment among paid-start customers: 0.459 percentage points.

These components sum to the 11.772-point payer-rate difference. The paid-start component dominates, consistent with the separate event-based first-trial conversion check.

## Business recommendation

Prioritize a paid-social trial-to-paid diagnostic over an acquisition-to-trial redesign or broad payment-recovery intervention based on this evidence. Inspect trial onboarding, early lesson engagement, campaign intent, and plan experience within matched cohorts. These are hypotheses to test, not explanations established by the current data. Evaluate an intervention with a predefined 14-day conversion metric and refund/payment guardrails before increasing spend.

Continue payment analysis separately: 110 referral and 145 paid-social paid-start customers made no successful payment in their first 90 days. The present analysis cannot distinguish never-issued invoices, failed collections, or late paid starts for those customers; inspect their invoice timing and attempts next. Do not equate this measure to permanent revenue loss.

## Reproduction and validation

SQL: `sql/02_referral_paid_social_funnel.sql`. Rows: `results/02_referral_paid_social_funnel.json`. Assertions and standardization/decomposition outputs: `results/02_funnel_validation.json`.

The script reuses the value analysis's source/key/cash controls and adds first-plan coverage, nested funnel membership, and event-to-milestone checks. All SQL assertions passed. Output checks reconciled all counts and cash across plan, exact plan version, month, and month-plan groups to channel totals; channel acquired/payer counts and cash match the prior investigation exactly. The multiplicative funnel identity and additive arithmetic decomposition reconcile. Source tables were read only; only session temporary tables were created. No persistent models were modified.
