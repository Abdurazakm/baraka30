"""Compare all offline Adhkar assets in an internal Android build with this checkout."""
from pathlib import Path
import sys
from zipfile import ZipFile
from adhkar import ROOT, ASSETS, AUDIO, DATA, verify, digest

def check(path):
    records = verify()
    expected = [*DATA.glob('*.json'), *AUDIO.glob('*.mp3'),
                ASSETS/'fonts/Amiri-Regular.ttf', ASSETS/'fonts/Amiri-OFL.txt',
                ASSETS/'images/adhkar/manifest.txt']
    with ZipFile(path) as apk:
        for item in expected:
            name = 'assets/flutter_assets/' + item.relative_to(ROOT).as_posix()
            if digest(apk.read(name)) != digest(item.read_bytes()):
                raise ValueError('Mismatched APK asset ' + name)
        if 'assets/flutter_assets/kernel_blob.bin' in apk.namelist():
            kernel = apk.read('assets/flutter_assets/kernel_blob.bin')
            for name in (b'AdhkarHomeScreen', b'AdhkarDetailScreen', b'shareAdhkar'):
                if name not in kernel:
                    raise ValueError('Missing debug kernel symbol '+name.decode())
    print(path.name, len(records), 'records and', len(expected), 'matching offline assets')

if __name__ == '__main__':
    check(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'build/app/outputs/flutter-apk/app-debug.apk')
