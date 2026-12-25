# SkillSpring: Building trusted subscription analytics

**An end-to-end analytics portfolio project connecting subscription revenue, payment health, customer retention, and experimentation.**

**Author:** Faisal Mughal
**Tools:** SQL, BigQuery, dbt Core, Python, pandas, NumPy, Git/GitHub, Looker Studio
**Data:** 2,512,863 deterministic generated records across nine source tables, January 2025–June 2026
**Status:** Core modeling and analysis are implemented. The dashboard is in final build and review; visual acceptance is still pending.

## The business problem

SkillSpring is a fictional learning app offering free trials and monthly or annual subscriptions. Product, Growth, and Finance need to understand which onboarding or payment improvements could support conversion and retention without increasing refunds.

Answering that question requires more than a revenue chart. Annual invoices and monthly recurring revenue measure different things. A failed payment can remove active recurring revenue before a subscription is canceled. Recent customers may not yet have had enough time to convert or demonstrate retention. Without explicit definitions, each team could reach a different conclusion from the same data.

I built a reproducible analytics foundation to make those distinctions visible, validate the resulting metrics, and turn them into decision-focused analysis.

## My contribution

I developed the source-data contract and reproducible generated dataset, modeled the data in BigQuery with dbt, documented business definitions, and implemented reconciliation controls. I used Python to independently recalculate key metrics, investigate retention by acquisition channel, and analyze a simulated onboarding experiment. The work is version-controlled with a review workflow and credential-free continuous integration checks.

The portfolio demonstrates an implemented analytical workflow. It does not claim production deployment, real customer outcomes, or commercial impact.

## From source records to governed metrics

The data covers customers, plan versions, subscriptions, lifecycle changes, invoices, payment attempts, refunds, product events, and experiment assignments. I transformed these sources through staging, intermediate, and reporting layers, with 23 dbt models documented in the project evidence.

I defined what one row represents before joining tables. Payment attempts are reduced to invoice-level outcomes before collection metrics are aggregated; subscription-month snapshots support recurring revenue; customer-level cohorts support retention. This prevents repeated payment attempts or product events from multiplying revenue and customer counts.

The reporting layer brings together:

- Monthly recurring revenue, ARR, and an explanation of monthly MRR movement.
- Trial-to-paid conversion using mature 14-day trial windows.
- Invoice collection, first-attempt success, payment recovery, and refunds.
- Onboarding completion within seven days of first onboarding start.
- Customer retention with a complete 90-day observation window.
- Customer-cohort gross revenue retention, net revenue retention, and logo churn.

Annual subscription prices are divided by 12 for MRR, while invoice collections retain their cash amounts. Past-due subscriptions are excluded from active MRR, with payment-status movements tracked separately from cancellations. Portfolio rates are calculated from summed numerators and denominators rather than averages of segment percentages.

## Making the numbers reviewable

I used dbt tests for keys, relationships, accepted values, and business rules, supported by independent SQL reconciliation. The documented marts test selection passed **189 of 189 tests**. The project declares 273 dbt data tests; that declaration is distinct from a single full-project execution result.

The MRR bridge reconciles across all 18 reporting months with zero reported residual. Channel-level balances and movement components also reconcile to portfolio totals.

Python validation separately recalculates monthly active subscriptions, MRR and ARR, trial conversion, and 90-day retention from modeled warehouse inputs. It matches 18 monthly revenue groups, 108 trial-conversion groups, and 96 retention groups within the documented tolerances. This catches calculation and aggregation differences, although it cannot detect upstream errors shared by both implementations.

## Finding 1: Revenue growth concealed a payment-related drag

In June 2026, ending MRR increased from **€342,398.57 to €357,646.58**, a gain of **€15,248.01, or 4.45%**.

| June MRR movement | EUR |
|---|---:|
| New subscriptions | +30,743.08 |
| Expansion | +3,855.00 |
| Net payment-status change | −9,688.21 |
| Contraction | −1,896.00 |
| Churn | −7,765.86 |
| Net movement | +15,248.01 |

The positive headline masks a net payment-status loss larger than the churn component. Treating every reduction as cancellation would obscure that distinction and could direct attention toward the wrong intervention.

**Recommendation:** Investigate the invoice-failure and recovery patterns behind payment-status losses alongside cancellation behavior. The bridge identifies a diagnostic priority; it does not establish how much revenue an intervention would recover.

Amounts above are rounded to cents; reconciliation uses the underlying precision.

