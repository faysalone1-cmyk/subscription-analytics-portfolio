"""Refresh review hashes after intentional investigation changes; inspect the diff."""
from pathlib import Path
import hashlib
import json
root=Path(__file__).resolve().parents[1]
repo=root.parents[1]
files=sorted(p for p in root.rglob('*') if p.is_file() and p.name!='RELEASE_MANIFEST.json'
             and '__pycache__' not in p.parts and 'reruns' not in p.parts)
manifest={'scope':'investigations/saas-business',
          'note':'Hashes cover this folder except this manifest. Root README, CI and generated-evidence attributes are reviewed in Git separately.',
          'files':[{'path':p.relative_to(repo).as_posix(),'bytes':p.stat().st_size,
                    'sha256':hashlib.sha256(p.read_bytes()).hexdigest()} for p in files]}
(root/'RELEASE_MANIFEST.json').write_text(json.dumps(manifest,indent=2)+'\n')
print(f'Refreshed manifest for {len(files)} files; inspect the changed-file diff before accepting.')
