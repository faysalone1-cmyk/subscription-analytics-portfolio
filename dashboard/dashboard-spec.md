# Week 7 dashboard data contract and layout

## Implementation status — 2026-12-23

The saved Looker Studio report remains the primary dashboard deliverable. A
separate, local HTML companion is available at `dashboard/html/index.html`.
It uses the same seven governed marts through the aggregate-only snapshot in
`dashboard/html/dashboard_data.js`; the browser page does not connect to
BigQuery. The exporter at `dashboard/html/export_dashboard_data.py` checks the
expected row coverage before writing the snapshot.

The HTML companion currently has three tabs: Executive Overview, Conversion &
Payments, and Activation & Retention. It supports snapshot-month MRR selection;
independent trial-month/channel and invoice-month/channel filters; activation
month/platform filters; paid-start month/channel filters; and a revenue-
retention reporting-month selector. Each rate is recomputed from summed
numerator and denominator fields, with eligible counts displayed. These are
local selector scopes and do not imply a cross-mart global filter.

Faisal reviewed the HTML dashboard appearance and approved the warm editorial
theme. The portable copy is available at `dashboard/html/skillspring-dashboard.html`.
Its data is a static aggregate snapshot. The Looker Studio
Activation & Retention page is built; its activation and retention tables no
longer include Record Count and now sort by cohort month in ascending order.
The table cleanup was confirmed in viewer mode on 2026-12-22. Its broader
layout/legibility review, source reconciliation, and final viewer evidence
remain pending. A follow-up review attempt on 2026-12-23 was blocked because
desktop control did not expose the saved report. The report still has four
pages, so its structure must be reconciled with the three-page contract. The
local HTML companion is not evidence that the Looker Studio report has passed
acceptance.

## Purpose

Build a three-page Looker Studio dashboard over the existing BigQuery marts.
It should help Product, Growth, Finance, and Payments answer how recurring
revenue, conversion, payment health, activation, and retention are moving. Use
the existing `skillspring_analytics` dataset, governed metric definitions, and
the generated-data caveat. This is a layout and source contract; the report
itself is the next implementation artifact.

## Reporting boundary

- Warehouse project and region: `skillspring-analytics`, EU.
- Source dataset: `skillspring_analytics`.
- Source cutoff: June 30, 2026. Show this prominently in the report header.
- Currency: EUR. MRR and ARR are operational run-rate measures, not cash
  collected or recognized revenue.
- Cohorts and maturity are metric-specific. Show the period used for each KPI;
  do not imply that every card describes the same customer cohort or date.
- Use one mart per chart or scorecard. Do not join marts with different grains
  inside Looker Studio; that can duplicate amounts and counts.

## Dashboard pages

### 1. Executive overview

**Header:** `SkillSpring subscription health`, source cutoff, and short note
that the underlying data is deterministic and generated.

**Scorecards:**

| Card | Mart and period | Display rule |
|---|---|---|
| Ending MRR | `mart_subscription_mrr_monthly`, latest `snapshot_month` | EUR, show month-end period |
| ARR | Same latest snapshot | EUR; label as ending MRR × 12 operational run rate |
| Active subscriptions | Same latest snapshot | Count, never label as active customers |
| Trial-to-paid conversion | `mart_trial_to_paid_conversion`, latest mature `trial_start_month` | `SUM(converted_trial_count) / SUM(eligible_trial_count)`; the unit is a trial subscription, not a customer; show cohort month |
| 7-day onboarding completion | `mart_onboarding_activation`, latest mature `onboarding_start_month` | `SUM(activated_customer_count) / SUM(eligible_onboarding_customer_count)`; show start month |
| 90-day retained customers | `mart_customer_retention_90d`, latest mature `paid_start_month` | `SUM(retained_customer_count) / SUM(eligible_paid_start_customer_count)`; show paid-start cohort month |

**Charts:**

1. Month-end ending MRR trend from `mart_subscription_mrr_monthly`.
2. Monthly MRR bridge components from the same mart: new, expansion, signed
   payment-status change, contraction, and churn. Keep ending MRR as a separate
   line or balance; do not stack the ending balance with movement amounts.
3. Compact operating-health table with `mrr_bridge_difference_eur` for
   reconciliation transparency.

### 2. Conversion and payments

1. Trial-to-paid rate by trial-start month and acquisition channel, from
   `mart_trial_to_paid_conversion`. Its unit is a trial subscription. Derive
   the portfolio or channel rate by summing converted and eligible subscription
   counts first, then divide. Show eligible trial count beside rates; do not
   average cohort rates.
