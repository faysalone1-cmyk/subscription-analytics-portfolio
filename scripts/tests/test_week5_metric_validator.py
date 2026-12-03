"""Unit tests for metric comparison and drift detection."""

from __future__ import annotations

import unittest

import pandas as pd

from scripts.validate_week5_metrics import compare_metric


class CompareMetricTests(unittest.TestCase):
    def setUp(self) -> None:
        self.expected = pd.DataFrame(
            {"month": ["2026-01-01"], "customer_count": [100], "rate": [0.25]}
        )
        self.metrics = {"customer_count": 0, "rate": 0.1}

    def compare(self, actual: pd.DataFrame) -> dict:
        return compare_metric(
            "example metric",
            self.expected,
            actual,
            ["month"],
            self.metrics,
        )

    def test_exact_match_passes(self) -> None:
        result = self.compare(self.expected.copy())
        self.assertEqual(result["status"], "PASS")
        self.assertEqual(result["groups_checked"], 1)
        self.assertEqual(result["unmatched_groups_or_values"], 0)

    def test_difference_within_tolerance_passes(self) -> None:
        actual = self.expected.copy()
        actual.loc[0, "rate"] = 0.30
        result = self.compare(actual)
        self.assertEqual(result["status"], "PASS")

    def test_difference_above_tolerance_fails(self) -> None:
        actual = self.expected.copy()
        actual.loc[0, "rate"] = 0.36
        result = self.compare(actual)
        self.assertEqual(result["status"], "FAIL")
        self.assertGreater(result["unmatched_groups_or_values"], 0)

    def test_missing_reporting_group_fails(self) -> None:
        actual = self.expected.copy()
        actual.loc[0, "month"] = "2026-02-01"
        result = self.compare(actual)
        self.assertEqual(result["status"], "FAIL")
        self.assertGreater(result["unmatched_groups_or_values"], 0)


if __name__ == "__main__":
    unittest.main()
