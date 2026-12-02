# SkillSpring Analytics Architecture

Status: Week 3 lineage validated; Week 4 MRR, payment-health, trial-conversion, channel-MRR, 90-day retention, and working activation marts validated through 2026-11-30

## Purpose

This document explains how SkillSpring's approved synthetic source contract becomes tested analytical data. It distinguishes the current working architecture from the governed metrics, Python analysis, experiment, and dashboard planned for later weeks.

## Current and planned flow

```mermaid
flowchart LR
    subgraph localCode["Version-controlled project"]
        contract["Approved contract and schemas"]
        generator["Python data generator"]
        validator["Python data validator"]
        loader["BigQuery raw-data loader"]
        sources["dbt source declarations"]
        models["Twenty-two dbt models across three layers"]
        checks["Generic tests, singular tests, and validation SQL"]
        evidence["Validation evidence"]
    end

    subgraph localData["Ignored local output"]
        csvFiles["Nine synthetic CSV files"]
    end

    subgraph warehouse["BigQuery project: skillspring-analytics, EU"]
        rawData["skillspring_raw: nine physical tables"]
        stagingViews["skillspring_analytics: eight staging views"]
        invoiceOutcomes["Invoice-grain payment outcomes"]
        recoveryMart["Daily payment-recovery mart"]
        dimensions["Customer and plan-version dimensions"]
        facts["Subscription, lifecycle-event, and product-event facts"]
        mrrSnapshot["Subscription-month MRR snapshot"]
        mrrMart["Portfolio-wide monthly MRR and ARR bridge"]
        paymentHealth["Monthly payment health by invoice cohort and channel"]
        trialConversion["Trial conversion by trial-start month and acquisition channel"]
        channelMrr["Monthly MRR bridge by acquisition channel"]
        retention["90-day retained customers by paid-start month and channel"]
        activation["Onboarding completion by start month and platform (approved 7-day window)"]
        revenueRetention["Monthly customer GRR, NRR, and logo churn"]
    end

    subgraph planned["Planned later weeks"]
        dimensional["Remaining governed metric marts"]
        pythonAnalysis["Python analysis and experiment"]
        dashboard["Dashboard and case study"]
    end

    contract -->|"Controls generation"| generator
    generator -->|"Writes"| csvFiles
    csvFiles -->|"Checks rows and relationships"| validator
    csvFiles -->|"Loads with explicit schemas"| loader
    contract -->|"Supplies schemas"| loader
    loader -->|"Creates raw tables"| rawData
    rawData -->|"Referenced by"| sources
    sources -->|"Feeds"| models
    models -->|"Creates staging views"| stagingViews
    stagingViews -->|"Aggregated safely"| invoiceOutcomes
    invoiceOutcomes -->|"Grouped by invoice date"| recoveryMart
    stagingViews -->|"Publishes conformed entities"| dimensions
    stagingViews -->|"Publishes analytical events"| facts
    dimensions -->|"Enriches"| facts
    facts -->|"Lifecycle state by month-end"| mrrSnapshot
    dimensions -->|"Supplies plan prices"| mrrSnapshot
    mrrSnapshot -->|"Aggregated to monthly movement bridge"| mrrMart
    mrrSnapshot -->|"Aggregated to opening customer cohort"| revenueRetention
    facts -->|"Lifecycle movement amounts"| mrrMart
    facts -->|"Trial start and conversion milestones"| trialConversion
    facts -->|"Paid starts and lesson activity"| retention
    dimensions -->|"Acquisition channel context"| retention
    facts -->|"First onboarding starts and completion events"| activation
    mrrMart -->|"Portfolio totals reconciled by customer acquisition channel"| channelMrr
    dimensions -->|"Supplies historical plan prices"| mrrMart
    mrrMart -.->|"Segmented revenue metrics pending"| dimensional
    intPayments -->|"Invoice outcomes and attempt history"| paymentHealth
    facts -->|"Subscription customer keys"| paymentHealth
    dimensions -->|"Acquisition channel context"| paymentHealth
    rawData -->|"Validated by"| checks
    stagingViews -->|"Validated by"| checks
    invoiceOutcomes -->|"Validated by"| checks
    recoveryMart -->|"Reconciled by"| checks
    checks -->|"Documents results"| evidence
    recoveryMart -.->|"Future input"| dimensional
    facts -.->|"Future input"| dimensional
    retention -->|"Validated product retention evidence"| dimensional
    activation -->|"Approved seven-day activation metric"| dimensional
    revenueRetention -->|"Validated monthly retention metrics"| dimensional
    dimensional -.-> pythonAnalysis
    pythonAnalysis -.-> dashboard
```

