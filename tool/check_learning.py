"""Validate the offline library, citation destinations, and debug APK."""
import hashlib
import json
import re
import sys
from pathlib import Path
from zipfile import ZipFile
import subprocess

root=Path(__file__).resolve().parents[1]
def read(path):
    return (root/path).read_text(encoding='utf8')
subprocess.run([sys.executable,'tool/check_more.py',*sys.argv[1:]],cwd=root,check=True)
chapters=read('assets/data/seerah.txt').strip().split('\n\n')
assert len(chapters)==36
refs=set()
for chapter in chapters:
    for source in chapter.splitlines()[0].split('|')[-1].split(' • '):
        m=re.match(r'(Bukhari|Muslim) (\d.*)', source)
        if not m:
            continue
        for number in m[2].split(', '):
            if '–' in number:
                a,b=map(int,number.split('–'))
                refs.update(m[1].lower()+':'+str(i) for i in range(a,b+1))
            else:
                refs.add(m[1].lower()+':'+number)
links=dict(re.findall(r"'(.*?:\d+[a-z]?)': (\d+)", read('lib/services/report_links.dart')))
assert refs==links.keys(), (refs-links.keys(), links.keys()-refs)
for name in ['bukhari','muslim']:
    rows=json.loads(read('assets/data/'+name+'.json'))[1]
    for citation,number in links.items():
        if citation.startswith(name+':'):
            assert rows[int(number)-1][0]==int(number)
print('All',len(links),'numbered reports have local destinations.')
if len(sys.argv)>1:
    path=Path(sys.argv[1])
    subprocess.run([sys.executable,'tool/check_madani_apk.py',str(path.resolve())],cwd=root,check=True)
    with ZipFile(path) as apk:
        assert apk.testzip() is None
        prefix='assets/flutter_assets/'
        dart=apk.read(prefix+'kernel_blob.bin')
        for piece in ['Weekly Seerah goal','Share encrypted progress','Daily encrypted backups','Quick review','A prayer for neighbours','The return from Hira','A difficult reconciliation','Find a tool','Annual summary','Topics & search options']:
            assert piece.encode() in dart, piece
        dex=[apk.read(f) for f in apk.namelist() if f.endswith('.dex')]
        for name in [b'baraka30/study',b'baraka30/backup',b'baraka30.local.v1']:
            assert any(name in f for f in dex), name
        print('Flutter native libraries', [name for name in apk.namelist() if name.endswith('/libflutter.so')])
    digest=hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda:stream.read(1024*1024),b''):
            digest.update(chunk)
    print('APK',path.name,path.stat().st_size,digest.hexdigest())
    path.with_suffix('.apk.sha256').write_text(digest.hexdigest()+'  '+path.name+'\n',encoding='utf8')
