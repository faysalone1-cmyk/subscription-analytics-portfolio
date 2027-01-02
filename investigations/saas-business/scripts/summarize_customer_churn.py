"""Reconcile saved customer-month churn and compute descriptive channel sensitivity."""
from pathlib import Path
from decimal import Decimal
from collections import defaultdict
import json
root=Path(__file__).resolve().parents[1]
d=json.loads((root/'results/06_customer_churn.json').read_text())
v=json.loads((root/'results/06_governed_validation.json').read_text())
D=lambda x:Decimal(str(x))
def close(a,b,tol='0.00001'):
    assert abs(D(a)-D(b))<D(tol),(a,b)
o=next(x for x in d['segments'] if x['segment_type']=='overall')
keys=['opening_customer_months','active_retained','canceled_customer_months','payment_lapse_customer_months',
      'requested_cancellation_losses','payment_failure_cancellation_losses','other_or_mixed_cancellation_losses',
      'opening_mrr_eur','canceled_customer_opening_mrr_eur','payment_lapse_opening_mrr_eur']
for typ in ['channel','tenure','opening_plan','billing_interval','renewal_due_proxy','plan_renewal','reporting_month']:
    group=[x for x in d['segments'] if x['segment_type']==typ]
    for key in keys:close(sum(D(x[key]) for x in group),o[key])
for x in d['segments']:
    close(D(x['active_retained'])+D(x['canceled_customer_months'])+D(x['payment_lapse_customer_months']),x['opening_customer_months'])
    close(D(x['requested_cancellation_losses'])+D(x['payment_failure_cancellation_losses'])+D(x['other_or_mixed_cancellation_losses']),x['canceled_customer_months'])
    for count,rate in [('canceled_customer_months','cancellation_churn_rate'),('payment_lapse_customer_months','payment_lapse_rate')]:
        close(D(x[count])/D(x['opening_customer_months']),x[rate])
months=[x for x in d['segments'] if x['segment_type']=='reporting_month']
assert len(months)==len(v['governed_months'])==17
for m in months:
    governed=next(x for x in v['governed_months'] if x['reporting_month']==m['segment'])
    for actual,expected in [('opening_customer_months','observed_opening_customer_count'),('payment_lapse_customer_months','payment_lapse_customer_count'),('canceled_customer_months','canceled_logo_loss_candidate_count'),('opening_mrr_eur','observed_opening_mrr_eur'),('grr','grr_active_mrr'),('nrr','nrr_active_mrr')]:
        close(m[actual],governed[expected])
    assert int(governed['missing_ending_snapshot_count'])==int(governed['other_zero_active_status_count'])==0
close(sum(D(x['cancellation_losses']) for x in d['reasons']),o['canceled_customer_months'])
close(sum(D(x['lost_opening_mrr_eur']) for x in d['reasons']),o['canceled_customer_opening_mrr_eur'])
# Aggregate detailed strata separately to check primary counts and tenure/billing mix.
strata=d['strata'];t=defaultdict(lambda:defaultdict(int))
for x in strata:
    key=(x['tenure_bucket'],x['opening_billing_interval'],x['renewal_due_proxy'])
    for count in ['opening_customer_months','canceled_customer_months','payment_lapse_customer_months','requested_cancellation_losses','payment_failure_cancellation_losses']:t[key][count]+=int(x[count])
for count in ['opening_customer_months','canceled_customer_months','payment_lapse_customer_months','requested_cancellation_losses','payment_failure_cancellation_losses']:
    close(sum(int(x[count]) for x in strata),o[count])
# Common reporting-month/tenure/billing/renewal weights across all six channels.
g={}
for x in strata:
    key=(x['reporting_month'],x['tenure_bucket'],x['opening_billing_interval'],x['renewal_due_proxy'])
    g.setdefault(key,{})[x['acquisition_channel']]=x
common={k:v for k,v in g.items() if len(v)==6}
den=sum(int(x['opening_customer_months']) for v in common.values() for x in v.values())
chans=sorted({x['acquisition_channel'] for x in strata})
adjusted={ch:sum(sum(int(x['opening_customer_months']) for x in v.values())/den*int(v[ch]['canceled_customer_months'])/int(v[ch]['opening_customer_months']) for v in common.values()) for ch in chans}
summary={'reconciliations':'passed','governed_months_reconciled':17,
         'independently_reconstructed_snapshot_rows':v['independently_reconstructed_snapshot_rows'],
         'tenure_billing_renewal':[dict(tenure_bucket=k[0],billing_interval=k[1],renewal_due_proxy=k[2],**counts) for k,counts in sorted(t.items())],
         'channel_standardization':{'common_strata':len(common),'available_strata':len(g),'covered_customer_months':den,'total_customer_months':int(o['opening_customer_months']),
          'minimum_channel_cell_size':min(int(x['opening_customer_months']) for v in common.values() for x in v.values()),'cancellation_churn_rates':adjusted}}
(root/'results/06_churn_reconciliation.json').write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=2))
