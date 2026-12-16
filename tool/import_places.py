"""Read data only from the PyPI geonamescache 3.0.2 wheel."""
from pathlib import Path
import hashlib,json,zipfile,collections
root=Path(__file__).resolve().parents[1]
src=root/'build/geo.whl'
if hashlib.sha256(src.read_bytes()).hexdigest()!='b830e8942f2d58c7e68782dcf4dff2ffe8c4104a35ee881ed1ad4023cefcdba4':
    raise ValueError('Wrong source')
out=root/'assets/places'
out.mkdir(exist_ok=True)
with zipfile.ZipFile(src) as z:
    (out/'LICENSE.txt').write_bytes(z.read('geonamescache-3.0.2.dist-info/licenses/LICENSE'))
    rows=json.loads(z.read('geonamescache/data/cities15000.json')).values()
    countries=json.loads(z.read('geonamescache/data/countries.json'))
    places={}
    for r in sorted(rows,key=lambda r:-r['population']):
        iso=r['countrycode']
        key=r['name']+', '+countries.get(iso,{}).get('name',iso)
        if key in places:key+= ' · '+r['admin1code']
        if key in places:key+= ' · '+str(r['geonameid'])
        if not r['timezone'] or not -90<r['latitude']<90 or abs(r['longitude'])>180:
            raise ValueError(key)
        places[key]=[r['latitude'],r['longitude'],r['timezone']]
(out/'cities.json').write_bytes(json.dumps(places,separators=(',',':'),ensure_ascii=False).encode())
print(len(places),'places')
