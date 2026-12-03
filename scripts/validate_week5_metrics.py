#!/usr/bin/env python3
"""Independently recompute selected governed metrics from dbt model inputs.

Reads the existing BigQuery dbt lineage, recomputes three metrics in pandas and
NumPy, compares them with their published marts, and exits non-zero on drift.
It does not create or modify warehouse objects.
"""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path
from typing import Any

import numpy as np
import pandas as pd
from google.cloud import bigquery


CUTOFF = pd.Timestamp("2026-07-01T00:00:00Z")
FLOAT_TOLERANCE = 1e-8


def dataframe(client: bigquery.Client, sql: str) -> pd.DataFrame:
    return client.query(sql).result().to_dataframe(create_bqstorage_client=False)


def timestamp_column(frame: pd.DataFrame, column: str) -> pd.Series:
    return pd.to_datetime(frame[column], utc=True)


def compare_metric(
    name: str,
    expected: pd.DataFrame,
    actual: pd.DataFrame,
    keys: list[str],
    metrics: dict[str, float],
) -> dict[str, Any]:
    merged = expected.merge(actual, on=keys, how="outer", suffixes=("_python", "_dbt"), indicator=True)
    missing = int((merged["_merge"] != "both").sum())
    differences: dict[str, float] = {}
    for metric, tolerance in metrics.items():
        left = pd.to_numeric(merged[f"{metric}_python"], errors="coerce").astype("float64")
        right = pd.to_numeric(merged[f"{metric}_dbt"], errors="coerce").astype("float64")
        delta = (left - right).abs()
        differences[metric] = float(delta.max()) if delta.notna().any() else 0.0
        missing += int(delta.isna().sum())
        missing += int((delta > tolerance).sum())
    return {
        "metric": name,
        "groups_checked": int(len(merged)),
        "unmatched_groups_or_values": missing,
        "max_absolute_difference": differences,
        "status": "PASS" if missing == 0 else "FAIL",
    }


def check_mrr(client: bigquery.Client, project: str, dataset: str) -> dict[str, Any]:
    fact = dataframe(
        client,
        f"""SELECT snapshot_month, subscription_id, is_mrr_eligible, mrr_eur
            FROM `{project}.{dataset}.fct_subscription_mrr_monthly`""",
    )
    fact["mrr_eur"] = pd.to_numeric(fact["mrr_eur"], errors="raise").astype("float64")
    fact["active_mrr_eur"] = np.where(fact["is_mrr_eligible"], fact["mrr_eur"], 0.0)
    expected = (
        fact.groupby("snapshot_month", as_index=False)
        .agg(
            active_subscription_count=("is_mrr_eligible", "sum"),
            ending_mrr_eur=("active_mrr_eur", "sum"),
        )
    )
    expected["arr_eur"] = expected["ending_mrr_eur"] * 12
    actual = dataframe(
        client,
        f"""SELECT snapshot_month, active_subscription_count, ending_mrr_eur, arr_eur
            FROM `{project}.{dataset}.mart_subscription_mrr_monthly`""",
    )
    return compare_metric(
        "monthly active subscriptions, ending MRR, and ARR",
        expected,
        actual,
        ["snapshot_month"],
        {
            "active_subscription_count": 0,
            "ending_mrr_eur": FLOAT_TOLERANCE,
            "arr_eur": FLOAT_TOLERANCE,
        },
    )


def check_trial_conversion(client: bigquery.Client, project: str, dataset: str) -> dict[str, Any]:
    trials = dataframe(
        client,
        f"""SELECT subscription_id, customer_id, trial_started_at
            FROM `{project}.{dataset}.fct_subscriptions`
            WHERE trial_started_at IS NOT NULL
              AND trial_started_at < TIMESTAMP('{CUTOFF.isoformat()}')""",
    )
    customers = dataframe(
        client,
        f"""SELECT customer_id, COALESCE(acquisition_channel, 'unknown') AS acquisition_channel
            FROM `{project}.{dataset}.dim_customers`""",
    )
    events = dataframe(
        client,
        f"""SELECT subscription_id, MIN(event_at) AS first_conversion_at
            FROM `{project}.{dataset}.fct_subscription_events`
            WHERE event_type = 'trial_converted'
              AND from_status = 'trialing' AND to_status = 'active'
            GROUP BY subscription_id""",
    )
    trials["trial_started_at"] = timestamp_column(trials, "trial_started_at")
    events["first_conversion_at"] = pd.to_datetime(events["first_conversion_at"], utc=True)
    trials = trials.merge(customers, on="customer_id", how="left").merge(events, on="subscription_id", how="left")
    mature = trials[trials["trial_started_at"] + pd.Timedelta(days=14) <= CUTOFF].copy()
    mature["converted"] = (
        mature["first_conversion_at"].notna()
        & (mature["first_conversion_at"] >= mature["trial_started_at"])
        & (mature["first_conversion_at"] <= mature["trial_started_at"] + pd.Timedelta(days=14))
    )
    mature["trial_start_month"] = (
        mature["trial_started_at"].dt.tz_convert(None).dt.to_period("M").dt.to_timestamp().dt.date
    )
    expected = (
        mature.groupby(["trial_start_month", "acquisition_channel"], as_index=False)
        .agg(
            eligible_trial_count=("subscription_id", "size"),
            converted_trial_count=("converted", "sum"),
        )
    )
    expected["trial_to_paid_conversion_rate"] = expected["converted_trial_count"] / expected["eligible_trial_count"]
    actual = dataframe(
        client,
        f"""SELECT trial_start_month, acquisition_channel, eligible_trial_count,
                   converted_trial_count, trial_to_paid_conversion_rate
            FROM `{project}.{dataset}.mart_trial_to_paid_conversion`""",
    )
    return compare_metric(
        "14-day mature trial-to-paid conversion",
        expected,
        actual,
        ["trial_start_month", "acquisition_channel"],
        {
            "eligible_trial_count": 0,
            "converted_trial_count": 0,
            "trial_to_paid_conversion_rate": FLOAT_TOLERANCE,
        },
    )