2. Ending MRR and active subscriptions by snapshot month and acquisition
   channel, from `mart_subscription_mrr_by_channel`. Keep this as a channel
   comparison and use the monthly portfolio mart for the total MRR bridge.
3. Invoice collection and first-attempt success by invoice-issue month and
   channel, from `mart_payment_health_monthly`. Use their own denominators:
   mature eligible invoices for collection, attempted invoices for
   first-attempt success.
4. Payment recovery rate by invoice-issue month and channel, from the same
   payment-health mart. Show failed mature invoice count so users can see the
   denominator; a null rate means there were no eligible failed invoices.
5. Optional refund detail: invoice refund rate and refund amount rate from
   `mart_payment_health_monthly`, kept separate because one counts invoices
   and the other measures refunded EUR over collected EUR.

### 3. Activation and retention

1. Seven-day onboarding completion by onboarding-start month and platform,
   from `mart_onboarding_activation`. Plot the rate from summed activated and
   eligible customer counts; show cohort size.
2. Ninety-day retention by paid-start month and acquisition channel, from
   `mart_customer_retention_90d`. Show mature eligible paid-start customers
   beside retained counts and rate. Small cohorts should remain visible with
   their denominators; their rate estimates are unstable.
3. Monthly customer revenue retention from
   `mart_customer_revenue_retention_monthly`: GRR, NRR, and logo churn. Keep
   the three measures distinct; NRR may exceed 100%. Show payment-lapse counts
   beside logo churn because past-due customers are excluded from the churn
   numerator.

## Filter behavior

- Use chart-local date controls whose labels match the mart's cohort date:
  snapshot month, trial-start month, invoice-issue month, onboarding-start
  month, or paid-start month.
- Apply acquisition-channel filters only to channel-grain marts. The portfolio
  MRR mart and activation mart have no channel dimension; do not imply a global
  channel filter affects those charts.
- Apply platform filters only to the activation mart.
- Keep report-level filters limited to the source cutoff and explanatory
  controls. Avoid blended cross-mart filters unless their behavior is tested
  and clearly disclosed.

## Visual and interpretation rules

- Use consistent colors for the same measure across all pages; keep control
  and treatment experiment colors out of the commercial-metrics pages.
- Display counts and observation windows wherever a rate appears.
- Recalculate weighted rates from numerator and denominator fields. Never use
  an unweighted average of channel or monthly rates for the portfolio total.
  The denominator defines the equal-weight unit for each metric: a trial
  subscription for trial conversion, an invoice for payment rates, and a
  customer for customer retention/activation rates.
- Exclude immature trial, activation, invoice, and retention cohorts according
  to each mart's existing rules; do not add a second, conflicting cutoff.
- Add a note that channel comparisons are descriptive and not causal.
- Keep experiment results in the experiment analysis and memo; do not mix the
  generated treatment effect into ongoing business KPI cards.

## Source inventory

| BigQuery relation | Grain | Intended dashboard use |
|---|---|---|
| `mart_subscription_mrr_monthly` | Calendar snapshot month | Portfolio MRR/ARR, active subscriptions, monthly bridge |
| `mart_subscription_mrr_by_channel` | Snapshot month × acquisition channel | Channel MRR and active subscription comparison |
| `mart_trial_to_paid_conversion` | Mature trial-start month × acquisition channel | Trial conversion |
| `mart_payment_health_monthly` | Invoice-issue month × acquisition channel | Collection, first-attempt success, recovery, invoice and amount refund rates |
| `mart_onboarding_activation` | Onboarding-start month × platform | 7-day activation |
| `mart_customer_retention_90d` | Mature first paid-start month × acquisition channel | 90-day customer retention |
| `mart_customer_revenue_retention_monthly` | Monthly opening customer cohort transition | GRR, NRR, logo churn, payment lapses |

## Build sequence and acceptance checks

1. Connect the seven existing marts as separate Looker Studio BigQuery sources.
2. Build the executive overview scorecards and MRR movement views first.
3. Add conversion/payment and activation/retention pages using the same
   metric-dictionary definitions and denominator rules.
4. Verify each scorecard against its source mart, confirm cohort labels and
   maturity windows, and check that channel/platform controls affect only the
   relevant charts.
5. Add a short metric-movement investigation explaining one material movement
   using the MRR bridge, then capture the final dashboard evidence in the
   portfolio case study.
