# Early paid engagement and later retention

## Question and conclusion

Among first-time paid customers, is early lesson engagement associated with later subscription or product retention, and does that relationship differ between referral and paid social?

Early lesson use is associated with later product activity in both channels. It does not show a consistent positive gradient with subscription retention at day 90. The two channels have similar week-one engagement and essentially identical conditional subscription retention. Referral's stronger trial conversion must not be interpreted as superior retention of acquired paid customers.

This analysis uses deterministic synthetic SkillSpring data through 2026-06-30. Execution time is recorded in BigQuery job metadata, not inferred from a local date. No business impact, causal effect, or statistical significance is claimed.

## Population and definitions

Each customer enters once at their earliest paid-start timestamp across all subscriptions. Require a full 90 elapsed days before the exclusive 2026-07-01 cutoff. This population is deliberately different from the earlier signup-anchored 90-day analysis: the clock now starts at first paid access, not signup.

- Features: lesson starts/completions, distinct lesson-active UTC dates, and distinct session-start IDs in [paid start, paid start + 7 days). Zero activity remains in the denominator.
- Landmark: customer has at least one active or past-due subscription at day 7. Customers without one are reported separately, then excluded from the conditional behavior comparison so the early observation window is separated from later outcomes. This changes the estimand to day-7 subscribers, not all paid customers. Short interruptions or limited exposure inside the first week can still influence activity; the design is descriptive, not causal.
- Subscription retained at day 90: any subscription is active or past_due at that instant. Also report active-only and past-due-only outcomes separately. Reconstruct states from the latest lifecycle event at or before each landmark, breaking ties by event sequence/ID; do not use the June snapshot to infer historical state. A later new subscription/reactivation counts if active/past_due at day 90; this is customer-level state retention, not uninterrupted survival of the original subscription.
- Product retained: at least one lesson start/completion strictly after day 60 through day 90, consistent with the governed product-retention definition. Product events must precede the reporting cutoff.
- Initial plan: original plan of the first paid-start subscription, not a future current plan. Standardization uses stable plan code, not exact historical version.

## Cohort coverage and early losses

| Measure | Referral | Paid social |
|---|---:|---:|
| Mature first-paid customers | 3,312 | 3,423 |
| Excluded: incomplete 90-day window | 679 | 688 |
| Subscribed at day 7 | 3,206 | 3,282 |
| Not subscribed at day 7 | 106 | 141 |

The early-loss shares are 3.20% for referral (106/3,312) and 4.12% for paid social (141/3,423). These are not permanent churn labels: two referral and four paid-social customers outside the day-7 subscribed group are subscribed again at day 90. Early losses are shown rather than silently removed.

Across all six channels, the maturity calculation reproduces 20,988 eligible first-paid customers and 17,292 product-retained customers, matching historical governed-metric evidence. This does not claim that the historical mart itself was rebuilt or queried today.

## Full mature cohort versus day-7 subscribers

| Population / outcome | Referral | Paid social |
|---|---:|---:|
| All mature paid customers: Subscription retained at day 90 | 88.13% | 87.35% |
| All mature paid customers: Active subscription at day 90 | 87.20% | 86.21% |
| All mature paid customers: Lesson activity in days 61–90 | 81.70% | 82.91% |
| Subscribed at day 7: Subscription retained at day 90 | 90.99% | 90.98% |
| Subscribed at day 7: Active subscription at day 90 | 90.02% | 89.79% |
| Subscribed at day 7: Lesson activity in days 61–90 | 84.34% | 86.38% |

Among day-7 subscribers, subscription retention is nearly identical (90.99% versus 90.98%). Referral has 31 past-due-only customers at day 90 versus 39 for paid social, explaining the difference between broader subscribed and active-only rates. Product retention is lower for referral (84.34% versus 86.38%), so the channel favored by acquisition conversion is not automatically favored by later usage. These are selected paid populations; comparing them cannot establish a causal channel effect.

## First-week engagement among day-7 subscribers

| Measure | Referral | Paid social |
|---|---:|---:|
| Started at least one lesson | 1,737 / 3,206 (54.18%) | 1,781 / 3,282 (54.27%) |
| Completed at least one lesson | 1,522 / 3,206 (47.47%) | 1,573 / 3,282 (47.93%) |

## Relationship with later outcomes

The following rates all condition on being subscribed at day 7. Include bucket sizes to avoid interpreting percentages without their denominators.

| Lessons started in week one | Referral customers | Referral subscription retention | Referral product retention | Paid-social customers | Paid-social subscription retention | Paid-social product retention |
|---|---:|---:|---:|---:|---:|---:|
| 0 | 1,469 | 90.81% | 78.83% | 1,501 | 90.74% | 82.08% |
| 1 | 1,254 | 91.31% | 88.52% | 1,257 | 91.49% | 89.58% |
| 2+ | 483 | 90.68% | 90.27% | 524 | 90.46% | 91.03% |

