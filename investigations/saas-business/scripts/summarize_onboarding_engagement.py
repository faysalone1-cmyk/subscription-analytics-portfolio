"""Validate saved BigQuery output and reproduce descriptive standardization."""
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
rows = json.loads((root / 'results/03_onboarding_engagement.json').read_text())
prior = json.loads((root / 'results/02_referral_paid_social_funnel.json').read_text())
counts = ['trial_customers', 'converted_customers', 'early_converted',
          'onboarding_starters', 'onboarding_completers', 'lesson_starters',
          'lesson_completers', 'lesson_start_events', 'lesson_completion_events',
          'active_day_total', 'session_total']
for channel in ['referral', 'paid_social']:
    overall = next(x for x in rows if x['level'] == 'pooled' and x['feature'] == 'overall'
                   and x['acquisition_channel'] == channel)
    baseline = next(x for x in prior if x['level'] == 'channel' and x['acquisition_channel'] == channel)
    assert overall['trial_customers'] == baseline['mature_first_trials']
    assert overall['converted_customers'] == baseline['converted_first_trials_14d']
    landmark = next(x for x in rows if x['level'] == 'pooled' and x['feature'] == 'landmark'
                    and x['acquisition_channel'] == channel)
    assert int(landmark['trial_customers']) + int(overall['early_converted']) == int(overall['trial_customers'])
    for feature in ['onboarding', 'lesson_starts', 'lesson_completions', 'active_days']:
        group = [x for x in rows if x['level'] == 'pooled' and x['feature'] == feature
                 and x['acquisition_channel'] == channel]
        for col in counts:
            assert sum(int(x[col]) for x in group) == int(landmark[col]), (feature, col)
for pooled in (x for x in rows if x['level'] == 'pooled'):
    group = [x for x in rows if x['level'] == 'month_plan' and x['feature'] == pooled['feature']
             and x['bucket'] == pooled['bucket'] and x['acquisition_channel'] == pooled['acquisition_channel']]
    for col in counts:
        assert sum(int(x[col]) for x in group) == int(pooled[col]), col
    assert int(pooled['converted_customers']) <= int(pooled['trial_customers'])
    assert abs(float(pooled['conversion_rate']) - int(pooled['converted_customers']) / int(pooled['trial_customers'])) < 1e-10
strata = {}
for x in rows:
    if x['level'] == 'month_plan' and x['feature'] == 'onboarding' and x['signup_month'] < '2026-04-01':
        strata.setdefault((x['signup_month'], x['plan_code'], x['bucket']), {})[x['acquisition_channel']] = x
assert len(strata) == 120 and all(len(v) == 2 for v in strata.values())
denominator = sum(int(x['trial_customers']) for v in strata.values() for x in v.values())
standardized = {
    ch: sum(sum(int(x['trial_customers']) for x in v.values()) / denominator * float(v[ch]['conversion_rate'])
            for v in strata.values())
    for ch in ['referral', 'paid_social']
}
summary = {'output_reconciliations': 'passed', 'standardization_strata': len(strata),
           'standardized_conversion': standardized,
           'minimum_channel_stratum_size': min(int(x['trial_customers']) for v in strata.values() for x in v.values())}
(root / 'results/03_engagement_reconciliation.json').write_text(json.dumps(summary, indent=2) + '\n')
print(json.dumps(summary, indent=2))
