"""Offline tests for Week 6 ITT estimation and power calculations."""

from __future__ import annotations

import unittest

import pandas as pd

from scripts.analyze_week6_experiment import (
    compare_binary_outcome,
    minimum_detectable_effect,
    required_n_per_arm,
    summarize,
    two_sided_power,
)


class Week6ExperimentAnalysisTests(unittest.TestCase):
    def test_binary_outcome_uses_assigned_population_denominators(self) -> None:
        frame = pd.DataFrame(
            {"variant": ["control"] * 100 + ["treatment"] * 100,
             "outcome": [True] * 40 + [False] * 60 + [True] * 50 + [False] * 50}
        )
        result = compare_binary_outcome("outcome", frame)
        self.assertEqual(result["control"]["assigned_customers"], 100)
        self.assertEqual(result["treatment"]["assigned_customers"], 100)
        self.assertAlmostEqual(result["risk_difference_treatment_minus_control"], 0.10)

    def test_power_and_mde_are_monotonic_with_sample_size(self) -> None:
        small = two_sided_power(0.4, 0.45, 500, 500)
        large = two_sided_power(0.4, 0.45, 5000, 5000)
        self.assertLess(small, large)
        mde_small = minimum_detectable_effect(0.4, 500, 500)
        mde_large = minimum_detectable_effect(0.4, 5000, 5000)
        self.assertGreater(mde_small, mde_large)

    def test_required_sample_size_achieves_target_power(self) -> None:
        n = required_n_per_arm(0.4, 0.05)
        self.assertGreaterEqual(two_sided_power(0.4, 0.45, n, n), 0.80)
        self.assertLess(two_sided_power(0.4, 0.45, n - 1, n - 1), 0.80)

    def test_summary_rejects_non_unique_customer_grain(self) -> None:
        frame = pd.DataFrame(
            {"customer_id": ["c1", "c1"], "experiment_id": ["exp"] * 2,
             "variant": ["control", "treatment"], "assigned_at": ["2026-01-01"] * 2,
             "onboarding_completed_7d": [False, True], "paid_start_28d": [False, False],
             "refund_90d": [False, False]}
        )
        with self.assertRaisesRegex(ValueError, "one row per customer"):
            summarize(frame)


if __name__ == "__main__":
    unittest.main()
