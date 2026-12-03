#!/usr/bin/env python3
"""Summarize and chart governed 90-day retention by acquisition channel."""

from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
from xml.sax.saxutils import escape

import numpy as np
import pandas as pd
from google.cloud import bigquery


RATE_TOLERANCE = 1e-8
DEFAULT_OUTPUT = Path(__file__).resolve().parents[1] / "docs/assets/week5-retention-by-channel.svg"


def load_retention(project: str, dataset: str) -> pd.DataFrame:
    local_adc_dir = Path(__file__).resolve().parents[1] / ".tools" / "gcloud-config"
    if (
        not os.getenv("GOOGLE_APPLICATION_CREDENTIALS")
        and (local_adc_dir / "application_default_credentials.json").exists()
    ):
        os.environ.setdefault("CLOUDSDK_CONFIG", str(local_adc_dir))

    client = bigquery.Client(project=project, location="EU")
    query = f"""SELECT paid_start_month, acquisition_channel,
                       eligible_paid_start_customer_count,
                       retained_customer_count, retained_customer_rate_90d
                FROM `{project}.{dataset}.mart_customer_retention_90d`
                ORDER BY paid_start_month, acquisition_channel"""
    return client.query(query).result().to_dataframe(create_bqstorage_client=False)


def summarize(frame: pd.DataFrame) -> tuple[pd.DataFrame, dict[str, object]]:
    required = {
        "paid_start_month",
        "acquisition_channel",
        "eligible_paid_start_customer_count",
        "retained_customer_count",
        "retained_customer_rate_90d",
    }
    missing_columns = required - set(frame.columns)
    if missing_columns:
        raise ValueError(f"retention mart is missing columns: {sorted(missing_columns)}")
    if frame.empty:
        raise ValueError("retention mart returned no cohort rows")

    frame = frame.copy()
    frame["paid_start_month"] = pd.to_datetime(frame["paid_start_month"])
    count_columns = [
        "eligible_paid_start_customer_count",
        "retained_customer_count",
    ]
    for column in count_columns:
        frame[column] = pd.to_numeric(frame[column], errors="raise").astype("int64")
    frame["retained_customer_rate_90d"] = pd.to_numeric(
        frame["retained_customer_rate_90d"], errors="raise"
    ).astype("float64")

    if (frame["eligible_paid_start_customer_count"] <= 0).any():
        raise ValueError("eligible cohort counts must be positive")
    if (
        (frame["retained_customer_count"] < 0)
        | (frame["retained_customer_count"] > frame["eligible_paid_start_customer_count"])
    ).any():
        raise ValueError("retained customer counts must be between zero and eligible customers")

    frame["recomputed_rate"] = (
        frame["retained_customer_count"]
        / frame["eligible_paid_start_customer_count"]
    )
    rate_gap = (
        frame["recomputed_rate"] - frame["retained_customer_rate_90d"]
    ).abs()
    if not np.all(rate_gap <= RATE_TOLERANCE):
        raise ValueError("mart rates do not reconcile to retained / eligible counts")

    summary = (
        frame.groupby("acquisition_channel", as_index=False)
        .agg(
            eligible_customers=("eligible_paid_start_customer_count", "sum"),
            retained_customers=("retained_customer_count", "sum"),
            cohort_months=("paid_start_month", "nunique"),
        )
    )
    monthly_ranges = (
        frame.groupby("acquisition_channel", as_index=False)
        .agg(
            lowest_monthly_rate=("recomputed_rate", "min"),
            highest_monthly_rate=("recomputed_rate", "max"),
            smallest_monthly_cohort=("eligible_paid_start_customer_count", "min"),
            largest_monthly_cohort=("eligible_paid_start_customer_count", "max"),
        )
    )
    summary = summary.merge(monthly_ranges, on="acquisition_channel", validate="one_to_one")
    summary["retention_rate"] = (
        summary["retained_customers"] / summary["eligible_customers"]
    )
    summary = summary.sort_values("retention_rate", ascending=True).reset_index(drop=True)

    total_eligible = int(summary["eligible_customers"].sum())
    total_retained = int(summary["retained_customers"].sum())
    overall_rate = total_retained / total_eligible
    overall = {
        "cohort_rows": int(len(frame)),
        "cohort_months": int(frame["paid_start_month"].nunique()),
        "first_cohort_month": frame["paid_start_month"].min().date().isoformat(),
        "last_cohort_month": frame["paid_start_month"].max().date().isoformat(),
        "eligible_customers": total_eligible,
        "retained_customers": total_retained,
        "weighted_retention_rate": overall_rate,
        "channel_spread_percentage_points": float(
            (summary["retention_rate"].max() - summary["retention_rate"].min()) * 100
        ),
    }
    return summary, overall


