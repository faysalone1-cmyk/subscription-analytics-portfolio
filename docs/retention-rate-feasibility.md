# Retention Rate Feasibility Review

Status: definitions confirmed by Faisal on 2026-12-02; mart built and validated.

## Feasibility

The existing `fct_subscription_mrr_monthly` has one row per subscription per calendar month and includes `customer_id`, lifecycle status, and active MRR. Aggregating it to customer-month grain makes it possible to compare the opening active customer cohort with the next month without joining invoice attempts or multiplying subscription rows.

`sql/analysis/retention_rate_feasibility.sql` reports one row per month-to-month transition and deliberately separates missing snapshots, payment-status lapses, canceled customers, and other zero-active states.

## Candidate calculations

- **GRR candidate:** sum of each opening customer's ending active MRR capped at that customer's opening active MRR, divided by opening active MRR. The cap excludes expansion. Under the current active-MRR convention, a move to `past_due` reduces retained MRR; the query flags those cases separately so the owner can decide whether GRR should include payment failures or use a different contract.
- **NRR candidate:** ending active MRR for the opening customer cohort divided by its opening active MRR. This includes expansion from additional subscriptions for existing customers, excludes customers newly active only at month end, and can exceed 100%.
- **Logo churn candidate:** canceled opening active customers with no active or `past_due` subscription at month end, divided by observed opening active customers. Customers who are only `past_due` are reported as payment lapses rather than classified as churn.

Faisal confirmed these working operational definitions on 2026-12-02. They are approved for this portfolio implementation; they remain synthetic analytical metrics rather than claims about a live product. The query also reports zero-active customers in other statuses and missing month-end snapshots; any nonzero counts need investigation before rates are treated as complete. It excludes the final available snapshot month because no following month exists to observe a complete transition.

## Evidence and blocker

The model SQL and metric dictionary confirm the required monthly subscription grain, customer key, status, and active MRR fields. The first local execution exposed a terminal-month edge case: it emitted a July row despite having no next-month snapshot. The query was corrected to exclude the final available snapshot month and then run successfully from the authenticated local terminal with the repository's Cloud SDK config. The complete result contains 17 month-to-month transitions, from February 2025 through June 2026. Every transition has zero missing ending snapshots and zero other zero-active statuses. Monthly payment-lapse counts range from 10 to 199; canceled-logo-loss candidates range from 23 to 674. Across the complete series, GRR ranges from 94.05% to 95.24%, NRR from 94.05% to 96.43%, and logo churn excluding past-due from 3.23% to 4.02%. Faisal approved these operational definitions for the portfolio on 2026-12-02. The source remains a deterministic synthetic dataset, so the results do not describe live commercial performance.

## Validated mart results

`mart_customer_revenue_retention_monthly` contains 17 monthly transitions
from February 2025 through June 2026. Across all transition rows, summed
opening active MRR is EUR 3,198,718.38 across 162,784 opening-customer months.
The MRR-weighted GRR is 94.67%; MRR-weighted NRR is 95.80%. Count-weighted
logo churn excluding past-due is 3.73%. There are 1,282 payment-lapse
customer-months. No month has a missing ending snapshot or an unexplained
zero-active status. These portfolio-wide rates are weighted from summed
numerators and denominators, not averages of monthly percentages.

## Validation

`dbt parse --no-partial-parse` completed successfully on 2026-12-02. The
selected model build created 17 rows, processed 17.6 MiB, and passed all eight
attached tests (`PASS=9 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=9`). Afterward,
the full mart selection passed all 189 tests with zero warnings or errors
(`PASS=189 WARN=0 ERROR=0 SKIP=0 NO-OP=0 TOTAL=189`). The independent reconciliation query in
`sql/validation/customer_revenue_retention_monthly_validation.sql` returned
zero violations. The approved activation window is seven elapsed days, inclusive
of day seven, with a fully mature denominator.

## Next steps

1. Ensure the activation policy approval is reflected consistently in the dictionary and evidence note.
2. Review the full staged Week 4 diff for scope, documentation consistency, and repository hygiene.
3. Prepare the branch for PR review; keep the Week 5 Python work queued until the handoff is closed.
