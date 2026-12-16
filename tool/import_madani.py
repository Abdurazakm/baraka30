"""Import unmodified Madani 1405 pages for internal evaluation only."""
from pathlib import Path
from hashlib import sha256
from xml.etree import ElementTree
from zipfile import ZipFile
import sqlite3
import struct
import json

base = 'https://files.quran.app/hafs/madani/'
sources = ['zips/images_1260.zip', 'databases/ayahinfo/ayahinfo_1260.zip']
images, coords = archives = [Path('build') / Path(s).name for s in sources]
output = Path('assets/madani')


def digest(data):
    return sha256(data).hexdigest()


def require(ok, message):
    if not ok:
        raise ValueError(message)


reference = Path('build/quran-data.xml').read_bytes()
require(digest(reference) == json.loads(Path('audit/datasets.json').read_text(
    encoding='utf8'))['referenceHash'], 'Metadata hash mismatch')
tree = ElementTree.fromstring(reference)
verses = [(int(s.get('index')), a) for s in tree.findall('./suras/sura')
          for a in range(1, int(s.get('ayas'))+1)]
starts = [verses.index((int(p.get('sura')), int(p.get('aya'))))
          for p in tree.findall('./pages/page')] + [len(verses)]
require(len(starts) == 605 and len(verses) == 6236, 'Incomplete reference')
db = sqlite3.connect(':memory:')
with ZipFile(coords) as z:
    raw_coordinates = z.read('ayahinfo_1260.db')
    db.deserialize(raw_coordinates)
db.execute('pragma trusted_schema=off')
db.execute('pragma query_only=on')
pages = {n: [] for n in range(1, 605)}
for n, s, a, x, y, right, bottom in db.execute("""
    select page_number, sura_number, ayah_number, min(min_x), min(min_y),
           max(max_x), max(max_y) from glyphs
    group by page_number, line_number, sura_number, ayah_number
    order by page_number, line_number, sura_number, ayah_number"""):
    pages[n].append([s, a, x, y, right, bottom])
for n, rows in pages.items():
    actual = list(dict.fromkeys((s, a) for s, a, *_ in rows))
    require(actual == verses[starts[n-1]:starts[n]], f'Wrong verse range on {n}')
print('Checked 604 page ranges and 6236 verses')
manifest = {'edition': 'Hafs Madani 1405', 'status': 'pending review',
            'archives': {base+s: digest(f.read_bytes()) for s, f in zip(sources, archives)},
            'pages': {}}
previous = output / 'index.json'
if previous.exists():
    require(json.loads(previous.read_text())['archives'] == manifest['archives'],
            'Source changed. Review the new edition before replacing the existing pack.')
with ZipFile(images) as z:
    require(z.read('databases/ayahinfo_1260.db') == raw_coordinates,
            'Page pack and standalone coordinate databases disagree')
    names = [name for name in z.namelist() if name.endswith('.png')]
    require(len(names) == 604, 'Unexpected image count')
    hashes = set()
    for n, rows in pages.items():
        filename = f'width_1260/page{n:03}.png'
        require(z.getinfo(filename).file_size < 2000000, filename)
        data = z.read(filename)
        w, h = struct.unpack('>II', data[16:24])
        require(data.startswith(bytes.fromhex('89504e470d0a1a0a')) and
                w == 1260 and 1000 < h < 3000 and digest(data) not in hashes,
                f'Unexpected image {filename} {w}x{h}')
        hashes.add(digest(data))
        for s, a, x, y, right, bottom in rows:
            require(0 <= x < right <= w and 0 <= y < bottom <= h,
                    f'Bad geometry on {n} for {s}:{a}')
        manifest['pages'][n] = [w, h, digest(data), rows]
    output.mkdir(exist_ok=True)
    for n in pages:
        (output / f'{n}.png').write_bytes(z.read(f'width_1260/page{n:03}.png'))
previous.write_text(json.dumps(manifest, separators=(',', ':')), encoding='utf8')
print('Imported 604 distinct pages', manifest['archives'])
