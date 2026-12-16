"""Verify the pinned OpenDua edition, materialize navigation and index review candidates."""
import hashlib,json,re,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ASSETS=ROOT/'assets'
DATA=ASSETS/'data'
AUDIO=ASSETS/'audio/adhkar'
CAT=DATA/'hisn_al_muslim.json'
DIGEST='3178b3d06c4248e25454f762b36814480c40c34a76558542e756eeab3c3d15f8'
ARCHIVE='ac3b5066e095f5c46238627ca7470c94e049dbfbe2476f3938c1ba4f9f505da7'
URL='https://opendua.hdfund.org/v0.0.5/catalogue.json'
def digest(raw):
    return hashlib.sha256(raw).hexdigest()

def group(i):
    if i in [1,27,28,29,30,31,133,134]:return 'Daily'
    if 12<=i<=26 or i in (32,33,107):return 'Prayer'
    if 2<=i<=11 or 68<=i<=76 or i==135:return 'Home & food'
    if 61<=i<=67 or 95<=i<=105 or 115<=i<=121:return 'Travel & nature'
    if 34<=i<=46 or 48<=i<=52 or i in (82,83,88,92,94,124,125,126,128,129,136,137):return 'Protection'
    return 'Family & life'

def topics():
    rows=[]
    extras=json.loads((ROOT/'audit/fitrahive/selected-dua.json').read_bytes())
    for i,line in enumerate((ROOT/'tool/adhkar_topics.txt').read_text(encoding='utf8').splitlines(),1):
        title,scene,accent,tags=line.split('|')
        slug=re.sub('[^a-z0-9]+','_',title.lower()).strip('_')
        row=dict(id=i,title=title,scene=scene,accent=accent,tags=tags,group=group(i),
                 image='assets/images/adhkar/'+slug+'.png')
        if i in (136,137):
            row['extras']=[dict(index=j,**{k:extras[j][k] for k in ('arabic','latin','translation','source','title')})
                           for j in ((1,2) if i==136 else (4,5))]
        if i==138:
            day=json.loads((ROOT/'audit/fitrahive/daily-dua.json').read_bytes())[34]
            row['extras']=[dict(index=34,**{k:day[k] for k in ('arabic','latin','translation','source','title')})]
        rows.append(row)
    if len(rows)!=138 or len({r['image'] for r in rows})!=len(rows):raise ValueError('Adhkar topics')
    return rows

def files():
    rows=topics()
    return {DATA/'adhkar_topics.json':json.dumps(rows,ensure_ascii=False,indent=2)+'\n',
            ASSETS/'images/adhkar/manifest.txt':''.join(r['image']+'\n' for r in rows)}

def verify():
    raw=CAT.read_bytes().replace(b'\r\n',b'\n')
    if digest(raw)!=DIGEST:raise ValueError('Unexpected OpenDua edition')
    d=json.loads(raw)
    for path,value in files().items():
        if path.read_text(encoding='utf8')!=value:raise ValueError('Rebuild '+str(path))
    audio=json.loads((ROOT/'audit/adhkar_audio.json').read_bytes())
    names=set(re.findall(r'https://audio.opendua.org/hisn/v0.0.3/([^"]+\.mp3)',raw.decode()))
    if len(names)!=249 or names!=set(audio) or names!={p.name for p in AUDIO.glob('*.mp3')}:
        raise ValueError('Recording coverage')
    for name in names:
        if digest((AUDIO/name).read_bytes())!=audio[name]:raise ValueError(name)
    result={}
    def register(key,path,body,cite,url):
        result['adhkar.'+key]=dict(file=path,line=1,sha256=digest(json.dumps(body,sort_keys=True).encode()),
            currentCitation=cite,candidateOnly=url,state='pending')
    for entry in d['entries']:
        ref=entry['sourceReference']
        links={n:audio[n] for n in re.findall(r'OD-[\d-]+\.mp3',json.dumps(entry))}
        register(ref,'assets/data/hisn_al_muslim.json',[entry,links],'Hisn al-Muslim '+ref,URL)
    if len(result)!=267:raise ValueError('Entry coverage')
    for row in topics():
        for x in row.get('extras',[]):
            register('extra.'+str(x['index']),'assets/data/adhkar_topics.json',x,x['source'],
                     'https://github.com/fitrahive/dua-dhikr/blob/326251f2cf995587304bc55facd8322028d209e4/data/dua-dhikr/'+('daily-dua' if row['id']==138 else 'selected-dua')+'/en.json')
    return result

if __name__=='__main__':
    import sys
    if '--build' in sys.argv:
        archive=ROOT/'build/opendua.zip'
        if digest(archive.read_bytes())!=ARCHIVE:raise ValueError('Wrong archive')
        manifest={}
        with zipfile.ZipFile(archive) as z:
            for name in z.namelist():
                if re.fullmatch(r'OD-[\d-]+\.mp3',name):
                    raw=z.read(name)
                    (AUDIO/name).write_bytes(raw)
                    manifest[name]=digest(raw)
            (ROOT/'audit/adhkar_audio_notice.txt').write_bytes(z.read('README.txt'))
        (ROOT/'audit/adhkar_audio.json').write_bytes(json.dumps(manifest,indent=2,sort_keys=True).encode())
        for path,body in files().items():path.write_bytes(body.encode())
    print(len(verify()),'entries checked')
