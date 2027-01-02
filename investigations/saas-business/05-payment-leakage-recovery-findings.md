# Payment leakage and retry recovery

## Executive finding

At the 2026-06-30 source cutoff, EUR 158,674.60 remains unpaid across 4,517 invoices. For a fair recovery assessment, restrict to mature non-void invoices: EUR 155,258.16 remains unpaid across 4,397 invoices, representing 3.50% of mature billed value. The other EUR 3,416.44 is recent outstanding value whose recovery window is incomplete.

Retries collected EUR 288,205.28 from 8,282 initially failed invoices. That is 65.00% of initially failed value and 65.32% of initially failed invoice count. After refunds against recovered payments, EUR 280,813.08 remains as recovered net cash.

All mature unpaid invoices received three attempts. The modeled process is running; unresolved balances are not explained by missing attempts. This describes generated synthetic data and observed recovery, not proof of incremental retry uplift or an optimal payment policy.

## Scope and metric rules

All 128,633 invoice records were read from BigQuery along with attempts and refunds before the exclusive 2026-07-01 UTC cutoff. No actual current-date billing data is implied. Execution timestamps are available in the saved BigQuery job metadata.

Maturity matches the governed payment-health mart: DATE(issued_at) + 5 days <= 2026-06-30, equivalent to invoice dates through June 25. This conservative calendar-day rule gives at least five full elapsed days at the reporting cutoff. There are 126,500 eligible mature non-void invoices and 2,133 recent invoices excluded from the primary recovery comparison. Void invoices would be excluded; none occur in this source output.

Unpaid = invoiced amount minus successful collections. Refunds reduce net cash separately; a refund does not reopen an invoice balance in this contract. Count each invoice once. An initially failed invoice can have multiple failed attempt rows; summing their attempted amounts would double-count exposure.

Recovery = invoice whose first attempt failed and which later had a successful retry. Recovery rate by count uses initially failed mature invoices as denominator; amount recovery uses the billed value of those initially failed invoices. This is not a percentage of every attempted payment row. Full-amount, single-success collection behavior is validated against the source contract.

## Mature invoice cash bridge

| Measure | Invoices | EUR |
|---|---:|---:|
| Mature billed population | 126,500 | 4,441,538.36 |
| Collected on first attempt | 113,821 | 3,998,074.92 |
| Collected after initial failure | 8,282 | 288,205.28 |
| Still unpaid | 4,397 | 155,258.16 |

First-attempt cash + recovered cash + unpaid value equals billed value exactly. Total collected is EUR 4,286,280.20. Refunds against mature-invoice collections are EUR 100,149.22, leaving EUR 4,186,130.98 net cash.

The initial failed-value bridge is also exact: EUR 443,463.44 initially failed = EUR 288,205.28 recovered + EUR 155,258.16 unpaid. Initially failed invoices: 12,679 = 8,282 recovered + 4,397 unpaid. The mature invoice collection rate is 96.52% (122,103 / 126,500).

## Outstanding versus marked uncollectible

| Population at cutoff | Invoices | Unpaid EUR | Interpretation |
|---|---:|---:|---|
| Mature, marked uncollectible | 4,374 | 154,754.39 | Source-system classification; not a legal/accounting write-off determination |
| Mature, still open | 23 | 503.77 | Outstanding despite complete recovery-observation window |
| Recent, still open | 120 | 3,416.44 | Incomplete maturity; do not label permanent loss |
| All unpaid | 4,517 | 158,674.60 | Cutoff outstanding balance, not recognized-revenue loss |

All 4,397 mature unpaid invoices received three attempts and are past their due timestamp. Marked-uncollectible balances dominate, but that status is generated from a modeled closing rule. Outstanding at cutoff is not proof that no future collection is possible. Recent paid invoices are excluded consistently with recent unpaid invoices from the primary comparison.

## What the retries collect

| Attempt | Invoices reaching attempt | Successful collections | Success among reached attempts | Collected EUR |
|---|---:|---:|---:|---:|
| 1 | 126,500 | 113,821 | 89.98% | 3,998,074.92 |
| 2 | 12,679 | 6,161 | 48.59% | 212,303.97 |
| 3 | 6,518 | 2,121 | 32.54% | 75,901.31 |

Attempt 2 is the first retry: it collects EUR 212,303.97 two days after the initial attempt. Attempt 3 is the second retry: it collects another EUR 75,901.31 four days after the initial attempt. The third-attempt group consists of invoices still unpaid after attempt 2, so the lower conditional success rate does not prove that the later retry is ineffective. The timing is a generator rule, not evidence that day 2/day 4 is an optimized schedule.

Observed recovery is not incremental recovery versus a no-retry counterfactual. There is no randomized policy comparison, processing-cost model, or customer-friction measurement here. Do not equate EUR 288,205.28 to guaranteed incremental profit or annualize this historical 18-month total as a recurring saving.

Refunds against recovered collections total EUR 7,392.20, leaving EUR 280,813.08 net. Keep gross recovery and later refunds visible rather than conflating recovery with permanent retained cash. Refunds occurring after the dataset cutoff are unobserved, particularly for recent cohorts.

## Where unpaid value is concentrated

Annual invoices represent only 9,496 of 126,500 mature invoices (7.51%), but account for EUR 69,175.70 of unpaid value (44.56%). Monthly invoices account for EUR 86,082.46. Unpaid value relative to billed amount is similar for both billing intervals, so the annual concentration reflects larger invoice amounts rather than demonstrated worse collection performance. Initial-plan or channel comparisons require matching invoice age/issue cohort and plan value before claiming a driver.

