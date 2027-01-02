# Final report and selected SQL review

## Review result

The agent reviewed the consolidated business report against saved aggregate outputs and the acquisition-value, payment-recovery and customer-churn SQL. No numerical conclusions were changed. The executive wording was tightened from “predicts” to “is associated with” because this investigation does not validate a predictive model or causal intervention.

Seven saved-output reconciliation suites pass. Release verification checks the file manifest, Python syntax, JSON readability and local documentation links. A dedicated credential-free GitHub workflow runs those checks for this investigation. Historical BigQuery assertions remain recorded evidence; this review did not rerun warehouse queries or claim current source freshness.

## Walkthrough for Faisal

### Acquisition SQL: what the value number means

In `sql/01_customer_value_90d.sql`, start with the complete customer spine, retain only customers with a full 90 days since signup, and aggregate successful payments and individual refunds separately to customer grain. LEFT JOIN those aggregates so customers without payment remain zero. Then divide cohort net cash by every eligible acquired customer, not only payers.

Review checkpoints: EUR 56.42 versus EUR 43.46 is 90-day observed net cash per acquired customer. It is not full lifetime value, profit or a recommendation to move spend without cost evidence. Annual prepayment affects cash timing.

### Payment SQL: why retries are not counted as repeated losses

In `sql/05_payment_leakage_recovery.sql`, reduce attempts and refunds to one row per invoice before joining them to invoiced value. “Unpaid” is billed minus collected, while refunds reduce net cash separately. An invoice that fails twice then succeeds contributes its billed value once to the failed-exposure pool and once to recovery, not two losses plus a recovery.

Review checkpoints: EUR 443,463.44 initially failed equals EUR 288,205.28 recovered plus EUR 155,258.16 mature unpaid. The first and second retries together collect the recovery total. Observed recovery is not incremental profit versus a no-retry experiment.

### Churn SQL: when a cancellation becomes customer churn

In `sql/06_customer_churn.sql`, aggregate all subscriptions to customer-month before comparing opening and ending states. If any active MRR remains, the customer is retained. If no active MRR remains but a subscription is past_due, classify a payment lapse. Only after excluding both states can a canceled customer be labeled churn.

Review checkpoints: 3.73% is pooled monthly cancellation loss over opening-active customer-months, not the proportion of all unique customers who ever churned. A canceled subscription can coexist with another active one. Annual months mostly lack renewal exposure; the 12.66% annual due-period rate is not an annualized survival estimate.

## Evidence boundaries

- The report answers five questions using seven analytical workstreams; it does not claim complete LTV, a 180-day extension or a causal treatment effect.
- Product activity, subscription state, payment lapse, cash and MRR remain separate outcomes.
- Generated-data mechanisms are documented, including the absence of trial lessons and built-in channel/engagement effects.
- Owner review remains separate from agent execution. This note does not assert that Faisal has independently authored or approved every query.

## Pull-request scope

A clean dedicated worktree based on current `main` contains the investigation, a small root README navigation addition, a credential-free investigation workflow and generated-evidence diff attributes. Existing dashboard, AI-cost and other local changes are excluded. The intended PR is a draft for review; no merge or automatic merge is authorized by this package.


## CI portability correction

The first GitHub evidence run passed every analytical suite but detected a byte-hash mismatch after regeneration of a floating-point summary under a different Python runtime. The master verifier now regenerates derived outputs in a disposable copy, leaving the published evidence bytes untouched. Strict release hashing and numerical tolerance checks remain enabled; no analytical conclusions changed.
