#!/usr/bin/env python3
"""Estimate ITT experiment outcomes and planning power from canonical BigQuery data."""

from __future__ import annotations

import json
import math
import os
from pathlib import Path
from statistics import NormalDist
from typing import Any

import pandas as pd
from google.cloud import bigquery


EXPERIMENT_ID = "onboarding_checklist_v1"
PROJECT_DEFAULT = "skillspring-analytics"
DATASET_DEFAULT = "skillspring_raw"
DATA_CUTOFF_EXCLUSIVE = "2026-07-01T00:00:00+00:00"
PRIMARY_WINDOW_DAYS = 7
SECONDARY_WINDOW_DAYS = 28
GUARDRAIL_WINDOW_DAYS = 90
ALPHA = 0.05
TARGET_POWER = 0.80
GUARDRAIL_MAX_INCREASE_PP = 0.02  # Provisional portfolio decision threshold; requires product-owner agreement.


def two_sided_power(p_control: float, p_treatment: float, n_control: int, n_treatment: int, alpha: float = ALPHA) -> float:
    """Large-sample normal-approximation power for a two-sample proportion test."""
    if n_control <= 0 or n_treatment <= 0 or not 0 <= p_control <= 1 or not 0 <= p_treatment <= 1:
        raise ValueError("Rates must be in [0, 1] and both arm sizes must be positive.")
    pooled = (p_control * n_control + p_treatment * n_treatment) / (n_control + n_treatment)
    se_null = math.sqrt(pooled * (1 - pooled) * (1 / n_control + 1 / n_treatment))
    se_alt = math.sqrt(
        p_control * (1 - p_control) / n_control
        + p_treatment * (1 - p_treatment) / n_treatment
    )
    if se_null == 0 or se_alt == 0:
        return 1.0 if p_control != p_treatment else alpha
    normal = NormalDist()
    critical = normal.inv_cdf(1 - alpha / 2)
    noncentrality = abs(p_treatment - p_control) / se_alt
    return normal.cdf(-critical - noncentrality) + 1 - normal.cdf(critical - noncentrality)


def minimum_detectable_effect(p_control: float, n_control: int, n_treatment: int, power: float = TARGET_POWER, alpha: float = ALPHA) -> float:
    """Find the smallest positive risk difference detectable at target power."""
    if not 0 < p_control < 1:
        raise ValueError("Control rate must be strictly between 0 and 1.")
    low, high = 0.0, 1.0 - p_control
    if two_sided_power(p_control, 1.0, n_control, n_treatment, alpha) < power:
        return high
    for _ in range(80):
        midpoint = (low + high) / 2
        if two_sided_power(p_control, p_control + midpoint, n_control, n_treatment, alpha) >= power:
            high = midpoint
        else:
            low = midpoint
    return high


def required_n_per_arm(p_control: float, absolute_mde: float, power: float = TARGET_POWER, alpha: float = ALPHA) -> int:
    """Find per-arm sample size for a positive absolute risk difference."""
    if not 0 < p_control < 1 or not 0 < absolute_mde < 1 - p_control:
        raise ValueError("Control rate and MDE must define a valid treatment rate in (0, 1).")
    low, high = 2, 1
    while two_sided_power(p_control, p_control + absolute_mde, high, high, alpha) < power:
        high *= 2
    while low < high:
        midpoint = (low + high) // 2
        if two_sided_power(p_control, p_control + absolute_mde, midpoint, midpoint, alpha) >= power:
            high = midpoint
        else:
            low = midpoint + 1
    return low


