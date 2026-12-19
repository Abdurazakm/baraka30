"""Local review register and fail-closed release gate. Never issues approvals."""
from page_integrity import validate
import import_dhikr
import adhkar
import argparse
import ast
from datetime import date
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

from check_origins import ROOT, OUT, packages, sha, quran_fork, fork_identity

REGISTER = OUT/'register.json'
ROLES = ('scholar', 'second_review', 'language', 'rights', 'engineering', 'publisher')
OPENSSL = shutil.which('openssl') or 'C:/Program Files/Git/usr/bin/openssl.exe'


def reviewed(review, expected):
    required = ('reference', 'edition', 'rights', 'reviewer', 'secondReviewer',
                'languageReviewer', 'date', 'evidence')
    if not all(isinstance(review.get(k), str) and review[k].strip() for k in required):
        return False
    try:
        day = date.fromisoformat(review['date'])
    except ValueError:
        return False
    identities = {' '.join(review[k].casefold().split()) for k in
                  ('reviewer', 'secondReviewer', 'languageReviewer')}
    return (review.get('sha256') == expected and review.get('state') == 'approved'
            and day.isoformat() == review['date'] and day <= date.today()
            and len(identities) == 3)


def tasbih_items(text, catalog=None):
    rows = {}
    phrases = {}
    if catalog is None:
        catalog = import_dhikr.OUT.read_text(encoding='utf8')
        if catalog != import_dhikr.generate():
            raise ValueError('Fitrahive catalog differs from locked import')
    for line, raw in enumerate(catalog.splitlines(),1):
        if not raw.startswith('  Phrase('):
            continue
        key,arabic,latin,title,group,index,source = json.loads('['+raw[9:-2]+']')
        if key in phrases or not all([key,arabic,latin,title,source]) or not import_dhikr.normalized(arabic):
            raise ValueError('Invalid imported phrase')
        url = f'https://github.com/{import_dhikr.REPO}/blob/{import_dhikr.REV}/{import_dhikr.location(group)}'
        phrases[key] = raw+'|'+url
        rows['dhikr.ar.'+key] = dict(file='lib/data/fitrahive.g.dart',line=line,
            sha256=sha(phrases[key].encode()),currentCitation=source,
            candidateOnly=url,sourceIndex=int(index),state='pending')
    for line, raw in enumerate(text.splitlines(), 1):
        match = re.fullmatch(r'  BeadSet(\(.*\)),', raw)
        if not match:
            continue
        key,_,_,targets,source = ast.literal_eval(match[1])
        if not re.fullmatch(r'(muslim|bukhari):[0-9]+[a-z]?', source):
            raise ValueError('Invalid Tasbih reference')
        if not targets or any(type(n) is not int or n<1 or n>100 or k not in phrases for k,n in targets.items()):
            raise ValueError('Invalid Tasbih set')
        record = 'tasbih.set.'+key
        body = raw+'|'+('|'.join(phrases[k] for k in targets))
        if record in rows:
            raise ValueError('Duplicate Tasbih ID')
        rows[record] = dict(file='lib/data/tasbih.dart',line=line,sha256=sha(body.encode()),
                            currentCitation=source,candidateOnly='https://sunnah.com/'+source,state='pending')
    if not phrases or len(rows)-len(phrases)!=8:
        raise ValueError('Incomplete Tasbih catalog')
    return rows


