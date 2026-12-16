"""Independent byte check of mobile preview components."""
import hashlib,zipfile,sys
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
def check(path):
    with zipfile.ZipFile(path) as z:
        for file in ('cities.json','LICENSE.txt'):
            asset='assets/places/'+file
            if z.read('assets/flutter_assets/'+asset)!=(ROOT/asset).read_bytes():
                raise ValueError(asset)
        kernel=z.read('assets/flutter_assets/kernel_blob.bin')
        for tag in ['prayer.alerts','reading.restore.v1','QiblaScreen','LibrarySearch','AdhkarDetailScreen','adhkar.advance','trip.check.']:
            if tag.encode() not in kernel:raise ValueError(tag)
        classes=['CompassStream','ReadingDocuments','VaultCipher']
        pending=set(classes)
        for file in z.namelist():
            if file.startswith('classes') and file.endswith('.dex'):
                body=z.read(file)
                pending={k for k in pending if ('Lcom/example/baraka30/'+k+';').encode() not in body}
        if pending:raise ValueError(pending)
    print('Verified mobile preview components',path.name)
if __name__=='__main__':
    check(Path(sys.argv[1]) if len(sys.argv)>1 else ROOT/'build/app/outputs/flutter-apk/app-debug.apk')