def compare_binary_outcome(name: str, data: pd.DataFrame, alpha: float = ALPHA) -> dict[str, Any]:
    """Return ITT rates, risk difference, Wald interval, and pooled z-test."""
    grouped = data.groupby("variant")[name].agg(["sum", "count"]).reindex(["control", "treatment"])
    x0, n0 = int(grouped.loc["control", "sum"]), int(grouped.loc["control", "count"])
    x1, n1 = int(grouped.loc["treatment", "sum"]), int(grouped.loc["treatment", "count"])
    if n0 == 0 or n1 == 0:
        raise ValueError("Both assigned variants need observations.")
    p0, p1 = x0 / n0, x1 / n1
    difference = p1 - p0
    se_diff = math.sqrt(p0 * (1 - p0) / n0 + p1 * (1 - p1) / n1)
    normal = NormalDist()
    zcrit = normal.inv_cdf(1 - alpha / 2)
    pooled = (x0 + x1) / (n0 + n1)
    se_test = math.sqrt(pooled * (1 - pooled) * (1 / n0 + 1 / n1))
    z_stat = 0.0 if se_test == 0 else difference / se_test
    p_value = math.erfc(abs(z_stat) / math.sqrt(2))
    return {
        "outcome": name,
        "control": {"events": x0, "assigned_customers": n0, "rate": p0},
        "treatment": {"events": x1, "assigned_customers": n1, "rate": p1},
        "risk_difference_treatment_minus_control": difference,
        "risk_difference_95pct_wald_ci": [difference - zcrit * se_diff, difference + zcrit * se_diff],
        "pooled_two_sided_z_test": {"z": z_stat, "p_value": p_value},
    }


def summarize(data: pd.DataFrame) -> dict[str, Any]:
    """Create the pre-specified primary, secondary, guardrail, and power results."""
    required = {"customer_id", "experiment_id", "variant", "assigned_at", "onboarding_completed_7d", "paid_start_28d", "refund_90d"}
    missing = required - set(data.columns)
    if missing:
        raise ValueError(f"Missing columns: {', '.join(sorted(missing))}")
    if data["customer_id"].duplicated().any() or data["experiment_id"].nunique() != 1:
        raise ValueError("Expected one row per customer for exactly one experiment.")
    if not data["variant"].isin(["control", "treatment"]).all():
        raise ValueError("Unexpected assignment variant.")

    primary = compare_binary_outcome("onboarding_completed_7d", data)
    n0 = primary["control"]["assigned_customers"]
    n1 = primary["treatment"]["assigned_customers"]
    p0 = primary["control"]["rate"]
    mde = minimum_detectable_effect(p0, n0, n1)
    secondary = compare_binary_outcome("paid_start_28d", data)
    guardrail = compare_binary_outcome("refund_90d", data)
    guardrail_margin = GUARDRAIL_MAX_INCREASE_PP
    upper_ci = guardrail["risk_difference_95pct_wald_ci"][1]
    guardrail["provisional_max_acceptable_increase"] = guardrail_margin
    guardrail["upper_ci_below_provisional_margin"] = upper_ci < guardrail_margin
    return {
        "experiment_id": str(data["experiment_id"].iloc[0]),
        "analysis_population": "All customers assigned to the experiment, analyzed by assigned variant (intention-to-treat).",
        "data_cutoff_exclusive": DATA_CUTOFF_EXCLUSIVE,
        "outcome_definitions": {
            "primary": f"At least one onboarding_completed event in the inclusive {PRIMARY_WINDOW_DAYS}-elapsed-day window after assignment; denominator is every assigned customer.",
            "secondary": f"At least one paid start in the inclusive {SECONDARY_WINDOW_DAYS}-elapsed-day window after assignment; denominator is every assigned customer.",
            "guardrail": f"At least one refund in the inclusive {GUARDRAIL_WINDOW_DAYS}-elapsed-day window after assignment; denominator is every assigned customer.",
        },
        "primary_outcome": primary,
        "planning_power": {
            "method": "Two-sided normal approximation for two independent proportions, equal planned allocation, alpha 0.05, target power 0.80.",
            "observed_control_rate_as_baseline": p0,
            "observed_arm_sizes": {"control": n0, "treatment": n1},
            "minimum_detectable_absolute_risk_difference": mde,
            "mde_percentage_points": mde * 100,
            "power_for_5pp_improvement": two_sided_power(p0, min(p0 + 0.05, 1.0), n0, n1),
            "required_customers_per_arm_for_5pp_improvement": required_n_per_arm(p0, 0.05),
        },
        "secondary_outcome": secondary,
        "guardrail_outcome": guardrail,
        "interpretation_limits": [
            "These are descriptive estimates from deterministic synthetic data, not evidence from a real product experiment.",
            "The power calculation uses the observed control rate as a planning baseline; it is not prospective assurance and does not guarantee a precise estimate.",
            "The 2 percentage-point refund margin is a provisional portfolio threshold that needs product-owner agreement.",
            "A non-significant result is not proof of no effect; interpret the interval and the MDE together.",
        ],
    }