Product retention rises from 78.83% to 90.27% across referral's 0 versus 2+ lesson-start groups, and from 82.08% to 91.03% for paid social. Subscription retention has no consistent increasing pattern across those same groups. At least one lesson completion shows a similar product-activity association; all start/completion/active-day/session bucket counts are retained in the JSON output.

## Cohort and initial-plan sensitivity

Use January 2025–March 2026 first-paid cohorts for standardization; April includes only individually mature early starts and is not a fully observed calendar cohort. Pool both channels to obtain common paid-start-month × initial-plan weights. All 60 strata are represented by both channels, covering 6,471 day-7 subscribers. Minimum channel cell size is nine: this is a descriptive sensitivity check, not a precision guarantee.

| Common month/plan mix: day-7 subscribers | Referral | Paid social |
|---|---:|---:|
| Subscription retention | 90.94% | 91.06% |
| Active-only subscription retention | 89.96% | 89.90% |
| Product retention | 84.44% | 86.41% |

The channel interpretation is unchanged. Additional channel standardizations matching engagement-bin mix preserve this pattern, but are sparse in places and exclude non-common-support cells; exact populations and support sizes are in the validation artifact. They are not causal adjustments.

A separate within-channel sensitivity check compares each engagement bucket using the same month/initial-plan weights, retaining only strata represented in all three buckets:

| Channel | Week-one lesson starts | Standardized subscription retention | Standardized product retention |
|---|---|---:|---:|
| referral | 0 | 90.73% | 78.85% |
| referral | 1 | 91.44% | 88.63% |
| referral | 2+ | 90.25% | 89.46% |
| paid_social | 0 | 90.65% | 81.98% |
| paid_social | 1 | 91.60% | 89.47% |
| paid_social | 2+ | 89.42% | 90.36% |

Referral support: 59/60 strata, 3,178/3,196 customers; paid social: 58/60 strata, 3,248/3,275 customers. Small cells can contain one customer. Product association persists, but subscription retention remains non-monotonic. This is exploratory evidence, not proof that increasing lessons causes retention or that subscription effects are absent.

## Interpretation limits and business recommendations

1. Treat absence of any week-one lesson as a potential **later product inactivity** signal in either channel. Test a targeted first-lesson intervention, using later product activity as an outcome and subscription retention/refunds as separate guardrails. Do not promise the observed 0-versus-2+ gap as incremental uplift.
2. Do not present lesson engagement as a validated subscription-churn predictor from this analysis. Evaluate a customer risk model out of time, with calibration and plan/renewal controls, before operational use.
3. Keep channel acquisition and post-payment quality decisions separate: referral's stronger trial conversion does not imply stronger product retention after payment. These populations have been selected by conversion, so channel differences can reflect selection as well as mix.
4. Investigate early subscription interruptions and unpaid invoices separately. The day-7 losses are a distinct issue from low recorded product activity; the current query does not assign reasons or financial loss to them.
5. Annual-plan subscribers have no scheduled first renewal within 90 days. All initial-annual day-7 subscribers in both channels remain subscribed at day 90 in this dataset; that ceiling limits discrimination. Monthly initial-plan groups have lower subscription retention, which is why plan-standardized comparisons matter.
6. The generator uses a latent engagement propensity to simulate product sessions and also influence churn. Activity is generated only while access remains, creating additional dependence between later product use and subscription outcomes. The positive usage association is partly expected from those shared simulation assumptions. Feature/outcome separation reduces leakage; it does not eliminate confounding, reverse-causality concerns or selection bias. These results concern synthetic data, not real commercial effects.

## Evidence and reproduction

- Executable BigQuery script: `sql/04_paid_engagement_retention.sql`.
- Saved aggregate results for all six channels and all feature partitions: `results/04_paid_engagement_retention.json`.
- Successful BigQuery job and assertions: `results/04_execution_evidence.json`.
- Reproducible output reconciliation and sensitivity analysis: `scripts/summarize_paid_engagement_retention.py`; writes `results/04_paid_engagement_validation.json`.

All 12 SQL assertions passed: unique keys, dimension matching, historical-state validity and coverage, feature-row preservation, nested active/subscribed outcomes, and independent product-retained membership reconciliation. Output checks reconciled feature buckets and month-plan groups to their customer/activity/outcome totals, verified rate bounds and payment-lapse decomposition, and preserved visible day-7 exclusions.

The initial SQL attempt failed on an ambiguous subscription join before results were produced; the corrected script succeeded. No persistent warehouse tables were changed. No unrelated project files were edited, and no files were staged, committed or published.
