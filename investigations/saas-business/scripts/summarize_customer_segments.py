"""Reconcile metric-native segment counts and compute descriptive mix sensitivity."""
from pathlib import Path
import json
from collections import defaultdict
root=Path(__file__).resolve().parents[1]
d=json.loads((root/'results/07_customer_segments.json').read_text())
governed=json.loads((root/'results/07_segment_mart_validation.json').read_text())
summary=d['summary'];strata=d['strata']
counts=['eligible','outcome_count','excluded_immature','active_subscription_count','payment_lapse_only_count']
metrics=sorted({x['metric'] for x in summary})
for metric in metrics:
    overall=next(x for x in summary if x['metric']==metric and x['segment_type']=='overall')
    for typ in ['country','learning_goal','device','plan']:
        group=[x for x in summary if x['metric']==metric and x['segment_type']==typ]
        for col in counts:assert sum(int(x[col]) for x in group)==int(overall[col]),(metric,typ,col)
        for x in group:
            detail=[s for s in strata if s['metric']==metric and s['segment_type']==typ and s['segment']==x['segment']]
            for col in ['eligible','outcome_count']:assert sum(int(s[col]) for s in detail)==int(x[col])
for x in summary:
    assert 0<=int(x['outcome_count'])<=int(x['eligible'])
    assert abs(float(x['rate'])-int(x['outcome_count'])/int(x['eligible']))<1e-10
    if x['metric']=='subscription_retention_90d':
        assert int(x['active_subscription_count'])+int(x['payment_lapse_only_count'])==int(x['outcome_count'])
for actual_name,governed_name,numerator in [('conversion_controls','conversion','converted'),('product_controls','product','retained')]:
    actual={(x['cohort_month'],x['acquisition_channel']):x for x in d[actual_name]}
    expected={(x['cohort_month'],x['acquisition_channel']):x for x in governed[governed_name]}
    assert actual.keys()==expected.keys()
    for k in actual:
        for col in ['eligible',numerator]:assert int(actual[k][col])==int(expected[k][col]),(k,col)
# Subscription point-in-time totals also match the prior independently executed analysis.
prior=json.loads((root/'results/04_paid_engagement_retention.json').read_text())
for col,sourcecol in [('eligible','customers'),('outcome_count','day90_subscribed'),('active_subscription_count','day90_active'),('payment_lapse_only_count','day90_payment_lapse_only')]:
    overall=next(x for x in summary if x['metric']=='subscription_retention_90d' and x['segment_type']=='overall')
    assert int(overall[col])==sum(int(x[sourcecol]) for x in prior if x['feature']=='all_mature' and x['level']=='pooled')
# Complete calendar cohorts only; pooled reporting above retains every individually mature entity.
standardized=[]
for metric in metrics:
    cutoff='2026-06-01' if metric=='conversion_14d' else '2026-04-01'
    for typ in ['country','learning_goal','device','plan']:
        # Plan comparisons within billing interval; annual/monthly lack cross-interval support.
        scopes=['month','year'] if typ=='plan' else ['all']
        for scope in scopes:
            selected=[x for x in strata if x['metric']==metric and x['segment_type']==typ and x['cohort_month']<cutoff and (scope=='all' or x['billing_interval']==scope)]
            target={x['segment'] for x in selected};g={}
            for x in selected:
                key=(x['cohort_month'],x['acquisition_channel'],x['billing_interval'])
                g.setdefault(key,{})[x['segment']]=x
            common={k:v for k,v in g.items() if set(v)==target}
            den=sum(int(x['eligible']) for v in common.values() for x in v.values())
            assert den>0
            estimates={segment:sum(sum(int(x['eligible']) for x in v.values())/den*int(v[segment]['outcome_count'])/int(v[segment]['eligible']) for v in common.values()) for segment in sorted(target)}
            standardized.append({'metric':metric,'segment_type':typ,'scope':scope,'available_strata':len(g),'common_strata':len(common),
              'available_entities':sum(int(x['eligible']) for x in selected),'common_support_entities':den,
              'minimum_cell_size':min(int(x['eligible']) for v in common.values() for x in v.values()),'rates':estimates})
result={'reconciliations':'passed','governed_conversion_cells':len(governed['conversion']),
 'governed_product_cells':len(governed['product']),'standardized':standardized}
(root/'results/07_segment_reconciliation.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
