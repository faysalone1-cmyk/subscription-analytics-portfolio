# SkillSpring Subscription Analytics

SkillSpring is a production-style analytics portfolio project for a fictional consumer learning app with free trials and monthly or annual subscriptions. The project will help Product, Growth, and Finance decide which onboarding or payment experience to improve to increase trial-to-paid conversion and 90-day retention without increasing refunds.

## SaaS business investigation

The completed [five-question business report](investigations/saas-business/BUSINESS_REPORT.md) connects acquisition value, churn, payment recovery, product behavior and customer segments to executable SQL and validated results. [Explore the investigation](investigations/saas-business/README.md), [reproduce the saved evidence](investigations/saas-business/REPRODUCING.md), or review the [AI-assisted workflow](investigations/saas-business/AI_ASSISTED_WORKFLOW.md).

The case study uses generated data and reports descriptive findings; it does not claim realized commercial impact. Its completed investigation scope is distinct from the historical foundation/dashboard milestones below.

## Project status

Week 4 metric governance is complete and merged through PR #14 (`13ccb99`). The repository contains a governed dimensional model for subscriptions, lifecycle events, product interactions, invoice-payment recovery, and monthly subscription revenue. The validated `skillspring_raw` layer contains 2,512,863 deterministic generated rows across nine physical tables. The analytics layer includes subscription MRR/ARR, invoice payment health, trial conversion, channel MRR, activation, 90-day retention, and customer-month GRR/NRR/logo-churn marts. Week 5 adds an independent Python validator for three governed metrics and a descriptive retention-by-channel investigation. Week 6 now includes the merged experiment-assignment audit and an initial ITT outcome and power analysis on generated data.

## Portfolio dashboard and case study

Open the [portable interactive dashboard](dashboard/html/skillspring-dashboard.html)
or read the [portfolio case study](docs/portfolio-case-study.md). The dashboard
uses a local aggregate snapshot of generated demonstration data. It includes
revenue, conversion, payments, activation and retention views with independent
filters. The Looker Studio report remains a separate deliverable under review.


![Executive dashboard preview](docs/assets/dashboard-overview.svg)

## Evidence at a glance

| Evidence | Verified result |
|---|---:|
| Generated source rows | 2,512,863 |
| Raw BigQuery tables | 9 |
| Local validation groups | 11 passed |
| Warehouse raw checks | 27 passed |
| dbt models | 23 across staging, intermediate, and mart layers |
| dbt data tests | 273 declared; MRR bridge, payment-health, trial-conversion, and channel-MRR builds passed |
| Last full dbt build (Week 3) | 192/192 operations passed |
| MRR snapshot build | 20/20 model and test operations passed |
| MRR aggregate build | 17/17 model and test operations passed, including the enhanced movement-component reconciliation |
| MRR monthly snapshot | 438,205 rows across 18 months; June matched the current subscription snapshot |
| MRR bridge | Zero residual across all 18 months |
| Payment-health mart | 108 month/channel rows; 15/15 tests and 3/3 independent controls passed; weighted mature collection 96.52% |
| Trial conversion mart | 108 month/channel rows; 7/7 tests and 3/3 independent controls passed; weighted conversion 56.20% |
| Channel MRR mart | 108 month/channel rows; 17/17 tests and 18/18 build operations passed; zero segment and portfolio bridge residuals |
| Customer revenue retention mart | 17 month transitions; 8/8 tests, independent reconciliation zero violations; weighted GRR 94.67%, NRR 95.80%, logo churn 3.73% |
| Independent baseline staging checks | 9 passed |
| Invoice outcomes | 128,633 unique invoices |
| Daily recovery mart | 532 unique invoice dates |
| Product events | 1,998,136 unique product interactions |
| Latest payment-recovery controls | 10/10 passed with zero violations |
| Week 6 experiment assignment audit | 8,220 assignments; no duplicate or invalid rows; 1:1 SRM p=0.774; all checked baseline SMDs <0.05; full 90-day follow-up |
| Week 6 generated ITT analysis | Onboarding completion +11.10 pp (95% CI +8.99 to +13.22); 80%-power MDE 2.98 pp; not real-world impact |

## Architecture and scope

The approved business scope, dataset boundary, entities, and seven-week delivery chain are documented in [`docs/project-brief.md`](docs/project-brief.md). The verified warehouse connection is documented in [`docs/dbt-connection-validation.md`](docs/dbt-connection-validation.md), raw generation/load evidence is in [`docs/raw-data-load-validation.md`](docs/raw-data-load-validation.md), and the tested dbt lineage is in [`docs/dbt-staging-validation.md`](docs/dbt-staging-validation.md).

The current raw-to-mart system, component responsibilities, model grains, and security boundary are shown in [`docs/architecture.md`](docs/architecture.md). The dimensional design and completed product-event physical-design benchmark are documented in [`docs/dimensional-model-design.md`](docs/dimensional-model-design.md). Week 4 metric definitions and MRR evidence are in [`docs/metric-dictionary.md`](docs/metric-dictionary.md); payment-health, trial-conversion, channel-MRR, retention, and working activation reconciliations are in `sql/validation/`, with review notes in [`docs/payment-health-monthly-review.md`](docs/payment-health-monthly-review.md), [`docs/trial-conversion-review.md`](docs/trial-conversion-review.md), [`docs/mrr-channel-review.md`](docs/mrr-channel-review.md), [`docs/customer-retention-90d-review.md`](docs/customer-retention-90d-review.md), and [`docs/onboarding-activation-review.md`](docs/onboarding-activation-review.md).

Repository changes follow the branch, validation, review, and pull-request process documented in [`docs/git-workflow.md`](docs/git-workflow.md).

