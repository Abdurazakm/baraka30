"""Build navigation references from the already fingerprinted Tanzil metadata."""
from pathlib import Path
from xml.etree import ElementTree
from hashlib import sha256
import json

reference = Path('build/quran-data.xml').read_bytes()
if sha256(reference).hexdigest() != json.loads(Path('audit/datasets.json').read_bytes())['referenceHash']:
    raise ValueError('Unrecognized reference metadata')
tree = ElementTree.fromstring(reference)
pages = json.loads(Path('assets/madani/index.json').read_bytes())['pages']
page_for = {(s,a):int(page) for page,row in pages.items() for s,a,*_ in row[3]}
if len(page_for) != 6236:
    raise ValueError('Incomplete page reference map')


def starts(selector, count):
    rows = tree.findall(selector)
    if [int(row.get('index')) for row in rows] != list(range(1,count+1)):
        raise ValueError('Unexpected reference count')
    result = []
    for row in rows:
        s,a = int(row.get('sura')),int(row.get('aya'))
        result.append([s,a,page_for[s,a]])
    if sorted(set(map(tuple,result))) != list(map(tuple,result)):
        raise ValueError('Duplicate or out of order')
    return result


juz = starts('./juzs/juz',30)
quarters = starts('./hizbs/quarter',240)
if juz != quarters[::8]:
    raise ValueError('Division boundaries disagree')
Path('assets/madani/divisions.json').write_text(json.dumps(quarters,separators=(',',':')),encoding='utf8')
print('30 juz, 60 hizb, 240 quarters matched the page index')