def inventory():
    files = quran_fork()
    for folder in ['lib', 'assets', 'android/app/src', 'ios/Runner']:
        for path in sorted((ROOT/folder).rglob('*')):
            if path.is_file() and 'GeneratedPluginRegistrant' not in path.name:
                raw = path.read_bytes()
                if path.suffix not in {'.png', '.otf', '.ttf', '.jpg', '.mp3'}:
                    raw = raw.replace(b'\r\n', b'\n')
                files[path.relative_to(ROOT).as_posix()] = sha(raw)
    for name in ['pubspec.lock', 'pubspec.yaml', 'android/app/build.gradle.kts',
                 'android/app/proguard-rules.pro', 'android/gradle.properties',
                 'android/build.gradle.kts', 'android/settings.gradle.kts',
                 'android/gradle/wrapper/gradle-wrapper.properties',
                 'ios/Runner.xcodeproj/project.pbxproj', 'audit/origins.json',
                 'audit/android-runtime.json', 'tool/android_inventory.gradle',
                 'audit/page-reference.json', 'tool/page_integrity.py', 'tool/phase0.py',
                 'tool/check_origins.py', 'tool/index_divisions.py', 'tool/export_i18n_workbench.dart',
                 'audit/COMPANION_REVIEW.md','audit/AZAN_REVIEW.md','audit/DAILY_TOOLS.md','tool/import_word_times.py','tool/check_azan.py','tool/import_places.py','tool/adhkar.py','tool/adhkar_topics.txt','audit/adhkar_audio.json','audit/adhkar_audio_notice.txt','audit/ADHKAR.md','tool/import_dhikr.py','audit/fitrahive/lock.json','audit/TASBIH_REVIEW.md','audit/PHASE_RESEARCH.md','audit/datasets.json','audit/services.json','audit/reviews.json','audit/library_sources.json','tool/library.py']:
        files[name] = sha((ROOT/name).read_bytes().replace(b'\r\n',b'\n'))
    entries = {}
    leads = ('bukhari:1 bukhari:6465 bukhari:6018 bukhari:6114 bukhari:13 '
             'tirmidhi:1924 muslim:2699a muslim:223 bukhari:2989 tirmidhi:1954 '
             'bukhari:5027 bukhari:6024 muslim:2699a').split()
    for kind in ('asma','ayat','duas','hadith'):
        name = f'lib/data/{kind}.dart'
        text = (ROOT/name).read_text(encoding='utf8')
        pattern = r'DailyText\(.*?\),'
        counts = {}
        for match in re.finditer(pattern, text, re.S):
            body = match.group()
            lang = 'am' if re.search('[\u1200-\u137f]',body) else 'en'
            n = counts[lang] = counts.get(lang,0)+1
            ref = re.search(r"source: '([^']+)'",body)
            source = ref[1] if ref else ''
            link = ''
            verse = re.search(r'(\d+:\d+)',source)
            if verse:
                link = 'https://quran.com/'+verse[1]
            elif kind == 'hadith' and n <= len(leads):
                link = 'https://sunnah.com/'+leads[n-1]
            elif kind == 'duas' and n in (2,3,9):
                link = 'https://sunnah.com/'+{2:'tirmidhi:3513',3:'abudawud:1522',9:'muslim:2721a'}[n]
            entries[f'{kind}.{lang}.{n}'] = dict(
                file=name, line=text.count('\n',0,match.start())+1,
                sha256=sha(body.encode()), currentCitation=source,
                candidateOnly=link, state='pending')
    entries.update(adhkar.verify())
    entries.update(tasbih_items((ROOT/'lib/data/tasbih.dart').read_text(encoding='utf8')))
    index = 'assets/madani/index.json'
    pack = json.loads((ROOT/index).read_bytes())
    validate(pack['pages'], json.loads((ROOT/'assets/madani/divisions.json').read_bytes()),
             json.loads((OUT/'page-reference.json').read_bytes()),
             json.loads((OUT/'datasets.json').read_bytes())['referenceHash'])
    if len(pack['pages']) != 604:
        raise ValueError('Incomplete Madani index')
    for page in range(1,605):
        image = f'assets/madani/{page}.png'
        geometry = pack['pages'][str(page)]
        if files[image] != geometry[2] or not geometry[3]:
            raise ValueError(f'Madani image or coordinates changed for {page}')
        entries[f'madani.1405.{page}'] = dict(
            file=image, page=page, currentCitation=pack['edition'],
            sha256=sha(json.dumps([pack['edition'],pack['archives'],geometry],
                                  sort_keys=True).encode()),
            candidateOnly='https://files.quran.app/hafs/madani/zips/images_1260.zip',
            state='pending')
    reviews = json.loads((OUT/'reviews.json').read_text())
    for key, entry in entries.items():
        review = reviews.get(key, {})
        if reviewed(review, entry['sha256']):
            entry['state'] = 'approved'
    return dict(files=files, items=entries,
                dependencies={name:fields for name,fields in packages()})


def verify(payload, directory, keys):
    if set(keys) != set(ROLES) or len(set(keys.values())) != len(ROLES):
        raise ValueError('Distinct, independently provisioned reviewer keys required')
    identities = set()
    for role in ROLES:
        key = directory/f'{role}.pem'
        if sha(key.read_bytes()) != keys[role]:
            raise ValueError('Untrusted key for '+role)
        # Different PEM formatting must not turn one signing key into two reviewers.
        public = subprocess.run([OPENSSL, 'pkey', '-pubin', '-in', str(key),
                                 '-pubout', '-outform', 'DER'], check=True,
                                capture_output=True).stdout
        if not public or public in identities:
            raise ValueError('Repeated reviewer public key')
        identities.add(public)
        subprocess.run([OPENSSL, 'dgst','-sha256','-verify', str(key),
                        '-signature',str(directory/f'{role}.sig')],
                       input=payload, check=True, capture_output=True)


