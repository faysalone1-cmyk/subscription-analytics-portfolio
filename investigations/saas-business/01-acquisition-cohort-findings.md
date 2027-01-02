# Acquisition cohorts: 90-day observed customer value

Analysis date: 2026-12-16. Executed against BigQuery in EU. Source cutoff: 2026-07-01 00:00:00 UTC, exclusive. Data is deterministic and generated; these findings are portfolio evidence, not actual commercial outcomes.

## Business question and definition

Which signup-month × acquisition-channel cohorts produce the most net collected cash during their first 90 elapsed days?

For each acquired customer, include successful payments at or after signup and strictly before signup + 90 days; subtract refunds occurring in that same window, using individual refund timestamps. Include customers with no payment as zero. Include all subscriptions owned by the customer. Exclude customers without a complete 90-day window. Exclude void invoices from collections. The metric is net collected cash per acquired customer, not recognized revenue, profit, full lifetime value, or the governed 14-day trial conversion rate. Refunds after day 90 are not captured, so this is not ultimate net value of all payments made in the window.

## Warehouse readiness

Customer, subscription, plan-version, event, and invoice-outcome models exist. The expected staging payment/refund/invoice views and some reporting marts were absent in INFORMATION_SCHEMA. The raw customer, invoice, payment-attempt and refund tables were present, allowing a direct source-level calculation. Raw customer signup/channel attributes exactly matched the dimension. No permanent warehouse objects were created or rebuilt; the SQL uses session temporary tables only.

Observed coverage: signup dates from 2025-01-01 through 2026-06-30; latest payment attempt and refund both on 2026-06-30. These timestamps support the declared cutoff, but are not proof of production freshness or source completeness.

## Overall result

- 50,000 acquired customers in total; 41,642 eligible and 8,358 excluded for incomplete observation.
- 20,605 eligible customers made a successful payment within 90 days; 21,037 had zero collection. No negative-net-value customers.
- Gross collected: EUR 2,099,186.93; refunds: EUR 51,509.82; net collected: EUR 2,047,677.11.
- Net cash per acquired customer: EUR 49.17; aggregate net cash per paying customer: EUR 99.38.
- Annual-plan invoices contribute 60.48% of gross collections. Annual prepayment is therefore material to interpretation of early cash value.

## Channel results: all individually mature customers

| Channel | Eligible customers | Payers within 90 days | Payer share | Net cash EUR | Net cash / acquired customer | Net cash / payer | Annual share of gross cash |
|---|---:|---:|---:|---:|---:|---:|---:|
| referral | 5,828 | 3,267 | 56.06% | 328,831.23 | 56.42 | 100.65 | 61.57% |
| organic_search | 9,798 | 5,181 | 52.88% | 513,116.38 | 52.37 | 99.04 | 60.27% |
| direct | 5,092 | 2,474 | 48.59% | 245,935.29 | 48.30 | 99.41 | 60.25% |
| affiliate | 4,233 | 1,978 | 46.73% | 200,964.51 | 47.48 | 101.60 | 61.32% |
| paid_search | 9,106 | 4,346 | 47.73% | 429,153.52 | 47.13 | 98.75 | 60.36% |
| paid_social | 7,585 | 3,359 | 44.28% | 329,676.18 | 43.46 | 98.15 | 59.54% |

Referral produces EUR 56.42 per acquired customer, versus EUR 43.46 for paid social: EUR 12.96, or about 29.8%, more. Net cash per payer is much closer (EUR 100.65 versus EUR 98.15). The descriptive gap is mainly associated with the proportion of customers who make a payment (56.06% versus 44.28%), rather than a large difference in observed cash per payer. This decomposition does not establish why the payer proportion differs. It includes payment success and timing as well as paid conversion.

Organic search contributes the largest net cash total (EUR 513,116.38), because it has the largest eligible customer population. Total cash and cash per acquired customer answer different business questions.

## Acquisition-month sensitivity

April 2026 contains only 95 individually eligible customers across all channels. All six April cells contain 11–20 customers and fall below the predeclared 100-customer screening threshold. They remain in the fully observed overall result, but are not used to select cohort winners.

To compare channels with identical acquisition-month weights, use January 2025–March 2026 only (41,547 customers, 15 fully mature calendar months). Weight each channel's monthly value by that month's share of all eligible customers. This is a descriptive standardization, not a causal model or adjustment for plan/customer mix.

| Channel | Acquisition-month standardized value EUR / customer |
|---|---:|
| referral | 56.41 |
| organic_search | 52.35 |
| direct | 48.44 |
| affiliate | 47.53 |
| paid_search | 47.15 |
| paid_social | 43.50 |

The ordering is unchanged. Referral exceeds paid social in all 15 fully mature signup months, so the pooled gap is not solely explained by different acquisition-month weights. This does not establish statistical significance, eliminate customer/plan selection effects, or identify causal channel impact.

## Cohort examples worth investigating

Rankings below are descriptive screening, not statistical outlier detection or evidence of lasting superiority. All selected cells have at least 100 customers.

| Signup month | Channel | Customers | Net cash / acquired customer EUR |
|---|---|---:|---:|
| 2026-02 | referral | 388 | 61.32 |
| 2025-07 | referral | 402 | 60.26 |
| 2026-02 | direct | 290 | 60.21 |
| 2025-08 | paid_social | 532 | 37.47 |
| 2025-06 | affiliate | 260 | 38.96 |
| 2025-01 | paid_social | 546 | 39.00 |

## Recommendations

1. Prioritize a funnel and payment-success comparison between referral and paid social, using the same signup cohorts and initial-plan mix. Identify whether the payer-share gap occurs before trial start, at paid conversion, or during collection. Avoid describing the 90-day payer share as the approved trial conversion metric.
2. Do not shift acquisition budget based on this ranking alone. Add acquisition spend, referral incentives, servicing costs and margins before judging profitable growth. This dataset cannot answer CAC or LTV:CAC.
3. Split monthly and annual initial-plan cohorts and calculate a complementary 90-day earned/service-value measure before treating early cash as durable customer quality. Cash timing can favor annual subscriptions. Do not divide annual cash by 12 and call the result recognized revenue without an explicit allocation contract.
4. Investigate the low August 2025 paid-social cohort and high February 2026 referral/direct cohorts with counts and mix controls. No explanation has yet been established.
5. Revisit 180-day outcomes for sufficiently mature cohorts before making a longer-term value claim. Keep the 90-day result as the comparable initial baseline.

## Validation and reproducibility

Executable SQL: `sql/01_customer_value_90d.sql`; supplementary coverage SQL: `sql/01_customer_value_readiness.sql`. Result rows: `results/01_customer_value_90d.json`; execution evidence: `results/01_customer_value_execution.json`. Every month-channel cell is retained in the JSON.

The BigQuery script completed successfully with all assertions passing: customer/subscription/invoice/attempt/refund keys, raw-to-dimension cohort alignment, payment ownership, currency/amount checks, at most one successful payment per invoice, valid refund provenance, customer-spine preservation, and separate gross/refund cash reconciliation. Supplementary checks found zero duplicate/NULL plan keys, missing invoice plans, invalid attempt metadata, or attempts before signup.

Output-level checks independently summed channel, month, and month-channel counts and money to the overall result, confirmed gross minus refunds equals net for every row, verified payer + zero-collection counts, recomputed per-customer values, and reconciled eligible plus excluded customers to 50,000. No uncertainty intervals or formal multiple-comparison/outlier test were performed. No commit, staging, publication, or production performance claim is implied.