Solid connections represent current working lineage. Dotted connections represent planned work and must not be interpreted as completed models or outputs.

## Layer responsibilities

| Component | Location | Responsibility | Persistence |
|---|---|---|---|
| Source contract and schemas | Repository | Define grains, keys, controlled values, relationships, and generation rules | Version controlled |
| Generated CSV files | Ignored local `data/generated/` directory | Reproducible warehouse-loading inputs | Local and disposable |
| Raw layer | BigQuery `skillspring_raw` | Preserve source-shaped synthetic records across nine entities | Nine physical tables |
| dbt source declarations | Repository | Register raw-table addresses, descriptions, and lineage without copying data | Version controlled metadata |
| Staging layer | BigQuery `skillspring_analytics` | Apply light, reusable, grain-preserving transformations | Eight logical views |
| Intermediate layer | BigQuery `skillspring_analytics` | Aggregate attempts and refunds safely to one row per invoice and classify outcomes | One logical view |
| Mart layer | BigQuery `skillspring_analytics` | Publish conformed dimensions, analytical facts, monthly MRR snapshots and bridge, monthly invoice-cohort payment health, and daily payment recovery | Nine tables and one logical view |
| Tests and validation | Repository plus BigQuery execution | Detect grain, relationship, accepted-value, and transformation failures | Version-controlled tests and evidence |

## Current dbt lineage

| Raw source | Staging view | Preserved grain | Added logic |
|---|---|---|---|
| `skillspring_raw.customers` | `skillspring_analytics.stg_customers` | One row per customer | Signup date and governed reporting region |
| `skillspring_raw.plans` | `skillspring_analytics.stg_plans` | One row per plan version | Exact euro price and current-version flag |
| `skillspring_raw.subscriptions` | `skillspring_analytics.stg_subscriptions` | One row per subscription | Historical paid-conversion and current-cancellation flags |
| `skillspring_raw.invoices` | `skillspring_analytics.stg_invoices` | One row per invoice | Exact euro amount and paid-status flag |
| `skillspring_raw.payment_attempts` | `skillspring_analytics.stg_payment_attempts` | One row per payment attempt | Exact euro amount plus retry and success flags |
| `skillspring_raw.refunds` | `skillspring_analytics.stg_refunds` | One row per refund transaction | Exact euro amount with governed payment-attempt lineage and refund reasons |
| `skillspring_raw.subscription_events` | `skillspring_analytics.stg_subscription_events` | One row per lifecycle event | Calendar fields and preserved transition context |
| `skillspring_raw.product_events` | `skillspring_analytics.stg_product_events` | One row per product event | Calendar fields and governed event context |

| Upstream models | Downstream model | Resulting grain | Added logic |
|---|---|---|---|
| `stg_invoices`, `stg_payment_attempts`, `stg_refunds` | `int_invoice_payment_outcomes` | One row per invoice | Attempt and refund aggregation, payment outcome, refund status, and net collected amount |
| `int_invoice_payment_outcomes` | `mart_payment_recovery_daily` | One row per invoice issue date | Daily volumes, collection and recovery rates, refunds, and gross/net EUR totals |
| `stg_customers` | `dim_customers` | One row per customer | Conformed acquisition, geography, and learning-goal context |
| `stg_plans` | `dim_plan_versions` | One row per commercial plan version | Historical price and effective-date context |
| `stg_subscriptions` | `fct_subscriptions` | One row per subscription instance | Trial, conversion, cancellation, and current-state milestones |
| `stg_subscription_events`, `fct_subscriptions` | `fct_subscription_events` | One row per lifecycle event | Customer enrichment and ordered lifecycle transitions |
| `stg_product_events` | `fct_product_events` | One row per product event | Analysis-ready event, session, platform, and content context |
| `fct_subscription_events`, `dim_plan_versions` | `fct_subscription_mrr_monthly` | One row per subscription and calendar month | Latest lifecycle status and plan as of month-end; active-only monthlyized recurring value |
| `fct_subscription_mrr_monthly`, `fct_subscription_events`, `dim_plan_versions` | `mart_subscription_mrr_monthly` | One row per calendar month | Beginning and ending MRR, new/expansion/contraction/churn movements, signed payment-status changes, and ARR |
| `int_invoice_payment_outcomes`, `fct_subscriptions`, `dim_customers` | `mart_payment_health_monthly` | One row per invoice issue month and acquisition channel | Mature collection and recovery rates, first-attempt success, invoice and amount refund rates |
| `fct_subscriptions`, `fct_subscription_events`, `dim_customers` | `mart_trial_to_paid_conversion` | One row per trial-start month and acquisition channel | Mature 14-day trial denominator and inclusive day-14 conversion numerator, excluding reactivations |
| `fct_subscription_mrr_monthly`, `fct_subscription_events`, `dim_customers`, `dim_plan_versions` | `mart_subscription_mrr_by_channel` | One row per snapshot month and acquisition channel | Channel-level beginning/ending MRR, ARR, movement components, and reconciliation to portfolio bridge |
| `fct_subscription_mrr_monthly` | `mart_customer_revenue_retention_monthly` | One row per month-to-month transition | Opening active customer cohort, capped GRR, expansion-inclusive NRR, past-due lapse counts, and canceled logo churn |

