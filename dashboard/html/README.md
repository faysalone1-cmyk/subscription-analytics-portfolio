# SkillSpring HTML dashboard

A responsive, three-page HTML companion for the Week 7 subscription analytics
report. It reads a reviewed aggregate snapshot from `dashboard_data.js`; it does
not connect to BigQuery in the browser and does not include customer-level rows.

## Open it

For a portable portfolio copy, open `skillspring-dashboard.html`. It includes
the aggregate data and works without a server or external dependencies. After
changing the source page or refreshing the snapshot, regenerate it with
`python dashboard/html/build_standalone.py` from the repository root.

Open `index.html` in a modern browser. Keep `dashboard_data.js` beside it. No
package installation, build step, or external JavaScript dependency is needed.

## Interactions

- Use the three sidebar tabs to switch between Executive Overview, Conversion
  & Payments, and Activation & Retention.
- Use Reset filters to restore the initial selections.
- Filter the overview by snapshot month. Click an MRR chart point to select its
  month and update the bridge together; select a bridge movement for its
  explanation.
- Independently filter trial-start month/channel and invoice-issue
  month/channel. The rates recalculate from summed numerator and denominator
  counts, with cohort counts shown alongside rates.
- Independently filter activation month/platform, paid-start month/channel,
  and revenue-retention reporting month.
- Use the `i` buttons or Metric Guide for metric definitions, grains,
  denominators, and maturity rules.
- Keyboard navigation is available for tabs, chart points, bridge buttons,
  filters, and dialogs. Motion respects the operating system's reduced-motion
  preference.

Filter scopes are intentionally separate because the marts have different
reporting grains and cohort periods. A channel or month selected for trial
conversion does not silently change invoice, activation, or retention metrics.
Rates are pooled as summed numerator divided by summed eligible denominator;
cohort percentages are never averaged. Small cohorts remain paired with their
counts, and descriptive channel differences are not causal findings.

## Data refresh

`dashboard_data.js` is the generated, aggregate-only snapshot for the governed
marts in project `skillspring-analytics`, dataset `skillspring_analytics`, with
a reporting cutoff of 30 June 2026. It contains monthly and segmented aggregate
rows only. The export script validates expected coverage (18 MRR months, 108
trial cohorts, 108 payment cohorts, 54 activation cohorts, 96 retention cohorts,
and 17 revenue-retention months) before replacing the snapshot.

To refresh from an authenticated Google Cloud environment with BigQuery client
libraries installed, run:

```sh
python dashboard/html/export_dashboard_data.py
```

The script uses Application Default Credentials, the EU BigQuery location, and
a 100 MB maximum billed-bytes ceiling per query. Do not commit credentials or
local authentication files. Review the refreshed snapshot and cutoff before
publishing it.

These are portfolio examples on deterministic generated data, not live
commercial results. MRR and ARR are operational run-rate measures, not cash
collected or recognized revenue. ARR is month-end MRR × 12. The snapshot does
not replace the saved Data Studio report or alter its page structure.
