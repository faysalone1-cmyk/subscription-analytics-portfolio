"""Reconcile funnel partitions and reproduce descriptive mix/decomposition checks."""
from pathlib import Path
from decimal import Decimal
import itertools
import math
import json
root=Path(__file__).resolve().parents[1]
rows=json.loads((root/'results/02_referral_paid_social_funnel.json').read_text())
prior=json.loads((root/'results/01_customer_value_90d.json').read_text())
channels={x['acquisition_channel']:x for x in rows if x['level']=='channel'}
for ch,c in channels.items():
    baseline=next(x for x in prior if x['level']=='channel' and x['acquisition_channel']==ch)
    for col in ['acquired_customers','paying_customers']:assert c[col]==baseline[col]
    assert Decimal(c['net_cash_eur'])==Decimal(baseline['net_collected_eur'])
    for level in ['plan','plan_version','month','month_plan']:
        group=[x for x in rows if x['level']==level and x['acquisition_channel']==ch]
        for col in ['acquired_customers','trial_customers','paid_start_customers','paying_customers','mature_first_trials','converted_first_trials_14d','immature_first_trials']:
            assert sum(int(x[col]) for x in group)==int(c[col])
        assert abs(sum(Decimal(x['net_cash_eur']) for x in group)-Decimal(c['net_cash_eur']))<Decimal('0.00001')
    assert int(c['acquired_customers'])>=int(c['trial_customers'])>=int(c['paid_start_customers'])>=int(c['paying_customers'])
    assert abs(math.prod(float(c[k]) for k in ['trial_entry_rate','paid_start_per_trial_customer','collection_per_paid_start_customer'])-float(c['payer_rate']))<1e-10
strata={}
for x in rows:
    if x['level']=='month_plan' and x['signup_month']<'2026-04-01' and x['initial_plan']!='[no trial]':
        strata.setdefault((x['signup_month'],x['initial_plan']),{})[x['acquisition_channel']]=x
assert len(strata)==60 and all(len(v)==2 for v in strata.values())
den=sum(int(x['mature_first_trials']) for v in strata.values() for x in v.values())
std={ch:sum(sum(int(x['mature_first_trials']) for x in v.values())/den*float(v[ch]['first_trial_conversion_rate_14d']) for v in strata.values()) for ch in channels}
keys=['trial_entry_rate','paid_start_per_trial_customer','collection_per_paid_start_customer']
a=[float(channels['paid_social'][k]) for k in keys];b=[float(channels['referral'][k]) for k in keys];parts=[0.,0.,0.]
for perm in itertools.permutations(range(3)):
    values=a.copy()
    for k in perm:
        before=math.prod(values);values[k]=b[k];parts[k]+=(math.prod(values)-before)/6
assert abs(sum(parts)-(math.prod(b)-math.prod(a)))<1e-10
saved=json.loads((root/'results/02_funnel_validation.json').read_text())
for ch,rate in std.items():assert abs(rate-saved['standardized_conversion_14d'][ch])<1e-10
for k,rate in zip(['trial_entry','paid_start_per_trial','collection_per_paid_start'],parts):
    assert abs(100*rate-saved['descriptive_gap_decomposition_pp'][k])<1e-10
result={'reconciliations':'passed','standardized_conversion_14d':std,
        'descriptive_gap_decomposition_pp':dict(zip(keys,[100*x for x in parts]))}
(root/'results/02_funnel_reconciliation.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