## Modeling boundary

Each current staging model reads one raw source and preserves that source's grain. For example, `stg_payment_attempts` reads `payment_attempts`; it retains `invoice_id` from the attempt row but does not join the invoices table.

Payment attempts are aggregated by invoice and refunds are linked to their successful attempts before either summary joins invoices. This boundary keeps cleaning logic separate from business combinations and prevents one-row-per-invoice amounts from multiplying across payment-attempt or refund rows. `mart_payment_recovery_daily` then aggregates the safe invoice-grain result by invoice issue date. The dimensional layer publishes reusable customer and plan context while facts preserve their declared subscription, lifecycle-event, and product-event grains.

## Reproducibility and security

- The contract, generator, explicit BigQuery schemas, loader, dbt models, tests, and validation SQL are version controlled.
- Generated CSV files are excluded from Git because they are large and reproducible from the fixed seed and tracked generator.
- Local virtual environments, Google credentials, dbt profiles, and cloud tooling are excluded from Git.
- BigQuery datasets use the EU location and contain only fictional synthetic activity.
- Raw data is treated as immutable; governed transformations are created in the separate analytics dataset.

## Validation evidence

- The full generator produced 2,512,863 rows across nine entities using seed `20260827`.
- Local validation passed 11 independent groups with zero errors.
- Warehouse raw validation passed 27 checks.
- The last full Week 3 dbt build created 15 models and passed 177 data tests (`PASS=192 WARN=0 ERROR=0 SKIP=0`).
- The Week 4 MRR snapshot selected build created one table and passed 19 data tests (`PASS=20 WARN=0 ERROR=0 SKIP=0`). The model contains 438,205 subscription-month rows across 18 months. Its June 2026 snapshot matched the current subscription fact on all 46,810 statuses and plan versions, with 17,701 active subscriptions and zero MRR difference after independent calculation.
- The portfolio-wide MRR aggregate selected build created one table and passed 16 data tests (`PASS=17 WARN=0 ERROR=0 SKIP=0`). The updated reconciliation includes independent lifecycle-event movement-component checks. The monthly bridge reconciles to the detailed snapshot for all 18 months with zero residual. June ending MRR is EUR 357,646.576667955 and ARR is EUR 4,291,758.92001546. The bridge treats active-to-past-due and recovery changes separately from churn. Faisal's local run completed in 15.77 seconds on 2026-11-12.
- The monthly payment-health mart produced 108 invoice-issue-month × acquisition-channel rows. Its selected dbt build passed one table and 15 tests (`PASS=16 WARN=0 ERROR=0 SKIP=0`) in 9.63 seconds, processing 12.9 MiB. The independent query in `sql/validation/payment_health_monthly_validation.sql` rebuilt attempt and refund outcomes from staging rows and returned zero violations for cohort coverage, metric reconciliation, and duplicate keys.
- Independent staging checks confirmed preserved plan, invoice, and refund grains; exact euro conversions; consistent statuses and timestamps; valid invoice periods; positive amounts; successful refund parents; and no over-refunded payments.
- The invoice-grain model retained 128,633 rows and 128,633 distinct invoice IDs, with zero attempt, status, outcome, refund, or net-amount mismatches.
- The daily mart retained all 128,633 invoices across 532 unique invoice dates, with zero daily formula, rate, financial, or cross-layer reconciliation differences.
- The selected payment lineage most recently passed all 44 build operations, followed by ten independent warehouse controls with zero violations.
- Product-event validation passed 13 targeted operations and seven independent warehouse controls with zero violations.

Detailed evidence is available in the raw-load, staging, dimensional-model, fact-review, and payment-recovery review documents in this directory.
