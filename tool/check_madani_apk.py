"""Compare the Android package with the local Madani edition manifest."""
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile
import json
import sys

apk = Path(sys.argv[1] if len(sys.argv)>1 else 'build/app/outputs/flutter-apk/app-debug.apk')
prefix = 'assets/flutter_assets/assets/madani/'
index = Path('assets/madani/index.json').read_bytes()
pages = json.loads(index)['pages']
with ZipFile(apk) as package:
    expected = [prefix + f'{n}.png' for n in range(1,605)] + [prefix+'index.json',prefix+'divisions.json']
    actual = [f for f in package.namelist() if f.startswith(prefix)]
    if sorted(actual) != sorted(expected) or package.read(prefix+'index.json') != index:
        raise ValueError('Package does not contain exactly the expected page set and index')
    if package.read(prefix+'divisions.json') != Path('assets/madani/divisions.json').read_bytes():
        raise ValueError('Division index changed')
    for n in range(1,605):
        if sha256(package.read(prefix+f'{n}.png')).hexdigest() != pages[str(n)][2]:
            raise ValueError(f'Page {n} does not match')
print(f'{apk.name} contains the matching index and all 604 page hashes')