def render_svg(summary: pd.DataFrame, overall: dict[str, object], output: Path) -> None:
    width, height = 1000, 590
    plot_left, plot_right = 112, 950
    plot_top, plot_bottom = 140, 420
    rates = summary["retention_rate"].to_numpy(dtype="float64") * 100
    y_min = math.floor(float(rates.min())) - 1
    y_max = math.ceil(float(rates.max())) + 1
    if y_max - y_min < 4:
        midpoint = (y_min + y_max) / 2
        y_min, y_max = math.floor(midpoint - 2), math.ceil(midpoint + 2)

    def y_for(value: float) -> float:
        return plot_bottom - (value - y_min) / (y_max - y_min) * (plot_bottom - plot_top)

    plot_width = plot_right - plot_left
    band = plot_width / len(summary)
    bar_width = min(74, band * 0.58)
    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}" role="img">',
        "<title>90-day customer retention by acquisition channel</title>",
        "<desc>Customer-weighted retention among mature first paid-start cohorts. The vertical axis is truncated to show a narrow descriptive range.</desc>",
        '<rect width="100%" height="100%" fill="#ffffff"/>',
        '<text x="52" y="48" font-family="Arial, sans-serif" font-size="25" font-weight="700" fill="#18212f">90-day retention by acquisition channel</text>',
        f'<text x="52" y="80" font-family="Arial, sans-serif" font-size="15" fill="#536172">{escape(str(overall["first_cohort_month"]))} to {escape(str(overall["last_cohort_month"]))} first-paid cohorts · customer-weighted</text>',
    ]

    for tick in range(y_min, y_max + 1):
        y = y_for(float(tick))
        svg.append(
            f'<line x1="{plot_left}" y1="{y:.1f}" x2="{plot_right}" y2="{y:.1f}" stroke="#e7edf3" stroke-width="1"/>'
        )
        svg.append(
            f'<text x="{plot_left - 14}" y="{y + 5:.1f}" text-anchor="end" font-family="Arial, sans-serif" font-size="13" fill="#536172">{tick}%</text>'
        )

    overall_pct = float(overall["weighted_retention_rate"]) * 100
    overall_y = y_for(overall_pct)
    svg.append(
        f'<line x1="{plot_left}" y1="{overall_y:.1f}" x2="{plot_right}" y2="{overall_y:.1f}" stroke="#b45309" stroke-width="2" stroke-dasharray="7 5"/>'
    )
    svg.append(
        f'<text x="{plot_right - 4}" y="{overall_y - 8:.1f}" text-anchor="end" font-family="Arial, sans-serif" font-size="13" font-weight="700" fill="#92400e">Overall {overall_pct:.2f}%</text>'
    )

    for index, row in summary.iterrows():
        center = plot_left + band * (index + 0.5)
        rate = float(row["retention_rate"]) * 100
        top = y_for(rate)
        x = center - bar_width / 2
        svg.append(
            f'<rect x="{x:.1f}" y="{top:.1f}" width="{bar_width:.1f}" height="{plot_bottom - top:.1f}" rx="4" fill="#3b82f6"/>'
        )
        svg.append(
            f'<text x="{center:.1f}" y="{top - 10:.1f}" text-anchor="middle" font-family="Arial, sans-serif" font-size="14" font-weight="700" fill="#18212f">{rate:.2f}%</text>'
        )
        label = str(row["acquisition_channel"]).replace("_", " ")
        svg.append(
            f'<text x="{center:.1f}" y="{plot_bottom + 25}" text-anchor="middle" font-family="Arial, sans-serif" font-size="13" fill="#344054">{escape(label)}</text>'
        )
        svg.append(
            f'<text x="{center:.1f}" y="{plot_bottom + 48}" text-anchor="middle" font-family="Arial, sans-serif" font-size="12" fill="#667085">n={int(row["eligible_customers"]):,}</text>'
        )

    svg.extend(
        [
            f'<text x="{plot_left}" y="{plot_bottom + 82}" font-family="Arial, sans-serif" font-size="12" fill="#536172">Mature eligible customers across {int(overall["cohort_months"])} monthly cohorts</text>',
            f'<text x="52" y="{height - 28}" font-family="Arial, sans-serif" font-size="12" fill="#667085">Synthetic data · first paid start per customer · retained if a lesson start/completion occurs on days 61–90 · y-axis starts at {y_min}%</text>',
            "</svg>",
        ]
    )
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("\n".join(svg) + "\n", encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", default=os.getenv("GOOGLE_CLOUD_PROJECT"))
    parser.add_argument("--dataset", default=os.getenv("BIGQUERY_DATASET", "skillspring_analytics"))
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()
    if not args.project:
        parser.error("set GOOGLE_CLOUD_PROJECT or pass --project")

    frame = load_retention(args.project, args.dataset)
    summary, overall = summarize(frame)
    render_svg(summary, overall, args.output)
    report = {
        "overall": overall,
        "channels": summary.to_dict(orient="records"),
        "chart": str(args.output),
        "status": "PASS",
    }
    print(json.dumps(report, indent=2, default=str))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
