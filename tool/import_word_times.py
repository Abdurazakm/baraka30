"""Import strict, single-word EveryAyah timings from the pinned CC BY 4.0 data."""
from pathlib import Path
import hashlib
import io
import json
import urllib.request
import zipfile
import sys

root = Path(__file__).resolve().parents[1]
url = 'https://github.com/cpfair/quran-align/releases/download/release-2016-11-24/quran-align-data-2016-11-24.zip'
archive_sha = '5eeb045d8a7895208c94d2d7ec243567f8f550728835411527c4ffa1e789c9b7'
source_sha = '55c1353848d8f3140abab72bb5d1d4533476a8219f6241079a425d232f001eb7'
local = root/'build/align-Alafasy_128kbps.json'
if not local.exists():
    archive = urllib.request.urlopen(url,timeout=60).read(6000000)
    if hashlib.sha256(archive).hexdigest() != archive_sha:
        raise ValueError('Unrecognized source archive')
    raw = zipfile.ZipFile(io.BytesIO(archive)).read('Alafasy_128kbps.json')
else:
    raw = local.read_bytes()
if hashlib.sha256(raw).hexdigest() != source_sha:
    raise ValueError('Unrecognized timing file')
seen = set()
out = {}
for item in json.loads(raw):
    key = f"{item['surah']}:{item['ayah']}"
    if key in seen:
        raise ValueError(key)
    seen.add(key)
    if any(item['stats'].values()) or not item['segments']:
        continue
    times = []
    for index,(a,b,start,end) in enumerate(item['segments']):
        if (a,b) != (index,index+1) or start < (times[-1] if times else 0) or start>=end:
            break
        times.extend([start,end])
    else:
        out[key] = times
if len(seen)!=6236 or '1:1' not in out:
    raise ValueError('Incomplete source')
data = json.dumps(out,separators=(',',':')).encode()
path = root/'assets/data/alafasy_times.json'
if '--build' in sys.argv:
    path.write_bytes(data)
if data!=path.read_bytes():
    raise ValueError('Index drift')
print(len(out),'aligned verse candidates',len(seen)-len(out),'withheld',hashlib.sha256(data).hexdigest())
