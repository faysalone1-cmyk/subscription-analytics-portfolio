#!/usr/bin/env python3
"""Export only governed aggregate marts for the standalone HTML dashboard."""

from __future__ import annotations

import json
import os
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path
from typing import Any

from google.cloud import bigquery


PROJECT_ID = os.environ.get("GOOGLE_CLOUD_PROJECT", "skillspring-analytics")
DATASET = "skillspring_analytics"
OUTPUT = Path(__file__).with_name("dashboard_data.js")
MAX_BYTES_BILLED = 100_000_000  # 100 MB ceiling across the bounded aggregate queries.

QUERIES = {
    "mrr": """
        SELECT snapshot_month, snapshot_date, subscription_count,
          active_subscription_count, beginning_mrr_eur, new_mrr_eur,
          expansion_mrr_eur, payment_status_mrr_change_eur, contraction_mrr_eur,
          churned_mrr_eur, ending_mrr_eur, arr_eur,
          mrr_bridge_difference_eur
        FROM `{project}.{dataset}.mart_subscription_mrr_monthly`
        ORDER BY snapshot_month
    """,
    "mrrByChannel": """
        SELECT snapshot_month, acquisition_channel, subscription_count,
          active_subscription_count, ending_mrr_eur, arr_eur
        FROM `{project}.{dataset}.mart_subscription_mrr_by_channel`
        ORDER BY snapshot_month, acquisition_channel
    """,
    "trial": """
        SELECT trial_start_month, acquisition_channel, eligible_trial_count,
          converted_trial_count, trial_to_paid_conversion_rate
        FROM `{project}.{dataset}.mart_trial_to_paid_conversion`
        ORDER BY trial_start_month, acquisition_channel
    """,
    "payment": """
        SELECT invoice_issue_month, acquisition_channel, invoice_count,
          eligible_mature_invoice_count, paid_mature_invoice_count, collection_rate,
          attempted_invoice_count, first_attempt_paid_invoice_count,
          first_attempt_success_rate, failed_mature_invoice_count,
          recovered_mature_invoice_count, payment_recovery_rate,
          collected_invoice_count, refunded_paid_invoice_count,
          invoice_refund_rate, gross_collected_eur, refunded_eur, refund_amount_rate
        FROM `{project}.{dataset}.mart_payment_health_monthly`
        ORDER BY invoice_issue_month, acquisition_channel
    """,
    "activation": """
        SELECT onboarding_start_month, platform,
          eligible_onboarding_customer_count, activated_customer_count,
          onboarding_completion_rate_7d
        FROM `{project}.{dataset}.mart_onboarding_activation`
        ORDER BY onboarding_start_month, platform
    """,
    "retention": """
        SELECT paid_start_month, acquisition_channel,
          eligible_paid_start_customer_count, retained_customer_count,
          retained_customer_rate_90d
        FROM `{project}.{dataset}.mart_customer_retention_90d`
        ORDER BY paid_start_month, acquisition_channel
    """,
    "revenueRetention": """
        SELECT reporting_month, observed_opening_customer_count,
          observed_opening_mrr_eur, gross_retained_mrr_ex_expansion_eur,
          net_retained_mrr_eur, grr_active_mrr, nrr_active_mrr,
          payment_lapse_customer_count, canceled_logo_loss_candidate_count,
          logo_churn_rate_excluding_past_due
        FROM `{project}.{dataset}.mart_customer_revenue_retention_monthly`
        ORDER BY reporting_month
    """,
}


def json_value(value: Any) -> Any:
    if isinstance(value, (date, datetime)):
        return value.isoformat()
    if isinstance(value, Decimal):
        return float(value)
    return value


def main() -> None:
    client = bigquery.Client(project=PROJECT_ID, location="EU")
    data: dict[str, Any] = {"project": PROJECT_ID, "dataset": DATASET, "cutoff": "2026-06-30"}
    for key, query in QUERIES.items():
        sql = query.format(project=PROJECT_ID, dataset=DATASET)
        job = client.query(
            sql,
            location="EU",
            job_config=bigquery.QueryJobConfig(maximum_bytes_billed=MAX_BYTES_BILLED),
        )
        data[key] = [
            {name: json_value(value) for name, value in row.items()}
            for row in job.result()
        ]

    counts = {name: len(rows) for name, rows in data.items() if isinstance(rows, list)}
    if counts != {
        "mrr": 18,
        "mrrByChannel": 108,
        "trial": 108,
        "payment": 108,
        "activation": 54,
        "retention": 96,
        "revenueRetention": 17,
    }:
        raise RuntimeError(f"Unexpected mart coverage; refusing to publish dashboard data: {counts}")

    OUTPUT.write_text(
        "/* Generated aggregate-only snapshot. Do not edit by hand. */\n"
        "window.SKILLSPRING_DATA = "
        + json.dumps(data, ensure_ascii=False, separators=(",", ":"))
        + ";\n",
        encoding="utf-8",
    )
    print(f"Wrote {OUTPUT.name}: " + ", ".join(f"{key}={value}" for key, value in counts.items()))


if __name__ == "__main__":
    main()
