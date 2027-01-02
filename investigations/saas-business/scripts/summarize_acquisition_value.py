"""Reconcile customer-value outputs and reproduce cohort-month standardization."""
from pathlib import Path
from decimal import Decimal
import json
root=Path(__file__).resolve().parents[1]
rows=json.loads((root/'results/01_customer_value_90d.json').read_text())
overall=next(x for x in rows if x['level']=='overall')
for level in ['channel','month','month_channel']:
    group=[x for x in rows if x['level']==level]
    for key in ['acquired_customers','paying_customers','zero_collection_customers','negative_value_customers','gross_collected_eur','refunds_eur','net_collected_eur']:
        assert abs(sum(Decimal(x[key]) for x in group)-Decimal(overall[key]))<Decimal('0.00001'),(level,key)
for x in rows:
    assert abs(Decimal(x['gross_collected_eur'])-Decimal(x['refunds_eur'])-Decimal(x['net_collected_eur']))<Decimal('0.00001')
    assert int(x['paying_customers'])+int(x['zero_collection_customers'])==int(x['acquired_customers'])
    assert abs(float(x['net_value_per_customer_eur'])-float(x['net_collected_eur'])/int(x['acquired_customers']))<1e-8
assert int(overall['all_customers'])==int(overall['acquired_customers'])+int(overall['excluded_immature_customers'])
months=[x for x in rows if x['level']=='month' and x['signup_month']<'2026-04-01']
cells=[x for x in rows if x['level']=='month_channel' and x['signup_month']<'2026-04-01']
n=sum(int(x['acquired_customers']) for x in months)
weights={x['signup_month']:int(x['acquired_customers'])/n for x in months}
channels=sorted({x['acquisition_channel'] for x in cells})
for ch in channels:
    assert {x['signup_month'] for x in cells if x['acquisition_channel']==ch}==set(weights)
std={ch:sum(weights[x['signup_month']]*float(x['net_value_per_customer_eur']) for x in cells if x['acquisition_channel']==ch) for ch in channels}
result={'reconciliations':'passed','full_calendar_cohort_customers':n,'full_calendar_cohort_months':len(months),
        'month_standardized_net_value_eur':std}
(root/'results/01_customer_value_reconciliation.json').write_text(json.dumps(result,indent=2)+'\n')
print(json.dumps(result,indent=2))
