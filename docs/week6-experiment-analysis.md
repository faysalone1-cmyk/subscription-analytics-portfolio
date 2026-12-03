# Week 6 experiment plan and analysis

## Decision summary

In this deterministic synthetic experiment, the treatment assignment is
associated with an 11.10 percentage-point increase in onboarding completion
within seven days (95% Wald CI: +8.99 to +13.22 pp). The primary contrast is
large relative to the estimated 2.98 pp minimum detectable effect at 80% power.
The 28-day paid-start secondary outcome is +3.42 pp (95% CI: +1.26 to +5.58
pp). The 90-day refund guardrail is -0.75 pp (95% CI: -1.52 to +0.02 pp).

These are simulated portfolio results, not commercial evidence and not a
recommendation to launch a real product change. They demonstrate an assigned-
variant analysis on generated data. Before a real test, verify intervention and
exposure logging, then obtain Product approval for the outcome windows and
refund harm threshold.

## Experiment plan

| Element | Pre-specified definition |
|---|---|
| Experiment | `onboarding_checklist_v1`, synthetic assignment data |
| Randomization and analysis unit | One customer; one row per customer and experiment |
| Allocation | 1:1 control and treatment, randomized at signup |
| Primary outcome | At least one `onboarding_completed` event from assignment through 7 elapsed days, inclusive; denominator is every assigned customer |
| Secondary outcome | At least one paid start from assignment through 28 elapsed days, inclusive; denominator is every assigned customer |
| Guardrail | At least one refund from assignment through 90 elapsed days, inclusive; denominator is every assigned customer |
| Maturity cutoff | Exclusive UTC cutoff `2026-07-01`; the assignment audit verified full 90-day follow-up for all assigned customers |
| Statistical plan | One two-sided primary test at alpha 0.05; report absolute risk difference and 95% interval. Secondary and guardrail estimates are interpreted with intervals; p-values are supplementary and no multiplicity correction is applied. |
| Guardrail threshold | Maximum acceptable refund increase of +2.0 pp, provisional for this portfolio example and not an approved Product policy |

The primary outcome includes assigned customers without an onboarding-start
event. It is intentionally distinct from the governed activation mart, whose
denominator starts at first onboarding start. The analysis does not condition
on trial start, paid start, or recorded exposure, all of which are post-
assignment and may be affected by treatment.

## Power and minimum detectable effect

Using the observed control primary-outcome rate of 35.56% as the planning
baseline, the observed 4,097 control and 4,123 treatment assignments give an
estimated MDE of 2.98 percentage points at 80% power, two-sided alpha 0.05, and
equal planned allocation. Under the same normal approximation, a 5 pp
improvement would have 99.67% power at this sample size; about 1,477 customers
per arm would be needed for 80% power to detect 5 pp.

This retrospective sensitivity calculation uses the observed control rate. It
is not prospective assurance or a guarantee of precision. The detectable
effect for a real test should reflect the business decision and intervention
cost. A non-significant result is not proof of no effect; interpret the
confidence interval and MDE together.

## Results

| Outcome | Control | Treatment | Difference, treatment minus control | 95% CI | Two-sided p-value |
|---|---:|---:|---:|---:|---:|
| **Primary: onboarding complete within 7 days** | 1,457 / 4,097 (35.56%) | 1,924 / 4,123 (46.67%) | **+11.10 pp** | +8.99 to +13.22 pp | 1.48e-24 |
| Secondary: paid start within 28 days | 2,053 / 4,097 (50.11%) | 2,207 / 4,123 (53.53%) | +3.42 pp | +1.26 to +5.58 pp | 0.0019 |
| Guardrail: any refund within 90 days | 150 / 4,097 (3.66%) | 120 / 4,123 (2.91%) | -0.75 pp | -1.52 to +0.02 pp | 0.056 |

The refund interval's upper bound is below the provisional +2 pp harm margin.
This is compatible with no material increase under that chosen threshold, but
does not establish that real-population refund risk is identical or lower.

## Interpretation and caveats

The source generator deliberately changes treatment customers' trial-start,
trial-to-paid, and onboarding-step probabilities. Its `first_exposed_at` field
is recorded only for some trial starters, so it is post-assignment and not a
safe primary-analysis filter. The assigned-variant comparison estimates the
synthetic generator's contrast, not the causal effect on actual customers.

Intervals are unadjusted Wald intervals for risk differences; p-values use a
pooled two-proportion z-test. A production analysis should follow the approved
statistical plan and assess sensitivity to the interval method, missing
outcomes, instrumentation failures, and repeated or overlapping tests.

## Reproduction

The analysis script reads assignment, product-event, subscription, invoice,
payment-attempt, and refund tables in BigQuery, reduces the joins to one
customer row, and prints JSON. It creates no warehouse objects or files.

```bash
GOOGLE_CLOUD_PROJECT=skillspring-analytics \
  .venv/bin/python scripts/analyze_week6_experiment.py
```

Assignment checks are documented in
[`week6-experiment-randomization-review.md`](week6-experiment-randomization-review.md)
and reproduced by `scripts/validate_week6_experiment.py`.
