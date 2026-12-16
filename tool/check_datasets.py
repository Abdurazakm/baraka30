"""Check the locked package's text file structure, independently of the Dart parser."""
import json
from xml.etree import ElementTree
from check_origins import CACHE, OUT, fetch, packages, sha

metadata = 'https://tanzil.net/res/text/metadata/quran-data.xml'


def keys(data):
    rows = data.decode('utf-8').split('\n')
    ids, problems = [], []
    for line, row in enumerate(rows, 1):
        parts = row.split('|')
        if len(parts) != 3 or not parts[2].strip() or '\ufffd' in row:
            problems.append(line)
        ids.append(':'.join(parts[:2]))
    return ids, problems


if __name__ == '__main__':
    version = dict(packages())['quran_flutter']['version']
    from pathlib import Path
    assets = Path(__file__).resolve().parents[1]/'third_party'/'quran_flutter'/'assets'
    if not assets.is_dir():
        assets = CACHE/'hosted'/'pub.dev'/f'quran_flutter-{version}'/'assets'
    expected = keys((assets/'quran.txt').read_bytes())[0]
    results = {}
    try:
        raw = fetch(metadata)
        counts = ElementTree.fromstring(raw).findall('./suras/sura')
        reference = [f"{s.attrib['index']}:{i}" for s in counts
                     for i in range(1, int(s.attrib['ayas'])+1)]
        if len(counts) != 114 or len(reference) != 6236:
            raise ValueError('Unexpected reference coverage')
        expected = reference
        results.update(reference=metadata, referenceHash=sha(raw))
    except Exception as exc:
        results.update(reference='Internal comparison only', error=str(exc))
    files = {}
    for path in sorted(assets.rglob('*.txt')):
        data = path.read_bytes()
        ids, problems = keys(data)
        files[path.relative_to(assets).as_posix()] = dict(
            sha256=sha(data), rows=len(ids), unique=len(set(ids)),
            sameOrderAndCoverage=ids == expected, malformedLines=problems,
            approval='pending')
    results['files'] = files
    (OUT/'datasets.json').write_text(json.dumps(results, indent=2)+'\n')
    print(results['reference'], results.get('error'), len(files))
    print([(k,v['rows'],len(v['malformedLines'])) for k,v in files.items()
           if v['malformedLines'] or not v['sameOrderAndCoverage']])