| Initial failure reason | Initially failed invoices | Recovered invoices | Count recovery rate | Remaining unpaid EUR |
|---|---:|---:|---:|---:|
| insufficient_funds | 4,837 | 3,173 | 65.60% | 56,420.65 |
| card_declined | 2,848 | 1,853 | 65.06% | 36,477.76 |
| authentication_required | 2,442 | 1,581 | 64.74% | 32,102.10 |
| expired_card | 1,537 | 1,009 | 65.65% | 19,052.67 |
| processing_error | 1,015 | 666 | 65.62% | 11,204.98 |

These are mutually exclusive initial-failure categories; an invoice is not counted again when a later retry receives another code. Insufficient funds is the largest initial-failure pool and largest remaining balance. Similar count recovery rates across codes do not identify an optimal code-specific action. The generator assigns recovery probability separately from reason codes; these differences are simulated outcomes, not validated payment-provider behavior.

## Referral versus paid social and the previous non-payer group

Among all mature invoices, count recovery is 66.04% for referral versus 63.94% for paid social; amount recovery is 67.74% versus 63.09%. Remaining unpaid value is EUR 21,078.85 versus EUR 29,942.44. These totals have different invoice populations and plan/issue-month composition; they do not prove a channel-specific collection effect.

The acquisition-anchored follow-up independently reproduces the earlier 110 referral and 145 paid-social paid-start customers with no successful payment in their first 90 days:

| Follow-up at source cutoff | Referral | Paid social |
|---|---:|---:|
| Customers in original non-payer group | 110 | 145 |
| With a failed invoice issued in their first 90 days | 110 | 145 |
| With no invoice issued in that window | 0 | 0 |
| With any such invoice never attempted by cutoff | 0 | 0 |
| With a collection after their 90-day boundary | 0 | 1 |
| With an invoice marked uncollectible at cutoff | 110 | 144 |
| Paid start less than five days before their 90-day boundary | 1 | 1 |

All had in-window invoice issuance and subsequent attempts; missing billing/attempts is not the observed explanation. One paid-social customer eventually paid after the analytical 90-day boundary, confirming that a fixed-window non-payer is not necessarily a permanent loss. These diagnostic flags may overlap and must not be added as exclusive categories. Failure/status flags describe invoices issued inside the customer window as observed by the global cutoff; they do not assert that every failure/status transition itself happened before the customer window ended.

Invoices issued in those customers' first 90 days total EUR 7,332.38 (referral) and EUR 12,714.78 (paid social). These are billed amounts for the selected customer groups, not additional unpaid amounts to add to the portfolio balance and not necessarily still unpaid after the customer window.

## Recommended business actions

1. Preserve the current two-retry sequence as the baseline for evaluation. Both retry stages show meaningful observed collections, and the final retry adds EUR 75,901.31. Do not remove it simply because its conditional success rate is lower. Validate policy changes experimentally with collection, refund, retry-cost and customer-friction guardrails.
2. Prioritize a high-value unresolved-invoice review queue, separating marked-uncollectible balances, mature open invoices and recent pending invoices. Annual invoice amounts deserve value-based prioritization without assuming annual customers are intrinsically riskier. All mature unpaid invoices already received three attempts, so an indiscriminate extra batch is not an evidence-based fix.
3. Design customer-action workflows for reason-code groups—such as payment-method refresh or authentication assistance—subject to actual processor guidance. Test whether those interventions improve recovery beyond the existing policy; the synthetic codes do not prove that a particular action will work.
4. Monitor an invoice-cohort dashboard with unique initial failures, recovered gross/net cash, unpaid balance by age and status, reached-attempt denominators, and collection time. Alert on missing attempts separately from unsuccessful completed retries.
5. Add processor fees, retry costs, contact costs and consent/customer-experience constraints before deciding whether more retries or manual recovery is economically worthwhile. No net profit or exact preventable-loss figure can be estimated from the current dataset.

## Validation and reproduce

All 14 SQL assertions passed against BigQuery. Controls cover unique invoice/attempt/refund keys, parent references, allowed currency/amounts, attempt sequencing, single-success/no-later-attempt rules, preserved invoice grain, invoice-status/collection consistency, refund caps, and exact reconciliation to `int_invoice_payment_outcomes`. Both billed-cash and failed-exposure bridges passed.

Output-level checks independently reconcile channel, billing interval, initial reason, status and month aggregates to overall counts/cash; first plus retry collections to total collections; attempt-stage and timing totals to recovered value; outstanding status/attempt buckets to the balance; and the follow-up customer counts to the saved acquisition funnel. All passed. Mature counts also match the historical governed payment-health evidence; that mart was not rebuilt in this analysis.

- Main SQL: `sql/05_payment_leakage_recovery.sql`.
- Follow-up SQL: `sql/05_unpaid_paid_start_followup.sql`.
- Results: `results/05_payment_leakage_recovery.json` and `results/05_unpaid_paid_start_followup.json`.
- Query job evidence: `results/05_execution_evidence.json`.
- Reproduce output checks: run `scripts/summarize_payment_recovery.py`; writes `results/05_payment_validation.json`.

Only query-session temporary tables were created. Existing project changes were preserved. No files were staged, committed or published to GitHub.
