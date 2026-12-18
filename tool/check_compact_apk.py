"""Check release-mode QA packages and download boundaries without a device."""
from pathlib import Path
from zipfile import ZipFile
import argparse
import json
import hashlib
import subprocess
import re
import struct

ROOT = Path(__file__).resolve().parents[1]
ALL = {'armeabi-v7a', 'arm64-v8a', 'x86_64'}


def verify(apk, tools):
    def run(binary, *args):
        return subprocess.check_output([str(tools / binary), *args, str(apk)],
                                       encoding='utf8', errors='replace')

    assert 'CN=Android Debug' in run('apksigner.bat', 'verify', '--print-certs')
    run('zipalign.exe', '-c', '-P', '16', '4')
    info = run('aapt.exe', 'dump', 'badging')
    assert "package: name='app.baraka30.worship.qa'" in info
    assert "android.permission.INTERNET" in info
    assert 'application-debuggable' not in info and 'maxSdkVersion' not in info
    sdk = int(re.search(r"sdkVersion:'(\d+)'", info)[1])
    assert sdk <= 26
    assert "targetSdkVersion:'36'" in info
    with ZipFile(apk) as z:
        assert z.testzip() is None
        names = set(z.namelist())
        prefix = 'assets/flutter_assets/'
        assert prefix + 'kernel_blob.bin' not in names
        catalog = z.read(prefix + 'assets/data/downloads.json')
        assert catalog == (ROOT / 'assets/data/downloads.json').read_bytes()
        manifest = json.loads(catalog)
        for key in manifest['files']:
            assert prefix + key not in names, key
        for key in ['packages/quran_flutter/assets/quran.txt',
                    'packages/quran_flutter/assets/translations/english.txt',
                    'packages/quran_flutter/assets/translations/amharic.txt',
                    'assets/madani/index.json', 'assets/data/hisn_al_muslim.json',
                    'assets/places/cities.json']:
            assert prefix + key in names, key
        assert not any(z.getinfo(n).file_size > 500000 and n.endswith('.mp3') for n in names)
        abis = {n.split('/')[1] for n in names if n.startswith('lib/') and n.endswith('.so')}
        assert abis == ALL or (len(abis) == 1 and abis <= ALL)
        if len(abis) == 1:
            assert apk.stat().st_size < 20_000_000, apk.name
        for scene in ('dhikr', 'quran', 'prayer'):
            picture = z.read(prefix + f'assets/onboarding/{scene}.jpg')
            assert picture.startswith(b'\xff\xd8') and picture.endswith(b'\xff\xd9')
        for abi in abis:
            assert f'lib/{abi}/libflutter.so' in names
            image = z.read(f'lib/{abi}/libapp.so')
            assert b'raw.githubusercontent.com' in image and b'library.offered' in image
            assert b'Import my chapter' not in image
        for name in names:
            if not name.startswith('lib/') or not name.endswith('.so'):
                continue
            data = z.read(name)
            if data[4] == 2:
                offset = struct.unpack_from('<Q', data, 32)[0]
                size, count = struct.unpack_from('<HH', data, 54)
                for i in range(count):
                    row = struct.unpack_from('<IIQQQQQQ', data, offset + i * size)
                    if row[0] == 1:
                        assert row[-1] >= 16384, name
    print(apk.name, apk.stat().st_size, sorted(abis), 'min SDK', sdk,
          hashlib.sha256(apk.read_bytes()).hexdigest(), flush=True)
    return abis


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('tools', type=Path)
    parser.add_argument('directory', type=Path)
    args = parser.parse_args()
    verified = set()
    for path in sorted(args.directory.glob('*.apk')):
        verified.update(verify(path, args.tools))
    assert verified == ALL
