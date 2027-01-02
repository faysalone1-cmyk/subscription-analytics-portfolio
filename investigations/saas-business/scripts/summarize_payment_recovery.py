"""Reconcile saved BigQuery invoice, attempt, and cash aggregates."""
from decimal import Decimal
from pathlib import Path
import json
root = Path(__file__).resolve().parents[1]
data = json.loads((root/'results/05_payment_leakage_recovery.json').read_text())
D = lambda x: Decimal(str(x))
overall = next(x for x in data['segments'] if x['segment_type']=='overall')
count_fields = ['invoices','collected_invoices','first_success_invoices','initially_failed_invoices',
                'recovered_invoices','unpaid_invoices','invoices_without_attempt']
money_fields = ['billed_eur','collected_eur','refunded_eur','net_cash_eur','first_success_cash_eur',
                'initially_failed_eur','recovered_gross_eur','recovered_refunds_eur','unpaid_eur']
def equal(a,b):
    assert abs(D(a)-D(b)) < Decimal('0.00001'), (a,b)
for typ in ['channel','billing_interval','initial_failure_reason','invoice_status','issue_month']:
    group=[x for x in data['segments'] if x['segment_type']==typ]
    for key in count_fields+money_fields:
        equal(sum(D(x[key]) for x in group),overall[key])
for x in data['segments']:
    equal(D(x['billed_eur']),D(x['collected_eur'])+D(x['unpaid_eur']))
    equal(D(x['collected_eur'])-D(x['refunded_eur']),x['net_cash_eur'])
    equal(D(x['first_success_cash_eur'])+D(x['recovered_gross_eur']),x['collected_eur'])
    equal(D(x['collected_invoices'])+D(x['unpaid_invoices']),x['invoices'])
    equal(D(x['first_success_invoices'])+D(x['recovered_invoices']),x['collected_invoices'])
    if int(x['initially_failed_invoices']):
        equal(D(x['recovered_invoices'])/D(x['initially_failed_invoices']),x['recovery_rate_count'])
    if D(x['initially_failed_eur']):
        equal(D(x['recovered_gross_eur'])/D(x['initially_failed_eur']),x['recovery_rate_amount'])
retry=[x for x in data['attempt_performance'] if int(x['attempt_number'])>1]
equal(sum(D(x['successes']) for x in retry),overall['recovered_invoices'])
equal(sum(D(x['recovered_or_collected_eur']) for x in retry),overall['recovered_gross_eur'])
equal(sum(D(x['recovered_eur']) for x in data['recovery_timing']),overall['recovered_gross_eur'])
equal(sum(D(x['unpaid_eur']) for x in data['unpaid_attempt_coverage']),overall['unpaid_eur'])
coverage=data['coverage'];mature=[x for x in coverage if x['mature']=='true' and x['invoice_status']!='void']
for key in ['invoices','billed_eur','collected_eur','unpaid_eur']:
    equal(sum(D(x[key]) for x in mature),overall[key])
follow=json.loads((root/'results/05_unpaid_paid_start_followup.json').read_text())
prior=json.loads((root/'results/02_referral_paid_social_funnel.json').read_text())
for x in follow:
    baseline=next(p for p in prior if p['level']=='channel' and p['acquisition_channel']==x['acquisition_channel'])
    equal(D(baseline['paid_start_customers'])-D(baseline['paying_customers']),x['nonpaying_paid_start_customers'])
summary={'reconciliations':'passed','all_invoice_count':sum(int(x['invoices']) for x in coverage),
         'all_unpaid_eur':str(sum(D(x['unpaid_eur']) for x in coverage if x['invoice_status']!='void')),
         'mature_unpaid_eur':overall['unpaid_eur'],
         'immature_unpaid_eur':str(sum(D(x['unpaid_eur']) for x in coverage if x['mature']=='false' and x['invoice_status']!='void')),
         'recovered_net_after_refunds_eur':str(D(overall['recovered_gross_eur'])-D(overall['recovered_refunds_eur'])),
         'mature_unpaid_share_of_billed':str(D(overall['unpaid_eur'])/D(overall['billed_eur']))}
(root/'results/05_payment_validation.json').write_text(json.dumps(summary,indent=2)+'\n')
print(json.dumps(summary,indent=2))
