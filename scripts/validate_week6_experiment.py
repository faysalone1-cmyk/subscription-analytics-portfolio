#!/usr/bin/env python3
"""Audit assignment integrity and baseline balance for the Week 6 experiment."""

from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path
from typing import Any

import pandas as pd
from google.cloud import bigquery


EXPERIMENT_ID = "onboarding_checklist_v1"
VARIANTS = ("control", "treatment")
ALLOCATION = 0.5
SRM_ALERT_P = 0.001
SMD_REVIEW_THRESHOLD = 0.1
CUTOFF_EXCLUSIVE = pd.Timestamp("2026-07-01T00:00:00Z")
MATURITY_DAYS = 90
BALANCE_COLUMNS = ("acquisition_channel", "country_code", "device_type", "learning_goal", "signup_month")


def sample_ratio_diagnostic(counts: dict[str, int], allocation: float = ALLOCATION) -> dict[str, Any]:
    """Pearson chi-square diagnostic for a two-arm fixed allocation."""
    control, treatment = int(counts["control"]), int(counts["treatment"])
    total = control + treatment
    expected_each = total * allocation
    if total == 0 or not 0 < allocation < 1:
        raise ValueError("Need assignments and an allocation strictly between 0 and 1.")
    statistic = (control - expected_each) ** 2 / expected_each + (treatment - expected_each) ** 2 / expected_each
    # For 1 degree of freedom, the chi-square survival probability is erfc(sqrt(x/2)).
    p_value = math.erfc(math.sqrt(statistic / 2))
    return {
        "counts": {"control": control, "treatment": treatment},
        "observed_treatment_share": treatment / total,
        "expected_each": expected_each,
        "chi_square": statistic,
        "p_value": p_value,
        "alert_threshold_p": SRM_ALERT_P,
        "status": "ALERT" if p_value < SRM_ALERT_P else "PASS",
    }


def categorical_balance(frame: pd.DataFrame, column: str) -> dict[str, Any]:
    """Return the largest absolute level-wise SMD for a categorical baseline field."""
    levels = sorted(frame[column].fillna("(missing)").astype(str).unique())
    control = frame[frame["variant"] == "control"][column].fillna("(missing)").astype(str)
    treatment = frame[frame["variant"] == "treatment"][column].fillna("(missing)").astype(str)
    results = []
    for level in levels:
        p_c = float((control == level).mean())
        p_t = float((treatment == level).mean())
        pooled_sd = math.sqrt((p_c * (1 - p_c) + p_t * (1 - p_t)) / 2)
        smd = 0.0 if pooled_sd == 0 else (p_t - p_c) / pooled_sd
        results.append({"level": level, "control_share": p_c, "treatment_share": p_t, "smd": smd})
    max_abs_smd = max((abs(row["smd"]) for row in results), default=0.0)
    return {
        "field": column,
        "level_diagnostics": results,
        "max_abs_smd": max_abs_smd,
        "review_threshold_abs_smd": SMD_REVIEW_THRESHOLD,
        "status": "REVIEW" if max_abs_smd >= SMD_REVIEW_THRESHOLD else "PASS",
    }


