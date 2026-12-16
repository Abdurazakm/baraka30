"""Inspect the internal Flutter debug build for the daily tools and native integrations."""
from pathlib import Path
import hashlib
import sys
import zipfile

root = Path(__file__).resolve().parents[1]
with zipfile.ZipFile(sys.argv[1]) as apk:
    prefix = 'assets/flutter_assets/'
    for asset in ['assets/data/alafasy_times.json', 'assets/data/hisn_al_muslim.json', 'assets/places/cities.json']:
        if apk.read(prefix+asset)!=(root/asset).read_bytes():
            raise SystemExit('Packaging mismatch '+asset)
    data = apk.read(prefix+'kernel_blob.bin')
    for symbol in [b'WordFollower',b'AlarmCheck',b'TravelNotice',b'JournalPrivacy',b'resume_listening',b'Easy reading',b'AzanDevice',b'RoutineSettings',b'Desert Gold']:
        if symbol not in data:
            raise SystemExit('Missing Flutter component '+symbol.decode())
    print('Checked Flutter debug components and asset bytes')
    missing = {b'AlarmHealth;', b'JournalAuth;', b'PrayerWidget;', b'AzanReceiver;', b'AzanBridge;'}
    for file in apk.namelist():
        if file.endswith('.dex'):
            dex = apk.read(file)
            missing = {n for n in missing if n not in dex}
    if missing:
        raise SystemExit('Missing Android components '+str(missing))
    print('Verified Android alarm diagnostics, device authentication and widget classes')
