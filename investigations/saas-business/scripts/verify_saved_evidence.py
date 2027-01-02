"""Offline checks in a disposable copy; preserve published evidence bytes."""
from pathlib import Path
import subprocess
import sys
import json
import shutil
import tempfile
root=Path(__file__).resolve().parents[1]
scripts=['summarize_acquisition_value.py','summarize_acquisition_funnel.py',
         'summarize_onboarding_engagement.py','summarize_paid_engagement_retention.py',
         'summarize_payment_recovery.py','summarize_customer_churn.py','summarize_customer_segments.py']
results=[]
# Floating-point serialization can vary by Python version/platform. Recompute
# and check numerical tolerances without replacing versioned evidence artifacts.
with tempfile.TemporaryDirectory(prefix='skillspring-evidence-') as temporary:
    scratch=Path(temporary)/'saas-business'
    shutil.copytree(root,scratch,ignore=shutil.ignore_patterns('__pycache__','reruns'))
    for name in scripts:
        process=subprocess.run([sys.executable,str(scratch/'scripts'/name)],capture_output=True,text=True)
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
