"""Read-only public registry and provider probes. Never import downloaded code."""
import concurrent.futures as futures
import hashlib
import io
import json
import os
from pathlib import Path
import re
import tarfile
import urllib.request as net

ROOT = Path(__file__).resolve().parents[1]
CACHE = Path(os.getenv('PUB_CACHE', str(Path.home() / 'AppData/Local/Pub/Cache')))
OUT = ROOT / 'audit'
OUT.mkdir(exist_ok=True)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def quran_fork():
    """Fingerprint only source, license and packaged data, never local build output."""
    base = ROOT / 'third_party' / 'quran_flutter'
    paths = [base / name for name in ('LICENSE', 'BARAKA30.md', 'pubspec.yaml')]
    for folder in ('lib', 'assets'):
        paths.extend(p for p in (base / folder).rglob('*') if p.is_file())
    files = {}
    for path in paths:
        if not path.resolve().is_relative_to(base.resolve()) or path.is_symlink():
            raise ValueError('Unexpected external Quran package file')
        files[path.relative_to(ROOT).as_posix()] = sha(path.read_bytes().replace(b'\r\n', b'\n'))
    return files


def fork_identity(files):
    return sha(json.dumps(files, sort_keys=True, separators=(',', ':')).encode())


def packages():
    raw = (ROOT / 'pubspec.lock').read_text()
    for name, body in re.findall(r'^  (\w+):\n((?:    .*\n)+)', raw, re.M):
        fields = dict(re.findall(r'^ +(\w+): "?([^"\n]+)"?$', body, re.M))
        if fields['source'] == 'hosted':
            assert fields['url'] == 'https://pub.dev' and fields['name'] == name
            assert re.fullmatch('[a-f0-9]{64}', fields['sha256'])
        yield name, fields


class NoRedirect(net.HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def fetch(url, limit=8_000_000):
    with net.build_opener(NoRedirect).open(url, timeout=18) as response:
        if response.status != 200:
            raise ValueError(response.status)
        data = response.read(limit+1)
        if len(data) > limit:
            raise ValueError("Exceeded size limit")
        return data


def inspect(item):
    name, fields = item
    v = fields['version']
    record = dict(version=v, scope=fields['dependency'], source=fields['source'])
    if fields['source'] == 'path':
        if name != 'quran_flutter' or fields.get('path') != 'third_party/quran_flutter':
            raise ValueError('Unrecognized local dependency ' + name)
        files = quran_fork()
        record.update(path=fields['path'], treeSha256=fork_identity(files),
                      checkedFiles=len(files), upstream='https://pub.dev/packages/quran_flutter/versions/1.0.3')
        return name, record
    if fields['source'] != 'hosted':
        return name, record
    try:
        data = json.loads(fetch('https://pub.dev/api/packages/'+name))
        entry = next(i for i in data['versions'] if i['version'] == v)
        spec = entry['pubspec']
        record.update(repository=spec.get('repository') or spec.get('homepage'),
                      published=entry['published'], latest=data['latest']['version'],
                      discontinued=data.get('isDiscontinued', False),
                      retracted=entry.get('retracted', False),
                      plugins=list(spec.get('flutter', {}).get('plugin', {}).get('platforms', {})))
        record['registryMatch'] = fields['sha256'] == entry['archive_sha256']
        if not record['registryMatch']:
            raise ValueError('Registry mismatch')
        url = entry['archive_url']
        if not re.fullmatch(r'https://pub\.dev/api/archives/[\w.%+-]+\.tar\.gz', url):
            raise ValueError('Unexpected archive origin')
        archive = fetch(url, 80_000_000)
        record['archiveMatch'] = sha(archive) == fields['sha256']
        if not record['archiveMatch']:
            raise ValueError('Archive mismatch')
        folder = CACHE/'hosted'/'pub.dev'/f'{name}-{v}'
        changed, listed = [], set()
        with tarfile.open(fileobj=io.BytesIO(archive), mode='r:gz') as tf:
            for member in tf:
                if not member.isfile():
                    continue
                path = folder/member.name
                if not path.resolve().is_relative_to(folder.resolve()):
                    raise ValueError('Invalid member')
                rel = path.relative_to(folder).as_posix()
                listed.add(rel)
                contents = tf.extractfile(member).read()
                if rel == 'LICENSE':
                    record['licenseHeader'] = contents.decode(errors='replace').strip()[:88]
                if not path.is_file() or sha(contents) != sha(path.read_bytes()):
                    changed.append(rel)
        record['cacheDifferences'] = changed
        record['cacheExtras'] = sorted(p.relative_to(folder).as_posix() for p in folder.rglob('*')
                                       if p.is_file() and p.relative_to(folder).as_posix() not in listed)
        record['checkedFiles'] = len(listed)
    except Exception as exc:
        record['error'] = type(exc).__name__ + ': ' + str(exc).replace(str(CACHE), '<cache>')[:140]
    return name, record


def probe(url):
    try:
        raw = fetch(url)
        result = dict(size=len(raw), sha256=sha(raw))
        if 'quranenc.com' in url:
            rows = json.loads(raw)['result']
            result['sampleValid'] = ([int(row['aya']) for row in rows] == list(range(1, 8))
                                     and all(int(row['sura']) == 1 and row['translation'].strip()
                                             for row in rows))
        else:
            result['mp3Header'] = raw.startswith(b'ID3') or raw[:1] == b'\xff'
        return url, result
    except Exception as exc:
        return url, dict(error=str(exc)[:120])


if __name__ == '__main__':
    with futures.ThreadPoolExecutor(max_workers=5) as pool:
        results = dict(pool.map(inspect, packages()))
        urls = ['https://quranenc.com/api/v1/translation/sura/'+k+'/1' for k in
                ['english_saheeh','english_qaribullah','urdu_junagarhi','french_hamidullah',
                 'somali_abdallah','amharic_sadiq']]
        urls.append('https://everyayah.com/data/Alafasy_128kbps/001001.mp3')
        samples = dict(pool.map(probe, urls))
    report = dict(packages=results, samples=samples)
    (OUT/'origins.json').write_text(json.dumps(report, indent=2)+'\n')
    print(len(results), 'packages', sum('error' in r for r in results.values()), 'errors')
    print(samples)
