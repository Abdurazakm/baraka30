"""Verify structural and packaging invariants, not authenticity or permissions."""
import hashlib
import json
from pathlib import Path
import re
import sys
import zipfile

library = Path('assets/data')
pins = Path('lib/services/book_pins.dart').read_text(encoding='utf8')
counts = {'bukhari': 7277, 'muslim': 7459, 'riyad_assalihin': 1896, 'nawawi40': 42}
files = [library / (name + '.json') for name in counts]
files.append(library / 'seerah.txt')
for file in files:
    digest = hashlib.sha256(file.read_bytes()).hexdigest()
    assert digest in pins and file.as_posix() in pins, file
    if file.suffix == '.txt':
        chapters = file.read_text(encoding='utf8').strip().split('\n\n')
        titles = set()
        for text in chapters:
            heading, *paragraphs = text.splitlines()
            era, title, evidence = heading.split('|')
            assert era and title and title not in titles
            titles.add(title)
            assert len(paragraphs) >= 3 and all(len(p) > 60 for p in paragraphs)
            assert re.search('Quran|Bukhari|Muslim', evidence)
            assert '\ufffd' not in text
        print('Seerah chapters', len(chapters))
        continue
    sections, items = json.loads(file.read_bytes())
    assert len(items) == counts[file.stem]
    for i, (number, chapter, ar, en, label) in enumerate(items, 1):
        assert i == number and sections[str(chapter)].strip()
        assert ar.strip() and en.strip() and label.strip(), (file, number)
    print(file.stem, len(items), 'records in', len(sections), 'groups')
if len(sys.argv) > 1:
    with zipfile.ZipFile(sys.argv[1]) as apk:
        for file in files:
            assert apk.read('assets/flutter_assets/' + file.as_posix()) == file.read_bytes(), file
        print('Bundled reading files match local bytes')