def main() -> int:
    project = os.getenv("GOOGLE_CLOUD_PROJECT", PROJECT_DEFAULT)
    dataset = os.getenv("SKILLSPRING_RAW_DATASET", DATASET_DEFAULT)
    local_adc_dir = Path(__file__).resolve().parents[1] / ".tools" / "gcloud-config"
    if not os.getenv("GOOGLE_APPLICATION_CREDENTIALS") and (local_adc_dir / "application_default_credentials.json").exists():
        os.environ.setdefault("CLOUDSDK_CONFIG", str(local_adc_dir))
    client = bigquery.Client(project=project, location="EU")
    sql = f"""WITH assignments AS (
                 SELECT customer_id, experiment_id, variant, assigned_at
                 FROM `{project}.{dataset}.experiment_assignments`
                 WHERE experiment_id = @experiment_id
               ), outcomes AS (
                 SELECT a.customer_id, a.experiment_id, a.variant, a.assigned_at,
                   EXISTS (
                     SELECT 1 FROM `{project}.{dataset}.product_events` AS e
                     WHERE e.customer_id = a.customer_id
                       AND e.event_name = 'onboarding_completed'
                       AND e.occurred_at >= a.assigned_at
                       AND e.occurred_at <= TIMESTAMP_ADD(a.assigned_at, INTERVAL {PRIMARY_WINDOW_DAYS} DAY)
                   ) AS onboarding_completed_7d,
                   EXISTS (
                     SELECT 1 FROM `{project}.{dataset}.subscriptions` AS s
                     WHERE s.customer_id = a.customer_id
                       AND s.paid_started_at >= a.assigned_at
                       AND s.paid_started_at <= TIMESTAMP_ADD(a.assigned_at, INTERVAL {SECONDARY_WINDOW_DAYS} DAY)
                   ) AS paid_start_28d,
                   EXISTS (
                     SELECT 1
                     FROM `{project}.{dataset}.refunds` AS r
                     JOIN `{project}.{dataset}.payment_attempts` AS p USING (payment_attempt_id)
                     JOIN `{project}.{dataset}.invoices` AS i USING (invoice_id)
                     JOIN `{project}.{dataset}.subscriptions` AS s USING (subscription_id)
                     WHERE s.customer_id = a.customer_id
                       AND r.refunded_at >= a.assigned_at
                       AND r.refunded_at <= TIMESTAMP_ADD(a.assigned_at, INTERVAL {GUARDRAIL_WINDOW_DAYS} DAY)
                   ) AS refund_90d
                 FROM assignments AS a
               )
               SELECT * FROM outcomes"""
    job_config = bigquery.QueryJobConfig(
        query_parameters=[bigquery.ScalarQueryParameter("experiment_id", "STRING", EXPERIMENT_ID)]
    )
    frame = client.query(sql, job_config=job_config).result().to_dataframe(create_bqstorage_client=False)
    result = summarize(frame)
    result["project"] = project
    result["dataset"] = dataset
    result["experiment_id"] = EXPERIMENT_ID
    print(json.dumps(result, indent=2, default=str))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
