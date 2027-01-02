# Onboarding and early engagement: referral versus paid social

## Decision and finding

Investigate whether observed onboarding or early product behavior accounts for the higher first-trial conversion rate in referral. The current data does not establish that explanation: onboarding completion is similar, the conversion gap persists within onboarding groups, and pre-conversion lesson activity has no variation because of the synthetic generator's design.

This is a full BigQuery analysis of deterministic synthetic data through 2026-06-30, not evidence about real users. Exact execution time is available in the recorded BigQuery job metadata; no current local date has been assumed.

## Population and timing

Reuse acquisition cohorts with a full 90 days since signup, then select each customer's first trial in that acquisition window with a complete 14-day outcome window. Referral has 5,251 first-trial customers; paid social has 6,835. Counts and converted customers reconcile exactly to the prior funnel analysis.

Behavior window: [trial start, trial start + 7 days). Outcome: trial_converted event changing trialing → active at or after trial start and no later than day 14. Exclude customers already converted at or before day 7 when comparing subsequent conversion by behavior; there were zero such exclusions. This prevents using post-conversion activity to explain conversion. Earlier trial cancellations are not silently excluded.

Onboarding can begin between signup and the day-7 trial landmark. A valid completion must follow the first onboarding start, occur within seven elapsed days of that start, and precede the trial landmark. This is a trial-landmark diagnostic, not an exact reproduction of the governed onboarding mart, which anchors its full observation window to the first onboarding start. Lesson starts, completions, lesson-active UTC dates and session starts are measured strictly during the first seven trial days. Missing activity remains zero rather than dropping the customer.

## Onboarding comparison

| Measure | Referral | Paid social |
|---|---:|---:|
| Eligible first-trial customers | 5,251 | 6,835 |
| Started onboarding before landmark | 5,251 (100%) | 6,835 (100%) |
| Completed onboarding by landmark | 2,233 (42.53%) | 2,820 (41.26%) |
| Trial conversion within 14 days | 3,341 (63.63%) | 3,452 (50.50%) |

The onboarding completion difference is 1.27 percentage points, compared with a 13.12-point conversion gap. Differences in rates alone are not a mediation analysis; the within-group checks below provide the more useful diagnostic.

## Conversion within comparable onboarding groups

| Onboarding state by landmark | Referral converted / customers | Referral rate | Paid social converted / customers | Paid social rate |
|---|---:|---:|---:|---:|
| Completed | 1,416 / 2,233 | 63.41% | 1,476 / 2,820 | 52.34% |
| Not completed | 1,925 / 3,018 | 63.78% | 1,976 / 4,015 | 49.22% |

Referral's conversion advantage persists in both groups. Within paid social, completion is associated with a 3.13-point higher conversion rate; within referral, completers have a slightly lower observed rate (0.37 points). These inconsistent descriptive associations do not justify claiming that completion causes conversion or that forcing users to complete onboarding would close the channel gap.

For sensitivity, use January 2025–March 2026 fully mature acquisition months and give both channels the same pooled distribution across signup month × initial plan code × onboarding completion (120 common strata). Standardized conversion is 63.57% for referral and 50.59% for paid social, a 12.98-point difference. The prior month-and-plan-only comparison was 63.56% versus 50.53%; including measured onboarding completion changes little. Some channel-specific strata contain as few as 12 customers; use this as a descriptive sensitivity check, not a significance or causal estimate. Conditioning on onboarding is not a causal mediation design and can introduce selection bias.

## Early engagement and a critical data limitation

Both channels have:

- Zero lesson starts during the first seven trial days.
- Zero lesson completions and zero lesson-active days in that window.
- Exactly one recorded session_started event per customer in the window, corresponding to onboarding.

Therefore lesson-count and active-day groups have no variation, and no association between pre-conversion lessons and conversion can be estimated. Zero variation here is not evidence that early lessons are unimportant or that real trial users do not engage.

Generator inspection explains this result. In `scripts/generate_synthetic_data.py`, product-event generation skips lesson-session creation for subscriptions without a paid start; for paid subscriptions the lesson loop begins at `paid_started_at`. Trial conversions occur after the feature window, so lesson activity is necessarily post-conversion. Using those later lessons as conversion predictors would leak the outcome into the explanation.

The same generator explicitly sets conversion probability using a channel adjustment of +0.08 for referral and -0.05 for paid social, in addition to a latent engagement propensity and an experiment-treatment adjustment. Onboarding completion is separately simulated using engagement and treatment. The channel conversion contrast is therefore partly built into the simulation; it is not a discovered real-world channel mechanism. The code defines probability shifts, not a guarantee of exactly 13 observed percentage points after cohort selection and sampling.

## Business interpretation and recommendation

1. Do not conclude that poor onboarding completion explains the paid-social gap. The measured completion rates are close and the channel gap survives both within-group and month/plan/onboarding-standardized checks.
2. In a real product, investigate campaign intent, trial offer, checkout experience, price exposure and true pre-payment usage. These explanations are hypotheses; the present data cannot rank them.
3. Instrument pre-conversion program/lesson activity, exposure timestamps and stable customer/session identifiers before proposing an engagement-led conversion intervention. Preserve the original dataset; changing a generator to add behavior would create a new simulation, not new evidence about these customers.
4. If testing onboarding, predefine an intervention and evaluate mature 14-day conversion alongside payment/refund guardrails. The observed paid-social completion association is not a forecast of experiment uplift.
5. For this existing dataset, the next supported behavioral investigation is early **paid** engagement versus later retention, with features measured before outcomes. Keep that separate from this pre-conversion question. Invoice-level diagnosis of the 110 referral and 145 paid-social paid-start customers with no payment remains another supported next step.

## Validation and reproduce

- SQL: `sql/03_onboarding_engagement.sql`.
- Saved cohort and feature rows: `results/03_onboarding_engagement.json`.
- BigQuery job and SQL assertion evidence: `results/03_execution_evidence.json`.
- Reconciliation/standardization code: `scripts/summarize_onboarding_engagement.py`; run it from any directory to reproduce `results/03_engagement_reconciliation.json` from saved results.

The SQL asserts unique first-trial customers, mapped initial plans, unique product events, preserved customer counts after feature aggregation, and valid onboarding completion membership. All five assertions passed. Output controls independently reconcile all month-plan rows and behavior partitions to pooled customer/conversion/activity counts, verify landmark exclusions, and match the prior funnel population and conversion counts exactly. No inference interval, formal outlier test, causal mediation or incremental business uplift is claimed. No persistent warehouse tables were changed, and no files were staged, committed or published.
