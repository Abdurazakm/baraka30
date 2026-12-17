"""Verify the universal Android QA artifact without installing it."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess
from zipfile import ZipFile

from check_azan import DIGESTS

ROOT = Path(__file__).resolve().parents[1]


def require(value, message):
    if not value:
        raise ValueError(message)


def verify_architectures(names):
    # A single plugin library makes an ABI installable even when Flutter is
    # missing for that CPU. Check every advertised directory, not just ARM64.
    abis = {name.split('/')[1] for name in names
            if name.startswith('lib/') and name.endswith('.so')}
    for abi in sorted(abis):
        for library in ('libapp.so', 'libflutter.so'):
            require(f'lib/{abi}/{library}' in names, f'{abi} missing {library}')
    require(abis == {'arm64-v8a', 'armeabi-v7a', 'x86_64'},
            f'Expected a universal Android APK, got {sorted(abis)}')


def verify_recitation_catalog(archive):
    # A release-mode QA build previously discarded these constants even
    # though debug playback tests passed. Check samples in each AOT image.
    source = (ROOT / 'lib/services/alafasy_preview.g.dart').read_bytes()
    pins = re.findall(rb"'([0-9a-f]{64})'", source)
    require(len(pins) == 6236, 'Incomplete default recitation manifest')
    for name in archive.namelist():
        if name.startswith('lib/') and name.endswith('/libapp.so'):
            image = archive.read(name)
            require(all(pin in image for pin in (pins[0], pins[len(pins)//2], pins[-1])),
                    'Missing QA recitation verification data in ' + name)


def verify(apk, tools):
    def run(binary, *args):
        return subprocess.check_output(
            [str(tools / binary), *args, str(apk)], text=True, encoding='utf8',
            errors='replace')

    certificate = run('apksigner.bat', 'verify', '--print-certs')
    require('CN=Android Debug' in certificate, 'Unexpected QA signing identity')
    run('zipalign.exe', '-c', '-P', '16', '4')
    info = run('aapt.exe', 'dump', 'badging')
    version = re.search(r'^version: ([0-9.]+)\+(\d+)$',
                        (ROOT / 'pubspec.yaml').read_text(), re.M)
    for value in ("package: name='app.baraka30.worship.qa'",
                  "application-label:'Baraka Test'", "sdkVersion:'24'",
                  "targetSdkVersion:'36'", f"versionCode='{version[2]}'",
                  f"versionName='{version[1]}-qa'", "native-code:"):
        require(value in info, 'Missing expected APK metadata ' + value)
    require('application-debuggable' not in info, 'Debuggable artifact')
    require('android.permission.INTERNET' in info, 'Missing network permission')
    with ZipFile(apk) as archive:
        names = set(archive.namelist())
        prefix = 'assets/flutter_assets/'
        verify_architectures(names)
        verify_recitation_catalog(archive)
        require(prefix + 'kernel_blob.bin' not in names, 'Expected an AOT APK')
        require(not any(n.endswith(('.jks', '.keystore', '.p12', 'key.properties'))
                        for n in names), 'Unexpected signing material')
        def check(name, expected):
            body = archive.read(prefix + name)
            require(hashlib.sha256(body).hexdigest() == expected, 'Changed asset ' + name)

        pages = json.loads((ROOT / 'assets/madani/index.json').read_bytes())['pages']
        require(len(pages) == 604, 'Missing Madani pages')
        for page, data in pages.items():
            check(f'assets/madani/{page}.png', data[2])
        for name, digest in json.loads((ROOT / 'audit/adhkar_audio.json').read_bytes()).items():
            check('assets/audio/adhkar/' + name, digest)
        for name, entry in json.loads((ROOT / 'audit/datasets.json').read_bytes())['files'].items():
            check('packages/quran_flutter/assets/' + name, entry['sha256'])
        for folder in ('data', 'places'):
            for path in (ROOT / 'assets' / folder).iterdir():
                if path.is_file():
                    check(path.relative_to(ROOT).as_posix(), hashlib.sha256(path.read_bytes()).hexdigest())
        # R8 can shorten native resource names. Match audio by digest.
        recordings = {hashlib.sha256(archive.read(n)).hexdigest()
                      for n in names if n.startswith('res/') and n.endswith('.mp3')}
        require(set(DIGESTS.values()) <= recordings, 'Missing Azan or chime')
    with apk.open('rb') as stream:
        print('APK SHA-256', hashlib.file_digest(stream, 'sha256').hexdigest())
    print('Verified QA signature, metadata, ZIP alignment, AOT, recitation catalog and packaged content.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('build_tools', type=Path)
    parser.add_argument('--apk', type=Path,
                        default=ROOT / 'build/app/outputs/flutter-apk/app-qa-release.apk')
    args = parser.parse_args()
    verify(args.apk, args.build_tools)
