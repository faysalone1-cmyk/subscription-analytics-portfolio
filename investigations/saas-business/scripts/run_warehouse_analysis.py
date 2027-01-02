"""Optional authenticated BigQuery reruns; preserve original checked-in evidence."""
from pathlib import Path
import argparse
import datetime
import hashlib
import json
import re
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[1]
ANALYSES={
 'schema':('00_schema_readiness.sql','rows'),
 'acquisition_value':('01_customer_value_90d.sql','rows'),
 'acquisition_readiness':('01_customer_value_readiness.sql','rows'),
 'acquisition_funnel':('02_referral_paid_social_funnel.sql','rows'),
 'onboarding':('03_onboarding_engagement.sql','rows'),
 'paid_engagement':('04_paid_engagement_retention.sql','rows'),
 'payments':('05_payment_leakage_recovery.sql','object'),
 'nonpayer_followup':('05_unpaid_paid_start_followup.sql','rows'),
 'churn':('06_customer_churn.sql','object'),
 'churn_validation':('06_churn_validation.sql','object'),
 'segments':('07_customer_segments.sql','object'),
 'segment_validation':('07_segment_mart_validation.sql','object'),
}

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--list',action='store_true')
    parser.add_argument('--analysis',choices=sorted(ANALYSES))
    parser.add_argument('--project',default='skillspring-analytics')
    parser.add_argument('--maximum-bytes-billed',type=int,default=2000000000)
    args=parser.parse_args()
    if args.list:
        print('\n'.join(sorted(ANALYSES)))
        return
    if not args.analysis:
        parser.error('--analysis is required unless --list is used')
    if not re.fullmatch(r'[a-z][a-z0-9-]{4,61}[a-z0-9]',args.project):
        parser.error('Use a valid Google Cloud project ID')
    if args.maximum_bytes_billed<=0:
        parser.error('--maximum-bytes-billed must be positive')
    filename,shape=ANALYSES[args.analysis]
    sql=(ROOT/'sql'/filename).read_text().replace('skillspring-analytics',args.project)
    command=['bq',f'--project_id={args.project}','--location=EU','--format=json','query',
             '--use_legacy_sql=false',f'--maximum_bytes_billed={args.maximum_bytes_billed}','--max_rows=20000']
    process=subprocess.run(command,input=sql,text=True,capture_output=True)
    if process.returncode:
        print(process.stderr or process.stdout,file=sys.stderr)
        raise SystemExit(process.returncode)
    raw=json.loads(process.stdout)
    if isinstance(raw,list) and all(isinstance(x,dict) for x in raw):
        rows=raw
    elif isinstance(raw,list):
        arrays=[x for x in raw if isinstance(x,list)]
        if not arrays:
            raise ValueError('No final result array found; inspect BigQuery CLI output')
        rows=arrays[-1]
    else:
        raise ValueError('Unexpected BigQuery JSON shape')
    if shape=='object':
        if len(rows)!=1:
            raise ValueError('Expected exactly one aggregate result row')
        result=rows[0]
    else:
        result=rows
    stamp=datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    directory=ROOT/'results'/'reruns'
    directory.mkdir(exist_ok=True)
    output=directory/f'{args.analysis}-{stamp}.json'
    output.write_text(json.dumps(result,indent=2)+'\n')
    metadata={'analysis':args.analysis,'utc_execution_recorded_at':stamp,'project':args.project,
              'sql_file':filename,'submitted_sql_sha256':hashlib.sha256(sql.encode()).hexdigest(),
              'sql_assertions_reported_passed':sum(x=='Assertion successful' for x in raw if isinstance(x,str)),
              'result_rows':len(rows),'note':'New rerun output; original investigation evidence was not overwritten.'}
    output.with_suffix('.metadata.json').write_text(json.dumps(metadata,indent=2)+'\n')
    print(f'Saved rerun: {output}')

if __name__=='__main__':
    main()