def check_retention(client: bigquery.Client, project: str, dataset: str) -> dict[str, Any]:
    starts = dataframe(
        client,
        f"""SELECT customer_id, subscription_id, paid_started_at
            FROM `{project}.{dataset}.fct_subscriptions`
            WHERE paid_started_at IS NOT NULL
              AND paid_started_at < TIMESTAMP('{CUTOFF.isoformat()}')""",
    )
    customers = dataframe(
        client,
        f"""SELECT customer_id, COALESCE(acquisition_channel, 'unknown') AS acquisition_channel
            FROM `{project}.{dataset}.dim_customers`""",
    )
    events = dataframe(
        client,
        f"""SELECT customer_id, occurred_at
            FROM `{project}.{dataset}.fct_product_events`
            WHERE event_name IN ('lesson_started', 'lesson_completed')
              AND occurred_at < TIMESTAMP('{CUTOFF.isoformat()}')""",
    )
    starts["paid_started_at"] = timestamp_column(starts, "paid_started_at")
    starts = starts.sort_values(["customer_id", "paid_started_at", "subscription_id"])
    starts = starts.drop_duplicates("customer_id", keep="first")
    starts = starts.merge(customers, on="customer_id", how="left")
    mature = starts[starts["paid_started_at"] + pd.Timedelta(days=90) <= CUTOFF].copy()
    mature["paid_start_month"] = (
        mature["paid_started_at"].dt.tz_convert(None).dt.to_period("M").dt.to_timestamp().dt.date
    )

    events["occurred_at"] = timestamp_column(events, "occurred_at")
    matched = events.merge(
        mature[["customer_id", "paid_started_at"]], on="customer_id", how="inner"
    )
    retained = matched[
        (matched["occurred_at"] > matched["paid_started_at"] + pd.Timedelta(days=60))
        & (matched["occurred_at"] <= matched["paid_started_at"] + pd.Timedelta(days=90))
    ][["customer_id"]].drop_duplicates()
    mature["retained"] = mature["customer_id"].isin(retained["customer_id"])
    expected = (
        mature.groupby(["paid_start_month", "acquisition_channel"], as_index=False)
        .agg(
            eligible_paid_start_customer_count=("customer_id", "size"),
            retained_customer_count=("retained", "sum"),
        )
    )
    expected["retained_customer_rate_90d"] = (
        expected["retained_customer_count"] / expected["eligible_paid_start_customer_count"]
    )
    actual = dataframe(
        client,
        f"""SELECT paid_start_month, acquisition_channel,
                   eligible_paid_start_customer_count, retained_customer_count,
                   retained_customer_rate_90d
            FROM `{project}.{dataset}.mart_customer_retention_90d`""",
    )
    return compare_metric(
        "90-day paid-start customer retention",
        expected,
        actual,
        ["paid_start_month", "acquisition_channel"],
        {
            "eligible_paid_start_customer_count": 0,
            "retained_customer_count": 0,
            "retained_customer_rate_90d": FLOAT_TOLERANCE,
        },
    )


def main() -> int:
    project = os.getenv("GOOGLE_CLOUD_PROJECT")
    dataset = os.getenv("BIGQUERY_DATASET", "skillspring_analytics")
    if not project:
        print("ERROR: set GOOGLE_CLOUD_PROJECT to the existing BigQuery project.", file=sys.stderr)
        return 2

    local_adc_dir = Path(__file__).resolve().parents[1] / ".tools" / "gcloud-config"
    if not os.getenv("GOOGLE_APPLICATION_CREDENTIALS") and (local_adc_dir / "application_default_credentials.json").exists():
        os.environ.setdefault("CLOUDSDK_CONFIG", str(local_adc_dir))

    client = bigquery.Client(project=project, location="EU")
    results = [
        check_mrr(client, project, dataset),
        check_trial_conversion(client, project, dataset),
        check_retention(client, project, dataset),
    ]
    report = {
        "reporting_cutoff_exclusive": CUTOFF.isoformat(),
        "project": project,
        "dataset": dataset,
        "results": results,
        "overall_status": "PASS" if all(item["status"] == "PASS" for item in results) else "FAIL",
    }
    print(json.dumps(report, indent=2, default=str))
    return 0 if report["overall_status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
