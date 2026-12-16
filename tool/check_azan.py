"""Verify source and optional APK bytes without issuing approvals."""
from pathlib import Path
import hashlib
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
DIGESTS = {
    "azan_first": "48ce7a63922bc666be0d4919056a31445ace775b3b7ffc4ab07325d8edf9ddb6",
    "azan_second": "0fb1127d6fea0d8552999c10798fd19624c0815128d49e420f650ef5bdd79acb",
    "azan_dawn": "18b43fca35558ed05de0cbf8fcf468fd606e17cacb688bfed065e45787f56378",
    "azan_madinah": "f2ef657cd850cfaca0ebc2cb524721ffcc19f618568a23e3cc95c49137598d3f",
    "azan_malmo": "124b0bc5bad700f642f97e81a68178b187522f4ae144b8e7afbe9a7a3b708d17",
    "prayer_chime": "6c6e47d5f428d8fe47850f199c73707f9f18070f9c48c462d81041799b37817f",
}

def verify(read):
    for key, digest in DIGESTS.items():
        filename = 'res/raw/' + key + '.mp3'
        if hashlib.sha256(read(filename)).hexdigest() != digest:
            raise SystemExit("Unexpected recording " + key)

if __name__ == '__main__':
    verify(lambda name: (ROOT/'android/app/src/main'/name).read_bytes())
    print("Five Azan recordings and the reminder chime matched")
    if len(sys.argv) == 2:
        with zipfile.ZipFile(sys.argv[1]) as apk:
            verify(apk.read)
            names = {b'AzanActivity;', b'AzanService;', b'AzanReceiver;', b'AzanPlayer;', b'AzanBridge;'}
            for name in apk.namelist():
                if name.endswith('.dex'):
                    data = apk.read(name)
                    names = {n for n in names if n not in data}
            if names:
                raise SystemExit("Missing native components " + str(names))
            print("Verified native alarm, UI and packaged audio")
