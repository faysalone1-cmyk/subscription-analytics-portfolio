"""Offline reproducibility checks. No cloud access or third-party packages required."""
from pathlib import Path
import subprocess
import sys
import json
root=Path(__file__).resolve().parents[1]
scripts=['summarize_acquisition_value.py','summarize_acquisition_funnel.py',
         'summarize_onboarding_engagement.py','summarize_paid_engagement_retention.py',
         'summarize_payment_recovery.py','summarize_customer_churn.py','summarize_customer_segments.py']
results=[]
for name in scripts:
    process=subprocess.run([sys.executable,str(root/'scripts'/name)],capture_output=True,text=True)
    if process.returncode:
        print(process.stderr,file=sys.stderr)
        raise SystemExit(f'FAILED: {name}')
    payload=json.loads(process.stdout)
    assert payload.get('reconciliations',payload.get('output_reconciliations'))=='passed', name
    results.append({'script':name,'status':'passed'})
    print(f'PASS {name}')
report={'mode':'offline saved-output reconciliation','status':'passed','scripts':results,
        'limitation':'Does not rerun SQL, refresh warehouse data, or validate live credentials.'}
(root/'results/offline_verification.json').write_text(json.dumps(report,indent=2)+'\n')
print('All 7 offline verification suites passed.')
