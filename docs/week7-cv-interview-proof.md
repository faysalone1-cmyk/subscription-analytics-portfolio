# Week 7 CV and interview proof

These are project bullets and interview stories for the SkillSpring portfolio.
They describe deterministic generated data and analytical implementation.
Do not present the metrics as customer or commercial outcomes from employment.

## CV bullets

- Built a BigQuery and dbt subscription analytics portfolio over **2.5M
  deterministic generated source records**, modeling **23 dbt models** across
  staging, intermediate, and mart layers with documented subscription, invoice,
  and customer grains.
- Reconciled monthly MRR and its movement bridge across **18 months** with zero
  reported residuals; separated June 2026's **€9.7K payment-status reduction**
  from **€7.8K churn** while explaining a **€15.2K (4.45%) net MRR increase**.
- Independently recalculated subscription conversion and customer retention in
  Python across **108 trial cohorts** and **96 retention cohorts**; the
  customer-weighted 90-day result was **82.39% (17,292 / 20,988)**, with cohort
  sizes retained to qualify channel comparisons.

### Optional testing-focused version

- Applied dbt business-rule tests and independent Python/SQL reconciliations to
  governed subscription marts; the documented mart test selection passed
  **189/189 tests**, and Python checks matched the documented metric groups
  within their stated tolerances.

Use the first three bullets as the default project entry. Replace them with the
optional testing bullet when applying to a data quality or analytics engineering
role. Keep the generated-data label in the project heading or surrounding
description.

## STAR story 1 — Separate payment status from churn in MRR movement

**Situation:** In the SkillSpring portfolio case, a positive MRR headline alone
could hide whether recurring-revenue losses came from cancellations or payment
problems.

**Task:** Build a month-level explanation that reconciles to the ending balance
and keeps payment-status movement distinct from churn.

**Action:** I modeled monthlyized subscription value at subscription-month
grain, separated new, expansion, payment-status change, contraction, and churn,
and reconciled the components to ending MRR for all 18 months. I checked the
bridge residual and compared the June components with the payment-health
definition so past-due movement was not counted as cancellation.

**Result:** The generated June example moved from **€342.4K to €357.6K**, a
**€15.2K (4.45%) increase**. The bridge showed **−€9.7K** of net
payment-status movement and **−€7.8K** of churn, with zero bridge residual.
That supports investigating failed-payment recovery separately from
cancellation behavior; it does not estimate what an intervention would recover.

**Evidence:** `../dashboard/dashboard-spec.md`, `mrr-channel-review.md`, and
the monthly bridge evidence recorded in `../../job-intelligence/skill-progress.md`.

## STAR story 2 — Analyze an onboarding experiment without overstating it

**Situation:** The portfolio needed to show how an onboarding change could be
evaluated while accounting for assignment, conversion, and refund risk.

**Task:** Analyze the simulated checklist experiment using an assignment-based
denominator, report uncertainty, and avoid turning generated results into a
real launch claim.

**Action:** I checked assignment integrity and sample-ratio balance, used
intention-to-treat outcomes, calculated confidence intervals and a retrospective
power sensitivity, and reported a refund guardrail alongside activation and
paid-start outcomes. I documented that decision thresholds were illustrative
and that the generated treatment probabilities limit causal interpretation.

**Result:** Among **8,220 simulated assignments**, seven-day onboarding
completion was **+11.10 percentage points** (95% CI **+8.99 to +13.22**), and
28-day paid start was **+3.42 points** (95% CI **+1.26 to +5.58**). Any refund
was **−0.75 points** (95% CI **−1.52 to +0.02**). I recommended setting
success and harm thresholds in advance and checking logging before a real test;
the portfolio result does not support a product launch decision.

**Evidence:** `week6-experiment-randomization-review.md`,
`week6-experiment-analysis.md`, and the Week 6 executive handoff described in
`../../job-intelligence/skill-progress.md`.

## Presentation notes

- Say “portfolio project on deterministic generated data” before citing any
  result.
- Separate what the data shows from what a business should do next.
- State the metric grain, denominator, and maturity window when discussing a
  rate.
- Do not describe the project as deployed, the findings as commercial impact,
  or the generated experiment as a real causal result.
- For a 60-second response, give the business question, one design decision,
  one validated result, and one limitation.
