"""Build offline study rows from a pinned word-by-word source. Preview only."""
from pathlib import Path
import hashlib
import html
import json
import re
import sqlite3
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
SOURCE = 'https://raw.githubusercontent.com/SadaqaWorks/Word-By-Word-Quran-Android/b56b5fa05ea061ecea3f9058e86763b3f8601dcc/'
DB = ROOT / 'build/wordbyword.db'
LICENSE = ROOT / 'build/WBW-LICENSE.txt'
OUTPUT = ROOT / 'assets/data'

def run():
    DB.parent.mkdir(exist_ok=True)
    if not DB.exists():
        urllib.request.urlretrieve(SOURCE + 'app/src/main/assets/databases/wordbyword.db', DB)
    if not LICENSE.exists():
        urllib.request.urlretrieve(SOURCE + 'LICENSE', LICENSE)
    if hashlib.sha256(DB.read_bytes()).hexdigest() != '29c9022cb91914f97258a34ae326642618461e9e61b666597b499662b98a1022':
        raise ValueError('Unexpected source')
    conn = sqlite3.connect(DB.as_uri() + '?mode=ro', uri=True)
    verses = {}
    for s, a, latin in conn.execute('SELECT surah_id, verse_id, transliteration FROM quran ORDER BY surah_id, verse_id'):
        verses[f'{s}:{a}'] = [html.unescape(re.sub('<[^>]*>', '', latin)).strip(), []]
    for s, a, n, ar, en in conn.execute('SELECT surah_id, verse_id, words_id, words_ar, translate_en FROM bywords ORDER BY surah_id, verse_id, words_id'):
        row = verses[f'{s}:{a}'][1]
        if n != len(row)+1 or not ar.strip() or not en.strip():
            raise ValueError((s, a, n))
        row.append([ar, en])
    if len(verses) != 6236 or any(not v[1] for v in verses.values()):
        raise ValueError('Incomplete coverage')
    conn.close()
    with (OUTPUT / 'word_study.txt').open('w', encoding='utf8', newline='\n') as out:
        for key, value in verses.items():
            out.write(key+'\t'+json.dumps(value,ensure_ascii=False,separators=(',',':'))+'\n')
    (OUTPUT/'word_study_license.txt').write_bytes(LICENSE.read_bytes())
    print(len(verses),sum(len(row[1]) for row in verses.values()))

if __name__ == '__main__':
    run()
