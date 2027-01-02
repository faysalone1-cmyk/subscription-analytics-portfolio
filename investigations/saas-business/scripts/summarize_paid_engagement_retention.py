"""Validate saved customer-cohort aggregates; standardize channel rates on common strata."""
import json
from pathlib import Path
root = Path(__file__).resolve().parents[1]
rows = json.loads((root / 'results/04_paid_engagement_retention.json').read_text())
counts = ['customers','day7_subscribed','day7_active','day90_subscribed','day90_active',
          'day90_payment_lapse_only','product_retained_customers','lesson_start_events',
          'lesson_completion_events','active_days_total','sessions_total','lesson_starters','lesson_completers']
for channel in {x['acquisition_channel'] for x in rows}:
    overall = next(x for x in rows if x['level']=='pooled' and x['feature']=='all_mature' and x['acquisition_channel']==channel)
    landmark = next(x for x in rows if x['level']=='pooled' and x['feature']=='landmark' and x['acquisition_channel']==channel)
    assert int(landmark['customers']) == int(overall['day7_subscribed'])
    for feature in ['lesson_starts','lesson_completions','active_days','sessions']:
        group=[x for x in rows if x['level']=='pooled' and x['feature']==feature and x['acquisition_channel']==channel]
        for col in counts:
            assert sum(int(x[col]) for x in group)==int(landmark[col]), (channel,feature,col)
for pooled in (x for x in rows if x['level']=='pooled'):
    group=[x for x in rows if x['level']=='month_plan' and x['feature']==pooled['feature'] and x['bucket']==pooled['bucket'] and x['acquisition_channel']==pooled['acquisition_channel']]
    for col in counts:
        assert sum(int(x[col]) for x in group)==int(pooled[col]), (pooled['feature'],col)
    assert int(pooled['day90_active'])+int(pooled['day90_payment_lapse_only'])==int(pooled['day90_subscribed'])
    for count,rate in [('day90_subscribed','subscription_retention_rate'),('day90_active','active_subscription_retention_rate'),('product_retained_customers','product_retention_rate')]:
        assert 0<=int(pooled[count])<=int(pooled['customers'])
        assert abs(float(pooled[rate])-int(pooled[count])/int(pooled['customers']))<1e-10
# April is only partially observed for first paid starts; standardize full Jan25-Mar26 months.
standardized={}
for feature in ['landmark','lesson_starts','lesson_completions','active_days']:
    strata={}
    for x in rows:
        if x['level']=='month_plan' and x['feature']==feature and x['acquisition_channel'] in ['referral','paid_social'] and x['paid_start_month']<'2026-04-01':
            strata.setdefault((x['paid_start_month'],x['plan_code'],x['bucket']),{})[x['acquisition_channel']]=x
    common={k:v for k,v in strata.items() if len(v)==2}
    den=sum(int(x['customers']) for v in common.values() for x in v.values())
    alln=sum(int(x['customers']) for v in strata.values() for x in v.values())
    output={'common_strata':len(common),'available_strata':len(strata),
            'common_support_customers':den,'available_customers':alln,
            'minimum_stratum_channel_size':min(int(x['customers']) for v in common.values() for x in v.values())}
    for rate in ['subscription_retention_rate','active_subscription_retention_rate','product_retention_rate']:
        output[rate]={ch:sum(sum(int(x['customers']) for x in v.values())/den*float(v[ch][rate]) for v in common.values()) for ch in ['referral','paid_social']}
    standardized[feature]=output
# Within-channel engagement association, matched to a common month/initial-plan mix.
within={}
for channel in ['referral','paid_social']:
    within[channel]={}
    for feature in ['lesson_starts','lesson_completions']:
        strata={}
        for x in rows:
            if x['level']=='month_plan' and x['feature']==feature and x['acquisition_channel']==channel and x['paid_start_month']<'2026-04-01':
                strata.setdefault((x['paid_start_month'],x['plan_code']),{})[x['bucket']]=x
        common={k:v for k,v in strata.items() if set(v)=={'0','1','2+'}}
        den=sum(int(x['customers']) for v in common.values() for x in v.values())
        output={'common_strata':len(common),'available_strata':len(strata),
                'common_support_customers':den,
                'available_customers':sum(int(x['customers']) for v in strata.values() for x in v.values()),
                'minimum_cell_size':min(int(x['customers']) for v in common.values() for x in v.values())}
        for rate in ['subscription_retention_rate','product_retention_rate']:
            output[rate]={b:sum(sum(int(x['customers']) for x in v.values())/den*float(v[b][rate]) for v in common.values()) for b in ['0','1','2+']}
        within[channel][feature]=output
summary={'output_reconciliations':'passed','standardization':standardized,
         'within_channel_engagement_standardization':within,
         'all_channel_mature_paid_customers':sum(int(x['customers']) for x in rows if x['level']=='pooled' and x['feature']=='all_mature'),
         'all_channel_product_retained':sum(int(x['product_retained_customers']) for x in rows if x['level']=='pooled' and x['feature']=='all_mature')}
(root/'results/04_paid_engagement_validation.json').write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=2))