## Finding 2: Channel retention differences did not justify reallocating spend

Across **20,988 eligible customers**, **17,292** met the retention definition, giving a customer-weighted 90-day retention rate of **82.39%**. Retention means at least one lesson start or completion strictly after day 60 through day 90 following the first paid start.

Affiliate had the highest observed retention at **83.14%**, while referral had the lowest at **81.70%**. The spread was only **1.44 percentage points**. Some individual month/channel cohorts contained as few as two eligible customers, making their rates unstable.

**Recommendation:** Do not reallocate acquisition spending on this descriptive ranking alone. Examine cohort and customer mix, and use the pattern to develop an onboarding or engagement hypothesis. The comparison does not establish that acquisition channel causes retention differences.

![Customer-weighted 90-day retention by acquisition channel](assets/week5-retention-by-channel.svg)

The chart's vertical axis begins at 80% to expose the narrow range, which visually magnifies differences. The underlying data is generated.

## Finding 3: The experiment demonstrated analysis discipline, not a launch result

I analyzed a simulated onboarding checklist experiment with **8,220 assigned customers**, using all assigned customers as the denominator rather than filtering to those who subsequently started a trial or recorded an exposure. Assignment checks found no duplicate or invalid rows, no detected sample-ratio mismatch at the conventional 5% threshold, and complete 90-day follow-up.

| Outcome | Treatment minus control | 95% confidence interval |
|---|---:|---:|
| Onboarding completed within seven days | +11.10 percentage points | +8.99 to +13.22 |
| Paid start within 28 days | +3.42 percentage points | +1.26 to +5.58 |
| Any refund within 90 days | −0.75 percentage points | −1.52 to +0.02 |

The analysis includes a retrospective power sensitivity calculation, with an estimated 2.98-percentage-point minimum detectable primary effect at 80% power. The refund interval is below the illustrative +2-point harm threshold, but that threshold is provisional rather than an approved business policy.

The generator deliberately changes treatment probabilities. These estimates therefore demonstrate the analytical method on generated data, rather than a causal effect on actual learners.

**Recommendation:** For a real test, agree the success and harm thresholds in advance, verify intervention and exposure logging, and set sample size prospectively. The generated result supports no real product launch decision.

## What this project delivers

SkillSpring provides a reproducible source-to-metric workflow, documented business definitions, reconciliation evidence, Python validation, and analyses that distinguish observations from decisions. The work demonstrates how I connect financial and product questions with data modeling and analytical judgment.

The dashboard is being completed over the existing governed marts. A local HTML companion at [`dashboard/html/index.html`](../dashboard/html/index.html) now presents the three agreed sections and offers month, channel, and platform filters over an aggregate-only generated snapshot. Each filtered rate is recalculated from summed numerator and denominator counts, and the MRR trend selection updates its monthly bridge. It is a local snapshot rather than a live warehouse connection.

The [portable interactive dashboard](../dashboard/html/skillspring-dashboard.html)
presents the governed aggregate snapshot in three views. Month, channel and
platform filters apply to their respective metrics. The MRR trend selects a
month and the bridge explains its movement. The snapshot uses generated
demonstration data and does not query BigQuery from the browser.

The separate Looker Studio report has four pages. Its final layout and source
reconciliation review remains open. The HTML dashboard is available directly
from this repository and can be rebuilt using the instructions in
[the dashboard guide](../dashboard/html/README.md).


![Executive dashboard preview](assets/dashboard-overview.svg)

*Static preview of the Executive Overview, generated from the same aggregate snapshot as the interactive dashboard.*

## Scope and limitations

All records and business findings are generated. MRR and ARR are operational run-rate measures, not recognized accounting revenue. Channel findings are descriptive, experiment intervals are unadjusted Wald intervals, and the power calculation is retrospective. The validation evidence covers documented runs; it does not establish live freshness monitoring, incremental-model reliability, or production service levels.

## Explore the evidence

- [Project overview and reproduction instructions](../README.md)
- [Architecture](architecture.md) and [dimensional model design](dimensional-model-design.md)
- [Metric dictionary](metric-dictionary.md)
- [MRR channel reconciliation](mrr-channel-review.md)
- [Python metric validation](week-5-python-validation.md)
- [Retention investigation](retention-by-channel-analysis.md)
- [Experiment assignment audit](week6-experiment-randomization-review.md) and [experiment analysis](week6-experiment-analysis.md)
- [Dashboard specification](../dashboard/dashboard-spec.md)
