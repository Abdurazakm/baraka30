"""Generate the allowlist from the exact tracked revision used for mobile downloads."""
import hashlib
import json
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REVISION = "c2dccdadfda464294d95617ece4340fba6bb5cb8"
groups = {
    'Mushaf pages': sorted(ROOT.glob('assets/madani/*.png'), key=lambda p: int(p.stem)),
    'Hadith': [ROOT / f'assets/data/{name}.json' for name in ('bukhari', 'muslim', 'nawawi40', 'riyad_assalihin')],
    'Adhkar audio': sorted(ROOT.glob('assets/audio/adhkar/*.mp3')),
    'Azan recordings': sorted(ROOT.glob('android/app/src/main/res/raw/azan_*.mp3')),
    'Word by word': [ROOT / 'assets/data/word_study.txt'],
    'Translations': [p for p in sorted(ROOT.glob('third_party/quran_flutter/assets/translations/*.txt'))
                     if p.stem not in ('english', 'amharic')],
}
blobs = {line.split('\t')[1]: line.split()[2] for line in subprocess.check_output(
    ['git', 'ls-tree', '-r', REVISION], cwd=ROOT, text=True).splitlines() if '\t' in line}
out = {}
for name, paths in groups.items():
    assert paths
    for p in paths:
        key = p.relative_to(ROOT).as_posix()
        b = p.read_bytes()
        if hashlib.sha1(b'blob %d\0' % len(b) + b).hexdigest() != blobs[key]:
            raise ValueError(key)
        out[key.replace('third_party/', 'packages/')] = [name, len(b), hashlib.sha256(b).hexdigest()]
    print(name, len(paths), sum(p.stat().st_size for p in paths))
(ROOT / 'assets/data/downloads.json').write_text(json.dumps(
    dict(revision=REVISION, files=out), separators=(',', ':')) + '\n', encoding='utf8', newline='\n')