Pull requests and pushes to `main` also run the credential-free workflow in [`.github/workflows/analytics-ci.yml`](.github/workflows/analytics-ci.yml). It checks Python syntax and analytics unit tests, validates JSON schemas, generates and independently validates a small deterministic dataset, and parses the dbt project without connecting to BigQuery. Live warehouse builds remain a separate authenticated validation step.

The evidence trail includes the Week 1 foundation review, model-specific review notes, and independent SQL controls under `sql/validation/`. Week 5 Python evidence includes [`docs/week-5-python-validation.md`](docs/week-5-python-validation.md) and the [`90-day retention by channel analysis`](docs/retention-by-channel-analysis.md). Week 6 assignment diagnostics and their interpretation are documented in [`docs/week6-experiment-randomization-review.md`](docs/week6-experiment-randomization-review.md); the experiment plan, ITT outcome analysis, and power sensitivity are in [`docs/week6-experiment-analysis.md`](docs/week6-experiment-analysis.md), with a concise [executive memo](docs/week6-executive-memo.md). Two earlier decision-focused exploratory analyses are published in [`docs/active-subscriptions-by-country.md`](docs/active-subscriptions-by-country.md) and [`docs/career-customer-analysis.md`](docs/career-customer-analysis.md).

## Planned analytical flow

1. Generate documented demonstration subscription, invoice, payment, refund, and product-event data.
2. Load immutable raw tables into BigQuery.
3. Transform them with dbt through staging, intermediate, and mart layers.
4. Govern recurring-revenue, conversion, churn, cohort, and retention definitions.
5. Validate important metrics independently in Python.
6. Analyze an onboarding or payment experiment.
7. Publish a decision-focused dashboard and case study.

## Repository structure

- `docs/`: business scope, architecture, metric definitions, validation, and decision records.
- `data/`: explicit BigQuery schemas and instructions for reproducible generated data; generated extracts are ignored.
- `dbt/`: dbt project, source declarations, models, tests, macros, and documentation.
- `scripts/`: deterministic generation, independent source-data validation, raw BigQuery loading, governed-metric validation, and experiment diagnostics.
- `scripts/analyze_retention_by_channel.py`: reproducible channel-level 90-day retention summary and SVG chart.
- `scripts/validate_week6_experiment.py`: reproducible experiment assignment, sample-ratio, baseline-balance, exposure-timing, and follow-up audit.
- `scripts/analyze_week6_experiment.py`: reproducible customer-level ITT estimates and planning power/MDE calculations for onboarding completion, paid start, and refunds.
- `sql/validation/`: independent warehouse validation queries.
- `sql/analysis/`: reviewed exploratory SQL analyses that reuse the governed dimensional model.
- `docs/week-5-python-validation.md`: Week 5 validation method, run instructions, evidence, and limitations.
- `docs/retention-by-channel-analysis.md`: Week 5 channel retention findings, decision recommendation, chart, and caveats.
- `dashboard/dashboard-spec.md`: Week 7 Looker Studio page layout, governed metric-source contract, filter behavior, and acceptance checks; report implementation follows.
- `dashboard/html/`: standalone, responsive three-page HTML dashboard and notes on its static snapshot data behavior.

## Reproduce the current foundation

### Prerequisites

- Python 3.11 or newer.
- A Google Cloud project with the BigQuery API available.
- Google Cloud CLI, including the `gcloud` and `bq` commands.
- EU BigQuery datasets named `skillspring_raw` and `skillspring_analytics`.

### Install dbt

Create an isolated Python environment and install the pinned dbt dependencies:

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements-dbt.txt
dbt --version
```

The verified versions are dbt Core 1.11.14 and the BigQuery adapter 1.11.3.

### Configure BigQuery access

Authenticate locally, set your project ID, and copy the credential-free profile template into an ignored directory:

```bash
export GOOGLE_CLOUD_PROJECT="your-google-cloud-project-id"
gcloud auth application-default login
mkdir -p .tools/dbt
cp dbt/profiles.yml.example .tools/dbt/profiles.yml
```

The profile reads the project ID from `GOOGLE_CLOUD_PROJECT` and contains no account identity, token, or credential file. Validate the connection:

```bash
source .venv/bin/activate
dbt debug --project-dir dbt --profiles-dir .tools/dbt
```

### Run the Week 5 Python metric validation

Install the pinned analysis dependencies in the same isolated environment:

```bash
python -m pip install -r requirements-analysis.txt
```

With BigQuery access configured, run:

```bash
GOOGLE_CLOUD_PROJECT=skillspring-analytics \
  ./.venv/bin/python scripts/validate_week5_metrics.py
```

The script uses Application Default Credentials, including the ignored
repository-local Cloud SDK configuration when present. It reads dbt fact and
mart tables only; it creates no warehouse objects. See
[`docs/week-5-python-validation.md`](docs/week-5-python-validation.md) for the
recomputation logic and captured results.

### Generate, validate, load, and build

Generate the approved dataset with the fixed seed, validate it independently, load the nine raw tables, and build the current dbt lineage:

```bash
python3 scripts/generate_demo_data.py --customers 50000 --output-dir data/generated/full
python3 scripts/validate_generated_data.py --data-dir data/generated/full
bash scripts/load_bigquery_raw.sh data/generated/full
dbt build --project-dir dbt --profiles-dir .tools/dbt --select path:models
```

The generator refuses to overwrite known output unless explicitly instructed, and the loader does not silently replace an existing raw table. See [`data/README.md`](data/README.md) before intentionally regenerating or replacing data.

## Data and privacy

The project uses generated data and contains no real customer information or payment credentials. Git contains the reproducible definitions and validation logic—not live BigQuery objects. Secrets, local profiles, credentials, generated warehouse extracts, and local virtual environments are excluded from version control.
