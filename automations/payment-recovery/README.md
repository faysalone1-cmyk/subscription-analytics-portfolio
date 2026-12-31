# SkillSpring payment recovery automation

This n8n workflow turns SkillSpring's validated invoice-payment outcomes into a text briefing saved to a local folder. Finance or Payments can compare recovery across two invoice-issue cohorts and inspect a failure log when the query, count validation, or report write fails.

## Included files

- `workflow.json` — importable workflow with credential references and instance metadata removed. Select your own Google credential and replace `YOUR_GCP_PROJECT_ID` in the BigQuery project field and SQL.
- `payment-recovery.sql` — the same SQL template used by the BigQuery node. Its `{{ $json... }}` expressions are resolved by n8n before submission, so this file requires substituted settings to run in BigQuery directly.
- `examples/payment-recovery-briefing.txt` — saved synthetic-data report.
- `examples/*-failure.json` — actual controlled-failure logs from the local demonstration.

## Workflow

Manual trigger → Reporting Settings → Query Payment Recovery Cohorts → Validate Recovery Results → Build Recovery Briefing → Create Text Report → Save Report to Mac.

The query, validator, and report writer each route their error output to a dedicated log builder. These builders feed the shared Create Failure Log File → Save Failure Log to Mac → Mark Run Failed chain. Stop And Error preserves a failed execution status after the log is written.

## Metric definition and result

Recovery rate is recovered invoices divided by invoices with at least one failed collection attempt. Counts use one row per invoice from `skillspring_analytics.int_invoice_payment_outcomes`, excluding void invoices. Rates are calculated from cohort counts, without averaging daily percentages.

| Invoice issue cohort | Eligible invoices | Failed invoices | Recovered | Unrecovered | Recovery rate |
|---|---:|---:|---:|---:|---:|
| 19–25 June 2026 | 2,720 | 273 | 179 | 94 | 65.57% |
| 12–18 June 2026 | 2,796 | 291 | 185 | 106 | 63.57% |

The change is +1.99 percentage points, calculated before presentation rounding. Settings use an exclusive reporting cutoff of `2026-07-01`, five maturity days, and seven comparison days. Matching the existing model's date-based maturity rule makes 25 June the latest eligible invoice date. Outcomes are observed through 30 June 2026. Older invoices have had longer to recover, so this is a descriptive comparison.

## Setup

1. Make the SkillSpring EU BigQuery dataset and the invoice-payment lineage available. Follow the repository's [raw-load evidence](../../docs/raw-data-load-validation.md) and [payment validation review](../../docs/payment-recovery-validation-review.md).
2. Run a self-hosted n8n instance supporting the node versions in the export. Mount its persistent data at `/home/node/.n8n`. Add a separate writable host-folder bind mount at `/files` and set `N8N_RESTRICT_FILE_ACCESS_TO=/files`. For example, the existing container configuration needs `--mount "type=bind,source=$HOME/Downloads/SkillSpring Reports,target=/files"`. Create the host folder first. Preserve the existing n8n data volume and encryption configuration when changing containers.
3. Import `workflow.json` through n8n's import-from-file menu. The exported workflow uses a manual trigger and is inactive.
4. Open Query Payment Recovery Cohorts. Select your Google BigQuery OAuth credential, set your project ID, and replace `YOUR_GCP_PROJECT_ID` in the fully qualified SQL relation. Google OAuth setup must authorize the local callback shown by your credential panel. The local demonstration used `http://localhost:5678/rest/oauth2-credential/callback`.
5. Keep Location `EU` and Maximum Bytes Billed `2000000000`. Confirm Reporting Settings retains cutoff `2026-07-01`, maturity `5`, and comparison `7`.
6. Execute the complete workflow. Check `/files/skillspring-payment-recovery-2026-07-01.txt` in the mounted host folder. Repeated successful runs replace the same cutoff's report.

The exported workflow references the node name `Reporting Settings` in JavaScript. Keep that name, or update the reference when renaming it. The SQL rejects other snapshot cutoffs. Changing the cutoff requires a source that supports the new observation boundary and a corresponding query review.

## Validation and demonstrated failures

The validator requires exactly one current and one previous period, converts invoice counts to non-negative safe integers, checks recovered ≤ failed ≤ eligible, and reconciles recovered + unrecovered = failed. These are consistency checks. They do not prove source coverage or detect every upstream data error.

| Scenario | Demonstration | Evidence |
|---|---|---|
| Successful run | Generate and save the report automatically | `examples/payment-recovery-briefing.txt` |
| Query failure | Temporarily use unsupported cutoff `2026-07-02` | `examples/query-failure.json`, execution 23 |
| Validation routing failure | Temporarily throw a controlled error at the top of the validator | `examples/validation-failure.json`, execution 27 |
| Report-save failure | Temporarily target a nonexistent subfolder for the report write | `examples/report-save-failure.json`, execution 37 |

After each failure test, the changed setting or code was restored and a successful full run was reported. The export contains the restored cutoff, validator, and report path. The forced validation exception tests routing and logging, rather than the validator's ability to detect a corrupted count.

## Operational limits

- This is a manually executed historical-snapshot demonstration. Scheduling is not configured.
- Source completeness and freshness checks are not implemented. Empty or incomplete sources need additional coverage controls before operational use.
- Failure logs use `/files` too. A missing subfolder can be logged in its parent, but a full disk or unwritable mount can prevent both report and failure-log writes. Execution history is then the remaining diagnostic record, subject to n8n retention settings.
- Briefing generation and file conversion errors stop the execution through n8n's default behavior. They do not have dedicated log-builder branches.
- A same-cutoff report from an earlier successful run remains after a later failed run. Check execution history, failure logs, and the report modification time when assessing its status.
- Google OAuth credentials may require reconnection. BigQuery sandbox objects have limited lifetimes. On 31 December 2026, the original raw tables and staging views were missing, while newer AI objects remained. The original validated CSVs were reloaded and 15 selected models plus 190 dbt tests completed with `PASS=205 WARN=0 ERROR=0 SKIP=0` before the n8n success path was rerun. Expiration is consistent with the project's documented sandbox limits, but the deletion cause was not independently audited.
- The workflow uses synthetic EUR data. The measured result is a reproducible prototype output. Commercial savings and time savings have not been measured.

## Publication

The public template omits the local credential reference, workflow identity, instance metadata, and pinned execution data. The Google project ID is a placeholder. Configure credentials inside your own n8n instance. Review failure messages before sharing future logs because errors may include resource names or data from their source.
