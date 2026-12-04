# Executive memo: onboarding experiment

**To:** Product and Growth leadership
**Decision:** Synthetic design evaluation only; do not treat as a launch decision
**Experiment:** `onboarding_checklist_v1`
**Population:** 8,220 customers randomized at signup, analyzed by assigned variant

## Hypothesis and decision rule

The testable hypothesis is that assignment to the onboarding checklist changes
the probability of completing onboarding within seven elapsed days. The null is
no difference between assigned groups; the two-sided alternative is a
difference. For this portfolio example, define a practically meaningful lift
as at least **5 percentage points**. Call the simulated result promising if the
estimated lift is at least 5 pp, its 95% confidence interval excludes zero,
and the upper confidence limit for the 90-day refund increase is below the
provisional **+2 pp** harm margin. Both thresholds are illustrative and require
Product-owner agreement before a real experiment.

## Results

The primary rate was **35.56%** in control (1,457/4,097) and **46.67%** in
treatment (1,924/4,123), an increase of **11.10 pp** (95% CI +8.99 to +13.22
pp; two-sided p=1.48e-24). The primary result passes the illustrative 5 pp
materiality rule. The 80%-power MDE at two-sided alpha .05 was 2.98 pp using
the observed control rate and actual sample sizes; estimated power for a 5 pp
gain was 99.67%.

Paid start within 28 days increased by 3.42 pp (95% CI +1.26 to +5.58 pp).
Any refund within 90 days decreased by 0.75 pp (95% CI -1.52 to +0.02 pp),
whose upper bound is below the provisional +2 pp margin. Secondary and
guardrail p-values are supplementary; no multiplicity correction was applied.

## Recommendation, uncertainty, and next step

The generated results satisfy the example decision rule, so the portfolio
demonstrates a coherent experiment plan and assigned-variant analysis. They do
not establish impact on actual users: the source is deterministic synthetic
data and its generator directly increases treatment trial-start,
trial-to-paid, and onboarding-step probabilities. Recorded exposure is
post-assignment and incomplete, so the primary analysis correctly retains all
assigned customers rather than filtering on exposure.

For a real test, first confirm the intervention and exposure instrumentation,
then have Product approve the outcome windows, 5 pp minimum meaningful lift,
and refund margin. Run a prospective randomized test and evaluate its
pre-specified ITT estimate and uncertainty before making a rollout decision.

**Evidence:** [Assignment and randomization review](week6-experiment-randomization-review.md),
[reproducible ITT analysis and power calculations](week6-experiment-analysis.md).
