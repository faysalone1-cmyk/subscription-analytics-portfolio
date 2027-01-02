# Working with an AI coding agent

## What this case demonstrates

Faisal directed a five-question SaaS investigation inside an existing dbt/BigQuery project. The agent inspected project files and warehouse schemas, prepared and executed SQL, performed reconciliation, and drafted the findings. Task scope, population definitions, observation windows and interpretation limits were recorded alongside the results.

This is evidence of working with an agent on a concrete analytical project, not a claim that every query was independently authored or every technical check manually performed by Faisal.

## Contribution boundaries

| Responsibility | Recorded contribution |
|---|---|
| Business direction | Faisal selected acquisition value, churn, payment leakage, behavioral retention and segment questions and directed their follow-ups |
| Conceptual learning | The conversation covered subscription/customer grain, status changes, join duplication, missing matches and validation |
| Technical execution | The agent inspected files, queried BigQuery, edited investigation SQL/scripts, checked outputs and assembled documentation |
| Analytical safeguards | The work documented maturity, zero-value customers, distinct grains, historical states, confounding, annual renewal exposure and simulation constraints |
| Human review | The owner should review the final business report, representative SQL and changed-file scope before publication; final sign-off is not presumed |
| Publication | No push, pull request, deployment or commercial intervention is implied by preparation of this local package |

## Examples of task direction used

> Compare referral and paid social to find where the payer gap comes from—trial entry, conversion or payment collection—and check the initial plan mix.

> Compare churn by tenure, plan and acquisition channel, separate cancellations from payment lapses, and explain what the business should do.

These tasks provide a decision and analytical scope rather than asking for an isolated SQL snippet. The resulting evidence is inspectable through executable SQL, saved aggregate outputs and reproduction scripts.

## Examples of analytical review safeguards

- Failed retry amounts were not summed as unique revenue loss; attempts were reduced to invoice outcomes before aggregation.
- A customer subscription cancellation was not automatically classified as customer churn when another active subscription remained.
- Post-conversion lesson activity was not used to explain conversion after generator inspection revealed that trial lessons were absent by design.
- Annual day-90 retention was interpreted alongside renewal exposure rather than presented as proven loyalty improvement.
- Observed recovery and engagement associations were not described as causal uplift, incremental profit or realized business impact.

## Evidence to review

Start with [the final report](BUSINESS_REPORT.md), then inspect [payment SQL](sql/05_payment_leakage_recovery.sql), [churn SQL](sql/06_customer_churn.sql) and their result artifacts. Run [offline verification](REPRODUCING.md) and distinguish it from the previously executed warehouse assertions. Review the [publication scope](PUBLISHING.md) before staging anything.

The original discussion is not copied into a public chat transcript. The portfolio should demonstrate the analytical work and the review discipline, with accurate attribution of agent assistance and human responsibility.
