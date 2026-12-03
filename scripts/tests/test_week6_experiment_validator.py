"""Unit tests for experiment assignment diagnostics."""

from __future__ import annotations

import unittest

import pandas as pd

from scripts.validate_week6_experiment import audit_assignments, categorical_balance, sample_ratio_diagnostic


class ExperimentDiagnosticsTests(unittest.TestCase):
    def test_sample_ratio_balanced(self) -> None:
        result = sample_ratio_diagnostic({"control": 500, "treatment": 500})
        self.assertEqual(result["status"], "PASS")
        self.assertEqual(result["p_value"], 1.0)

    def test_sample_ratio_detects_extreme_imbalance(self) -> None:
        result = sample_ratio_diagnostic({"control": 800, "treatment": 200})
        self.assertEqual(result["status"], "ALERT")

    def test_categorical_balance_uses_largest_level_smd(self) -> None:
        frame = pd.DataFrame(
            {"variant": ["control"] * 100 + ["treatment"] * 100,
             "channel": ["a"] * 50 + ["b"] * 50 + ["a"] * 50 + ["b"] * 50}
        )
        result = categorical_balance(frame, "channel")
        self.assertEqual(result["status"], "PASS")
        self.assertAlmostEqual(result["max_abs_smd"], 0.0)

    def test_audit_flags_duplicate_and_pre_assignment_exposure(self) -> None:
        frame = pd.DataFrame(
            {
                "customer_id": ["c1", "c1"],
                "experiment_id": ["onboarding_checklist_v1"] * 2,
                "variant": ["control", "treatment"],
                "assigned_at": ["2026-01-01T00:00:00Z"] * 2,
                "first_exposed_at": ["2025-12-31T23:59:00Z", None],
                "signup_at": ["2026-01-01T00:00:00Z"] * 2,
                "acquisition_channel": ["organic", "organic"],
                "country_code": ["FI", "FI"],
                "device_type": ["web", "web"],
                "learning_goal": ["career", "career"],
            }
        )
        result = audit_assignments(frame)
        self.assertEqual(result["integrity"]["duplicate_customer_experiment_rows"], 2)
        self.assertEqual(result["integrity"]["exposures_before_assignment"], 1)
        self.assertEqual(result["interpretation"]["assignment_integrity"], "FAIL")


if __name__ == "__main__":
    unittest.main()