def check_sources(snapshot, origins, services, datasets):
    expected = snapshot['dependencies']
    if not expected or set(origins['packages']) != set(expected):
        raise ValueError('Dependency coverage mismatch')
    for name, dep in expected.items():
        result = origins['packages'][name]
        if (dep['source'] not in {'sdk','hosted','path'} or
                dep['source'] != result['source'] or dep['version'] != result['version']):
            raise ValueError('Dependency identity mismatch: '+name)
        if dep['source'] == 'path':
            tree = {k: v for k, v in snapshot['files'].items()
                    if k.startswith('third_party/quran_flutter/')}
            if (name != 'quran_flutter' or dep.get('path') != 'third_party/quran_flutter'
                    or dep['version'] != '1.0.3' or dep.get('relative') != 'true'
                    or result.get('path') != dep['path'] or result.get('error')
                    or len(tree) != result.get('checkedFiles') or not tree
                    or result.get('treeSha256') != fork_identity(tree)):
                raise ValueError('Local dependency review blocked: '+name)
        if dep['source'] == 'hosted' and (
                result.get('registryMatch') is not True or result.get('archiveMatch') is not True
                or result.get('error') or result.get('retracted') or result.get('discontinued')
                or result.get('cacheDifferences') != [] or result.get('cacheExtras') != []
                or not result.get('checkedFiles')):
            raise ValueError('Package review blocked: '+name)
    required = {'QuranEnc','EveryAyah','QuranFlutter','Adhan','Hijri','Native','Device','Future','Tasbih','ArabicDeviceVoice','OpenDua','GeoNames','Compass','ReadingBackup'}
    required.update({'StudyQuranEnc', 'StudyWords', 'StudyTafsir', 'StudyHadith', 'StudyGrammar',
                     'Azan', 'WordTimings', 'JournalDeviceAuth', 'PrayerWidget'})
    if not required.issubset(services):
        raise ValueError('Missing service records')
    for name, record in services.items():
        if not all(isinstance(record.get(k),str) and record[k].strip()
                   for k in ('origin','review','evidence','reviewer','rights')) or record.get('state')!='approved':
            raise ValueError('Unresolved service review: '+name)
    files = datasets['files']
    if datasets.get('error') or len(files)!=44 or 'quran.txt' not in files:
        raise ValueError('Incomplete dataset coverage')
    for name, row in files.items():
        if (row.get('sameOrderAndCoverage') is not True or row.get('malformedLines')!=[] or
                row.get('rows')!=6236 or row.get('unique')!=6236 or
                not re.fullmatch('[a-f0-9]{64}',row.get('sha256','')) or
                row.get('approval')!='approved' or not all(
                    isinstance(row.get(k),str) and row[k].strip()
                    for k in ('edition','attribution','evidence','rights'))):
            raise ValueError('Unresolved dataset review: '+name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('action',choices=['snapshot','check','release'])
    action = parser.parse_args().action
    snapshot = inventory()
    data = (json.dumps(snapshot, ensure_ascii=False, indent=2,sort_keys=True)+'\n').encode()
    print(len(snapshot['items']), 'entries,', len(snapshot['dependencies']), 'locked dependencies')
    if action == 'snapshot':
        REGISTER.write_bytes(data)
        print('Review queue refreshed. No approvals issued.')
        return
    if data != REGISTER.read_bytes():
        sys.exit('Review register changed. Inspect the diff before refreshing.')
    if action == 'release':
        # Trust anchors must be installed separately after reviewer identity checks.
        keys = json.loads((OUT/'trusted.json').read_text())
        verify(data, OUT/'signatures', keys)
        check_sources(snapshot, json.loads((OUT/'origins.json').read_bytes()),
                      json.loads((OUT/'services.json').read_bytes()),
                      json.loads((OUT/'datasets.json').read_bytes()))
        if any(x['state'] != 'approved' for x in snapshot['items'].values()):
            sys.exit('Unresolved item reviews')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit('BLOCKED: '+str(error))
