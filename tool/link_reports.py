"""Build source links only from full Arabic text matches. Run after import_hadith."""
from pathlib import Path
from collections import defaultdict
import json,re,hashlib
from urllib.request import urlopen

def normalize(text):
    return re.sub('[^ء-غف-ي]', '', text.replace('ﷺ','صلى الله عليه وسلم'))

PINS = {'bukhari': 'f887d8724f75fb6e1d5d29342a173af5346ad9b933173c85e6e3cb570063ea33', 'muslim': '2cb296f3455ff8a3da9f6a0ca3de75da675788b2fb446ad316df297838e48217'}
links = {}
for name in ['bukhari','muslim']:
    cache = Path('build/ara-'+name+'.json')
    if not cache.exists():
        cache.write_bytes(urlopen('https://raw.githubusercontent.com/fawazahmed0/hadith-api/1/editions/ara-'+name+'.min.json',timeout=90).read())
    sha = hashlib.sha256(cache.read_bytes()).hexdigest()
    print(name, sha)
    if sha != PINS[name]:
        raise ValueError('Review changed edition')
    rows = json.loads(Path('assets/data/'+name+'.json').read_bytes())[1]
    ids = defaultdict(list)
    for row in rows:
        ids[normalize(row[2])].append(row[0])
    matches = {}
    for h in json.loads(cache.read_bytes())['hadiths']:
        source = normalize(h['text'])
        # Combined references in the comparison edition sometimes lack arabicnumber.
        # These source record IDs are specific to the pinned edition above.
        if name=='muslim' and h['hadithnumber']==403:
            # One additional alif in the local transcription of Muslim 160a.
            local=normalize(rows[307][2])
            assert len(local)==len(source)+1 and any(local[:i]+local[i+1:]==source for i,x in enumerate(local) if x=='ا')
            links['muslim:160a']=308
        if len(source)<45 or len(ids[source])!=1: continue
        if name=='muslim' and h['hadithnumber'] in [6410,7017]:
            code={6410:'2502',7017:'2769a'}[h['hadithnumber']]
            matches.setdefault(code,set()).add(ids[source][0])
        number = str(h.get('arabicnumber') if name=='muslim' else h['hadithnumber'])
        if name=='muslim' and '.' in number:
            num,variant=number.split('.')
            if len(variant)!=2 or not 1<=int(variant)<=26: continue
            number=num+chr(96+int(variant))
        if not re.fullmatch('[0-9]+[a-z]?',number): continue
        matches.setdefault(number,set()).add(ids[source][0])
    for number,found in matches.items():
        if len(found)==1:
            links[name+':'+number]=next(iter(found))
    if name=='bukhari':print('boycott', [n for n,v in links.items() if v==3719])
text=Path('assets/data/seerah.txt').read_text(encoding='utf8')
refs=set()
for line in text.splitlines():
    if '|' not in line: continue
    for ref in line.split('|')[2].split(' • '):
        m=re.match(r'(Bukhari|Muslim) ([\d, a-z–]+)',ref)
        if m:
            refs.update(m[1].lower()+':'+x for x in re.findall(r'\d+[a-z]?',m[2]))
            for start,end in re.findall(r'(\d+)–(\d+)',m[2]):
                refs.update(m[1].lower()+':'+str(i) for i in range(int(start),int(end)+1))
matched={k:v for k,v in sorted(links.items()) if k in refs}
print('Mapped',len(matched),'of',len(refs),'unresolved',refs-set(matched))
print(matched)
Path('lib/services/report_links.dart').write_text('// Generated using tool/link_reports.py. Local record numbers are edition-specific.\nconst reportLinks = <String,int>{\n'+''.join("  '"+k+"': "+str(v)+",\n" for k,v in matched.items())+'};\n',encoding='utf8')
