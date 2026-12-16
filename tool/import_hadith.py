"""Build the internal offline edition from byte-pinned upstream inputs."""
from pathlib import Path
from urllib.request import urlopen
import hashlib
import json
import re

BOOKS = {
    'the_9_books/bukhari': '9d2e4194786c275f64f627c834711ea0e339a8fe226d5e9569ef962595a562f1',
    'the_9_books/muslim': '12e3cbe8e2c83acc787b3e1e644877eff0feab11f1b32493386c60703d9076ae',
    'other_books/riyad_assalihin': '180171247ed9462c05164c80c4f938bd30936bfaf848125595be0b86361d7b75',
    'forties/nawawi40': 'd824cec8d82751669a9ed1d41f2854219f8e6770a2cab151ed87f9a501357def',
}
ORIGIN = 'https://raw.githubusercontent.com/AhmedBaset/hadith-json/main/db/by_book/'


def clean(s):
    return ' '.join(s.split())


def grade(book, chapter, ar):
    if book < 2 and chapter != 0:
        return 'Sahih · collection'
    tail = re.sub('[\u064b-\u065f\u0640]', '', ar[-250:])
    if 'متفق عليه' in tail or re.search('رواه (البخاري|مسلم)', tail):
        return 'Sahih · cited source'
    match = re.search(r'حديث (حسن صحيح|حسن|صحيح|ضعيف)', tail)
    if match:
        return 'In text · ' + match[1]
    return 'Grade not supplied'


for book, (path, digest) in enumerate(BOOKS.items()):
    name = path.split('/')[-1] + '.json'
    source = Path('build') / name
    source.parent.mkdir(exist_ok=True)
    data = source.read_bytes() if source.exists() else urlopen(ORIGIN + path + '.json', timeout=90).read()
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError('Edition changed. Review before updating ' + name)
    doc = json.loads(data)
    chapters = {ch['id']: clean(ch['english']) or ch['arabic'] for ch in doc['chapters']}
    rows = []
    for h in doc['hadiths']:
        n = h['idInBook']
        assert n == len(rows)+1
        chapter = h['chapterId']
        ar = clean(h['arabic'])
        en = clean(' '.join(h['english'][k] for k in ('narrator', 'text')))
        if book == 1 and n == 6292 and not en:
            en = 'Editorial translation · review pending. Abu Hurayrah said that he continued to love Banu Tamim because of three things he heard from the Messenger of Allah ﷺ. He heard him say that they would be the firmest of his community against the Dajjal. When their charity arrived, the Prophet called it the charity of his people. When a captive woman from them was in Aishah’s care, he told her to free the woman because she was a descendant of Ismail.'
        if not en:
            print('Missing translation', name, n, ar[:250])
        rows.append([n, chapter, ar, en, grade(book, chapter, ar)])
    out = Path('assets/data') / name
    out.write_text(json.dumps([chapters, rows], ensure_ascii=False, separators=(',', ':')), encoding='utf-8')
    print(name, len(rows), out.stat().st_size, rows[0][-1], rows[0][2][-110:])
