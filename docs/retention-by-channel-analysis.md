# 90-Day Retention by Acquisition Channel

Analysis date: 2026-12-03
Source: `mart_customer_retention_90d`
Reporting period: January 2025–April 2026 first paid-start cohorts

## Decision question

Does 90-day product retention vary enough by acquisition channel to justify
changing channel investment?

## Finding

Across 20,988 eligible customers in 16 monthly cohorts, 17,292 were retained,
for an overall customer-weighted rate of 82.39%. Affiliate had the highest
observed rate at 83.14% (1,682 / 2,023), while referral was lowest at 81.70%
(2,706 / 3,312). The spread is 1.44 percentage points. All six channels were
represented in all 16 monthly cohorts.

| Acquisition channel | Retained / eligible | Weighted rate | Monthly cohort rate range | Eligible customers per cohort month |
| --- | ---: | ---: | ---: | ---: |
| Referral | 2,706 / 3,312 | 81.70% | 60.00%–86.18% | 10–257 |
| Paid search | 3,649 / 4,442 | 82.15% | 79.27%–86.18% | 6–335 |
| Organic search | 4,344 / 5,275 | 82.35% | 75.00%–87.12% | 12–396 |
| Direct | 2,073 / 2,513 | 82.49% | 76.73%–100.00% | 2–190 |
| Paid social | 2,838 / 3,423 | 82.91% | 77.55%–100.00% | 7–269 |
| Affiliate | 1,682 / 2,023 | 83.14% | 75.78%–87.88% | 7–166 |

The chart uses the eligible customer count as the denominator for each channel.
It shows each channel's total retained customers divided by total eligible
customers, not the unweighted average of monthly percentages. The vertical axis
starts at 80% to make the narrow spread readable; this makes the visual
difference appear larger than it would on a zero-based axis.

Monthly channel rates vary much more than the overall channel-weighted gap.
Some cohort-channel cells contain as few as two eligible customers, so rates
such as 100% are unstable. April 2026 is only a partial mature cohort: 44
customers have completed the observation window, while later paid starts are
excluded until they mature. Each included customer still has a full 90-day
window.

![Customer-weighted 90-day retention by acquisition channel](assets/week5-retention-by-channel.svg)

## Recommendation

Do not reallocate acquisition spend based on this 1.44-point descriptive gap.
The result is small, comes from deterministic synthetic data, and does not
adjust for cohort month, plan mix, customer profile, or other confounders. The
monthly cohort ranges and small cell sizes reinforce this caution. Use the
pattern to form a hypothesis for a controlled onboarding or early engagement
experiment, not as evidence that acquisition channel causes retention.

## Reproduce

With BigQuery Application Default Credentials configured, run:

```bash
GOOGLE_CLOUD_PROJECT=skillspring-analytics \
  ./.venv/bin/python scripts/analyze_retention_by_channel.py
```

The script recomputes rates from retained and eligible customer counts,
reconciles them to the mart rates within `1e-8`, calculates channel-weighted
rates and within-channel monthly ranges, and writes the dependency-free SVG
chart. It reads the existing mart only and creates no warehouse objects. The
reported result is also printed as JSON.

## Limitations

The mart follows the approved 90-day retention definition: first paid start per
customer, a complete 90-day observation window, and at least one lesson start
or completion strictly after day 60 through day 90. Channel differences are
descriptive associations. No confidence interval or causal effect is claimed;
the dataset is deterministic and synthetic.
