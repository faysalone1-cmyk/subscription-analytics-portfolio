"""Verify investigation manifest, source syntax, JSON readability and local links."""
from pathlib import Path
import ast
import hashlib
import json
import re
root=Path(__file__).resolve().parents[1]
repo=root.parents[1]
manifest=json.loads((root/'RELEASE_MANIFEST.json').read_text())
for entry in manifest['files']:
    path=(repo/entry['path']).resolve()
    assert path.is_relative_to(root), f'Out-of-scope manifest entry: {entry["path"]}'
    assert path.stat().st_size==entry['bytes'],f'Size mismatch: {entry["path"]}'
    assert hashlib.sha256(path.read_bytes()).hexdigest()==entry['sha256'],f'Hash mismatch: {entry["path"]}'
for path in (root/'scripts').glob('*.py'):
    ast.parse(path.read_text(),filename=str(path))
for path in (root/'results').glob('*.json'):
    json.loads(path.read_text())
link_count=0
for path in root.glob('*.md'):
    for link in re.findall(r'\[[^\]]*\]\(([^)]+)\)',path.read_text()):
        if link.startswith(('https://','http://','mailto:','#')):
            continue
        target=link.split('#',1)[0].strip('<>')
        assert (path.parent/target).exists(),f'Broken link: {path.name}: {target}'
        link_count+=1
print(f'PASS release manifest ({len(manifest["files"])} files), syntax, JSON and {link_count} local links')
