# Week 6 experiment assignment and randomization review

## Decision

The assignment records are structurally usable for an intention-to-treat (ITT)
analysis. The 1:1 allocation shows no sample-ratio-mismatch signal, the checked
pre-assignment characteristics are acceptably balanced by a descriptive SMD
review, and every assigned customer has a complete 90-day window at the
warehouse cutoff. These checks do not prove that the experiment was correctly
randomized or that treatment caused an outcome; the synthetic generator is the
source of the assignment mechanism.

## Design and source

- Experiment: `onboarding_checklist_v1`.
- Source: `skillspring-analytics.skillspring_raw.experiment_assignments`, joined
  to the canonical customer table on `customer_id`.
- Randomization unit: customer, one assignment per customer and experiment.
- Intended allocation: 50% control, 50% treatment.
- Assignment dates: January 1 through March 31, 2026 UTC.
- Exclusive data cutoff: July 1, 2026 UTC.
- Full follow-up requirement checked here: 90 elapsed days after assignment.
- All assignment and baseline checks are reproduced by
  `scripts/validate_week6_experiment.py`.

The source generator assigns a variant at signup. It modestly increases trial
start probability for treatment, increases trial-to-paid conversion probability,
and raises the probability of completing each onboarding step. The assignment
table's `first_exposed_at` is populated only for a subset of trial starters, so
exposure is post-assignment and potentially treatment-affected. The generator
is deterministic synthetic data, not a record of a real product experiment.

## Validation results

| Check | Result | Interpretation |
|---|---:|---|
| Assigned customers | 8,220 | 4,097 control; 4,123 treatment |
| Observed treatment share | 50.16% | Near intended 50% allocation |
| 1:1 sample ratio check | χ² = 0.082; p = 0.774 | No SRM alert at p < 0.001 |
| Duplicate customer/experiment rows | 0 | Assignment key is unique in this extract |
| Missing assignment or baseline fields | 0 | No missing required fields in the joined rows |
| Invalid variant values | 0 | All records are control or treatment |
| Assignment before signup / not at signup | 0 / 0 | Timing matches generated assignment rule |
| Exposure before assignment | 0 | Exposure timestamps are chronological |
| Incomplete 90-day follow-up | 0 | Every assignment matures by the exclusive cutoff |
| Largest absolute categorical SMD | 0.0484, acquisition channel | Below the 0.10 review heuristic across all checked fields |

Maximum absolute level-wise standardized mean differences were 0.0484 for
acquisition channel, 0.0303 for country, 0.0311 for device, 0.0397 for learning
goal, and 0.0124 for signup month. These are descriptive diagnostics; 0.10 is a
review heuristic, not a hypothesis-test threshold or proof of valid
randomization.

Recorded exposure was 83.82% in control and 84.82% in treatment. Because the
generator conditions exposure recording on trial start, and treatment changes
trial-start probability, do not restrict the primary analysis to exposed users.
The primary comparison must preserve all assigned customers in their original
variant (ITT). Exposure-based results can only be secondary and clearly
labelled as selected, post-assignment comparisons.

## Metric-weighting note

For any pooled customer-level rate, each eligible customer contributes one
binary outcome. A subgroup with two eligible customers therefore contributes
two customer outcomes to the pooled numerator and denominator; it is not given
the same weight as a subgroup with hundreds of customers. Its subgroup rate is
nevertheless highly uncertain. Report its denominator and avoid treating the
observed rate as a stable ranking. Do not apply arbitrary weights to make small
subgroups count less in the pooled customer-level rate.

## Implications for the next analysis

Define the primary outcome over all randomized customers, for example
completion of onboarding within seven elapsed days of assignment, after
confirming event availability for all assigned users. Do not use the paid-start
retention mart as the primary experiment outcome: it conditions on paid start,
a post-assignment event that treatment may change. Pre-specify any secondary
conversion outcome and refund or payment-health guardrail at the assigned
customer denominator, with explicit observation windows. Week 6 still needs
outcome definition, power/MDE reasoning, treatment-effect estimation, and an
executive decision memo.

## Reproduction

From the repository root, with the existing Google Cloud credentials available:

```bash
GOOGLE_CLOUD_PROJECT=skillspring-analytics \
  .venv/bin/python scripts/validate_week6_experiment.py
```

The audit only reads existing BigQuery tables. The JSON result is printed to
the terminal and is not written to a credential or data file.