def audit_assignments(frame: pd.DataFrame) -> dict[str, Any]:
    """Validate key/timing/follow-up and summarize allocation and baseline balance."""
    required = {"customer_id", "experiment_id", "variant", "assigned_at", "first_exposed_at", "signup_at", *BALANCE_COLUMNS[:-1]}
    missing_columns = sorted(required - set(frame.columns))
    if missing_columns:
        raise ValueError(f"Missing required columns: {', '.join(missing_columns)}")
    data = frame.copy()
    for col in ("assigned_at", "first_exposed_at", "signup_at"):
        data[col] = pd.to_datetime(data[col], utc=True, errors="coerce")
    data["signup_month"] = data["signup_at"].dt.strftime("%Y-%m")

    invalid_variant = int((~data["variant"].isin(VARIANTS)).sum())
    duplicate_keys = int(data.duplicated(["customer_id", "experiment_id"], keep=False).sum())
    required_fields = [
        "customer_id", "experiment_id", "variant", "assigned_at", "signup_at",
        "acquisition_channel", "country_code", "device_type", "learning_goal",
    ]
    missing_keys = int(data[required_fields].isna().any(axis=1).sum())
    unexpected_experiment_ids = sorted(set(data["experiment_id"].dropna().astype(str)) - {EXPERIMENT_ID})
    assignment_before_signup = int((data["assigned_at"] < data["signup_at"]).sum())
    assignment_not_at_signup = int((data["assigned_at"] != data["signup_at"]).sum())
    exposure_before_assignment = int((data["first_exposed_at"].notna() & (data["first_exposed_at"] < data["assigned_at"])).sum())
    followup_incomplete = int(((data["assigned_at"] + pd.Timedelta(days=MATURITY_DAYS)) > CUTOFF_EXCLUSIVE).sum())
    counts = data["variant"].value_counts().reindex(VARIANTS, fill_value=0).astype(int).to_dict()
    exposure = {
        variant: float(data.loc[data["variant"] == variant, "first_exposed_at"].notna().mean())
        for variant in VARIANTS
    }
    balance = [categorical_balance(data, col) for col in BALANCE_COLUMNS]
    integrity = {
        "rows": int(len(data)),
        "experiment_ids": sorted(data["experiment_id"].dropna().astype(str).unique().tolist()),
        "unexpected_experiment_ids": unexpected_experiment_ids,
        "duplicate_customer_experiment_rows": duplicate_keys,
        "rows_with_missing_required_fields": missing_keys,
        "invalid_variant_rows": invalid_variant,
        "assignments_before_signup": assignment_before_signup,
        "assignments_not_at_signup": assignment_not_at_signup,
        "exposures_before_assignment": exposure_before_assignment,
        "customers_without_full_90_day_followup": followup_incomplete,
        "assignment_min": data["assigned_at"].min(),
        "assignment_max": data["assigned_at"].max(),
        "cutoff_exclusive": CUTOFF_EXCLUSIVE,
    }
    integrity_failures = [
        integrity[key] for key in (
            "duplicate_customer_experiment_rows", "rows_with_missing_required_fields", "invalid_variant_rows",
            "assignments_before_signup", "exposures_before_assignment", "customers_without_full_90_day_followup",
        )
    ]
    integrity_failures.append(len(unexpected_experiment_ids))
    srm = sample_ratio_diagnostic(counts)
    return {
        "integrity": integrity,
        "sample_ratio": srm,
        "baseline_balance": balance,
        "exposure_rate_by_assigned_variant_descriptive_only": exposure,
        "interpretation": {
            "assignment_integrity": "PASS" if not any(integrity_failures) else "FAIL",
            "balance_review": "REVIEW" if any(item["status"] == "REVIEW" for item in balance) else "PASS",
            "overall_status": (
                "FAIL" if any(integrity_failures) or srm["status"] == "ALERT"
                else "REVIEW" if any(item["status"] == "REVIEW" for item in balance)
                else "PASS"
            ),
            "srm_interpretation": "SRM alert is a diagnostic, not proof of correct randomization when it passes.",
            "balance_interpretation": "Absolute SMD below 0.10 is a review heuristic, not a significance test or proof of randomization.",
            "exposure_interpretation": "Exposure is post-assignment and may be affected by treatment; do not filter the primary intention-to-treat analysis on exposure.",
        },
    }


def main() -> int:
    project = os.getenv("GOOGLE_CLOUD_PROJECT", "skillspring-analytics")
    dataset = os.getenv("SKILLSPRING_RAW_DATASET", "skillspring_raw")
    local_adc_dir = Path(__file__).resolve().parents[1] / ".tools" / "gcloud-config"
    if not os.getenv("GOOGLE_APPLICATION_CREDENTIALS") and (local_adc_dir / "application_default_credentials.json").exists():
        os.environ.setdefault("CLOUDSDK_CONFIG", str(local_adc_dir))
    client = bigquery.Client(project=project, location="EU")
    sql = f"""SELECT a.customer_id, a.experiment_id, a.variant, a.assigned_at,
                      a.first_exposed_at, c.signup_at, c.acquisition_channel,
                      c.country_code, c.device_type, c.learning_goal
               FROM `{project}.{dataset}.experiment_assignments` AS a
               LEFT JOIN `{project}.{dataset}.customers` AS c USING (customer_id)
               WHERE a.experiment_id = @experiment_id"""
    config = bigquery.QueryJobConfig(query_parameters=[bigquery.ScalarQueryParameter("experiment_id", "STRING", EXPERIMENT_ID)])
    frame = client.query(sql, job_config=config).result().to_dataframe(create_bqstorage_client=False)
    report = audit_assignments(frame)
    report["project"] = project
    report["dataset"] = dataset
    report["experiment_id"] = EXPERIMENT_ID
    print(json.dumps(report, indent=2, default=str))
    return 0 if report["interpretation"]["overall_status"] == "PASS" else 1


if __name__ == "__main__":
    raise SystemExit(main())
