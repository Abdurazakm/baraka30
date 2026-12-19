"""Keep the Islamic Library's source register and published catalog honest.

  python tool/library.py check
      Check the register, the catalog and every published file.
  python tool/library.py draft FOLDER
      Check an authorized digital copy and print the digest reviewers approve.
  python tool/library.py text FOLDER
      Print the copy as plain text, to compare with the approved original.
  python tool/library.py add FOLDER
      Publish a reviewed copy into library/ and the catalog.

FOLDER holds edition.json, chapters/<id>.json and optional images and audio:
images/<chapter>-<key>.<png|jpg|webp> and audio/<chapter>.mp3. edition.json is
a catalog record without sizes or checksums, plus "candidate" naming the
register entry that holds the permission.

Nothing here writes, shortens or corrects religious text. It copies authorized
files and refuses anything without recorded permission and three reviewers. It
also refuses whatever the app would reject or silently leave out, so its rules
follow catalog.dart and document.dart in lib/features/library.
"""
import argparse
import json
import re
import subprocess
import sys
from datetime import date
from functools import lru_cache
from pathlib import Path
from urllib.parse import urlsplit

from phase0 import reviewed, sha

ROOT = Path(__file__).resolve().parents[1]
CATALOG = 'assets/data/library.json'
REGISTER = 'audit/library_sources.json'
SUBJECTS = 'lib/features/library/subjects.dart'
AREAS = {'essentials', 'prophets', 'sahaba', 'seerah'}
FORMATS = {'lesson', 'detailed', 'short', 'stories'}
LEVELS = {'essential', 'practical', 'further'}
CERTAINTY = {'established', 'approximate', 'disputed', 'unknown'}
USES = ['display', 'format', 'translate', 'offline', 'chapters', 'search',
        'audio', 'images', 'quiz']
# Baraka never translates a work, so the app has no such use.
APP_USES = set(USES) - {'translate'}
REQUIRED = {'display', 'format', 'offline'}
KINDS = {'heading', 'text', 'quote', 'step', 'example', 'mistake', 'view',
         'detail', 'image'}
PICTURES = {'png', 'jpg', 'webp'}
# How each kind of media file begins.
MEDIA = {'png': rb'\x89PNG\r\n\x1a\n', 'jpg': rb'\xff\xd8\xff',
         'webp': rb'RIFF....WEBP', 'mp3': rb'ID3|\xff[\xe0-\xff]'}
# The app's own collections, in the order it numbers them.
HADITH = ['bukhari', 'muslim', 'riyad_assalihin', 'nawawi40']
OTHERS = ('links', 'people', 'events', 'relations', 'places')
LARGEST = 60000000
IDENT = re.compile(r'[a-z0-9][a-z0-9.-]{0,39}')
LANGUAGE = re.compile(r'[a-z]{2,3}')
HASH = re.compile(r'[a-f0-9]{64}')


def canonical(record):
    """The same bytes as LibraryCatalog.canonical in the app."""
    return json.dumps(record, ensure_ascii=False, separators=(',', ':')).encode()


def digest(record):
    return sha(canonical(record))


def read(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def write(path, value):
    path.write_text(json.dumps(value, ensure_ascii=False, indent=1) + '\n',
                    encoding='utf-8', newline='\n')


# --- Small checks -----------------------------------------------------------

def need(ok, message):
    if not ok:
        raise ValueError(message)


def filled(value):
    return isinstance(value, str) and bool(value.strip())


def ident(value):
    return isinstance(value, str) and bool(IDENT.fullmatch(value))


def language(value):
    return isinstance(value, str) and bool(LANGUAGE.fullmatch(value))


def real_date(value):
    try:
        return isinstance(value, str) and date.fromisoformat(value).isoformat() == value
    except ValueError:
        return False


def address(value):
    parts = urlsplit(value) if filled(value) else None
    return bool(parts and parts.scheme == 'https' and parts.hostname)


def same(name):
    """One person's name, however it is spaced or capitalized."""
    return ' '.join(str(name).casefold().split())


def fields(where, row, required, optional=''):
    """Refuse a missing or misspelled field. The app would ignore it."""
    need(isinstance(row, dict), f'{where}: not a record')
    known = set(required.split()) | set(optional.split())
    need(set(row) <= known, f'{where}: unknown {sorted(set(row) - known)}')
    missing = set(required.split()) - set(row)
    need(not missing, f'{where}: missing {sorted(missing)}')


def worded(where, row, keys):
    """Every named field that is present holds words."""
    for key in keys.split():
        need(key not in row or filled(row[key]), f'{where}: empty {key}')


def rows_of(where, value, some=True):
    need(isinstance(value, list) and (value or not some), where)
    return value


# --- What the app already knows ---------------------------------------------

def area_subjects(root=ROOT):
    """The topics, questions and prophets the app lists, by area."""
    text = (root / SUBJECTS).read_text(encoding='utf-8')
    start = text.index('const prophets = ')
    found = {'essentials': set(), 'prophets': set()}
    for match in re.finditer(r"LibrarySubject\(\s*'([a-z0-9.-]+)'", text):
        found['prophets' if match.start() > start else 'essentials'].add(match[1])
    return found


def subjects(root=ROOT):
    return set().union(*area_subjects(root).values())


def collections(root=ROOT):
    """The Companion collections the app offers."""
    text = (root / SUBJECTS).read_text(encoding='utf-8')
    body = text[text.index('enum CompanionGroup {'):]
    return set(re.findall(r"^  ([a-z]+)\('", body[:body.index(';')], re.M))


@lru_cache
def verses():
    """The number of verses in each surah of the text the app shows."""
    text = (ROOT / 'third_party/quran_flutter/assets/quran.txt').read_text(encoding='utf-8')
    counts = {}
    for row in re.finditer(r'^(\d+)\|(\d+)\|', text, re.M):
        counts[int(row[1])] = max(counts.get(int(row[1]), 0), int(row[2]))
    need(len(counts) == 114 and sum(counts.values()) == 6236, 'Unexpected Quran text')
    return counts


@lru_cache
def reports(book):
    """The report numbers in one of the app's Hadith collections."""
    return {row[0] for row in read(ROOT / f'assets/data/{HADITH[book]}.json')[1]}


# --- Chapters ---------------------------------------------------------------

def check_reference(where, ref):
    fields(where, ref, 'printed', 'role quran hadith')
    worded(where, ref, 'printed')
    need(ref.get('role', 'cited') in {'cited', 'related'}, f'{where}: role')
    if 'quran' in ref:
        match = re.fullmatch(r'(\d{1,3}):(\d{1,3})(?:-(\d{1,3}))?', str(ref['quran']))
        need(match, f"{where}: verse {ref['quran']}")
        first, last = int(match[2]), int(match[3] or match[2])
        need(1 <= first <= last <= verses().get(int(match[1]), 0),
             f"{where}: verse {ref['quran']}")
    if 'hadith' in ref:
        match = re.fullmatch(r'([0-3]):(\d{1,5})', str(ref['hadith']))
        need(match and int(match[2]) in reports(int(match[1])),
             f"{where}: Hadith {ref['hadith']}")


def check_passage(where, row, seen, notes):
    at = f"{where}: passage {row.get('id') if isinstance(row, dict) else row}"
    fields(at, row, 'id kind text', 'label language references notes image credit')
    need(ident(row['id']) and row['id'] not in seen, f'{at}: repeated or invalid ID')
    seen.add(row['id'])
    need(row['kind'] in KINDS, f"{at}: kind {row['kind']}")
    worded(at, row, 'text label image credit')
    need('language' not in row or language(row['language']), f'{at}: language')
    need((row['kind'] == 'image') == ('image' in row), f'{at}: image')
    marks = rows_of(f'{at}: notes', row.get('notes', []), some=False)
    need(set(marks) <= set(notes), f'{at}: missing footnote')
    for ref in rows_of(f'{at}: references', row.get('references', []), some=False):
        check_reference(at, ref)


def check_question(where, row, seen):
    at = f"{where}: question {row.get('id') if isinstance(row, dict) else row}"
    fields(at, row, 'id text options answer', 'why')
    need(ident(row['id']) and row['id'] not in seen, f'{at}: repeated or invalid ID')
    seen.add(row['id'])
    worded(at, row, 'text why')
    options, answer = rows_of(f'{at}: options', row['options']), row['answer']
    need(len(options) > 1 and all(map(filled, options)), f'{at}: options')
    need(type(answer) is int and 0 <= answer < len(options), f'{at}: answer')


def check_document(where, document, images, uses):
    """The rules of LibraryDocument.parse."""
    fields(where, document, 'version edition chapter title passages footnotes quiz')
    notes = document['footnotes']
    need(isinstance(notes, dict), f'{where}: footnotes')
    for key, note in notes.items():
        need(ident(key), f'{where}: footnote {key}')
        fields(f'{where}: footnote {key}', note, 'mark text')
        worded(f'{where}: footnote {key}', note, 'mark text')
    passages = rows_of(f'{where}: no passages', document['passages'])
    seen = set()
    for row in passages:
        check_passage(where, row, seen, notes)
    marked = {n for row in passages for n in row.get('notes', [])}
    need(marked == set(notes), f'{where}: a footnote is never marked')
    shown = {row['image'] for row in passages if 'image' in row}
    need(shown == set(images), f'{where}: images {sorted(shown ^ set(images))}')
    quiz, seen = rows_of(f'{where}: quiz', document['quiz'], some=False), set()
    need(not quiz or 'quiz' in uses, f'{where}: no permission for quiz')
    for row in quiz:
        check_question(where, row, seen)


# --- Catalog records --------------------------------------------------------

def check_file(where, row):
    need(type(row['bytes']) is int and 0 < row['bytes'] <= LARGEST, f'{where}: size')
    need(HASH.fullmatch(str(row['sha256'])), f'{where}: checksum')


def check_copy(where, row, uses):
    """The text and pictures of a chapter, as it is now or as it was."""
    worded(where, row, 'title')
    check_file(where, row)
    images = row.get('images', {})
    need(isinstance(images, dict), f'{where}: images')
    need(not images or 'images' in uses, f'{where}: no permission for images')
    for key, image in images.items():
        at = f'{where}: image {key}'
        need(ident(key), at)
        fields(at, image, 'type bytes sha256')
        need(image['type'] in PICTURES, f"{at}: type {image['type']}")
        check_file(at, image)


def check_review(where, review):
    fields(where, review, 'content language date scope')
    worded(where, review, 'content language scope')
    need(real_date(review['date']), f'{where}: date')
    need(same(review['content']) != same(review['language']),
         f'{where}: content and language need different reviewers')


def check_chapter(where, row, uses, listed):
    fields(where, row, 'id title subjects words bytes sha256', 'level images audio previous')
    check_copy(where, row, uses)
    need(type(row['words']) is int and row['words'] > 0, f'{where}: words')
    need('level' not in row or row['level'] in LEVELS, f'{where}: level')
    tags = rows_of(f'{where}: subjects', row['subjects'])
    need(all(map(ident, tags)), f'{where}: subjects')
    need(listed is None or set(tags) <= listed,
         f'{where}: unknown subject {sorted(set(tags) - (listed or set()))}')
    if 'audio' in row:
        at = f'{where}: audio'
        need('audio' in uses, f'{where}: no permission for audio')
        fields(at, row['audio'], 'narrator seconds bytes sha256')
        worded(at, row['audio'], 'narrator')
        need(type(row['audio']['seconds']) is int and row['audio']['seconds'] > 0, f'{at}: length')
        check_file(at, row['audio'])
    copies = {row['sha256']}
    for old in rows_of(f'{where}: earlier copies', row.get('previous', []), some=False):
        fields(f'{where}: earlier copy', old, 'title bytes sha256', 'images')
        check_copy(f'{where}: earlier copy', old, uses)
        need(old['sha256'] not in copies, f'{where}: a copy is listed twice')
        copies.add(old['sha256'])


def check_edition(record, documents, known, people):
    """The rules of LibraryEdition, for the record and all its chapters."""
    name = record.get('id')
    need(ident(name), f'Invalid edition ID: {name}')
    words = 'language title author publisher edition rights license'
    more = 'original translator published school limits'
    fields(name, record, f'id area format work source review uses volumes {words}', more)
    worded(name, record, f'{words} {more}')
    need(record['area'] in AREAS and record['format'] in FORMATS
         and (record['area'] == 'essentials') == (record['format'] == 'lesson'),
         f'{name}: area or format')
    need(language(record['language']), f'{name}: language')
    need(ident(record['work']), f'{name}: work')
    need(address(record['source']), f'{name}: source needs an https address')
    check_review(f'{name}: review', record['review'])
    uses = rows_of(f'{name}: uses', record['uses'])
    need(len(set(uses)) == len(uses) and REQUIRED <= set(uses) <= APP_USES, f'{name}: uses')
    # A Companion needs a reviewed name before a book can be about them.
    listed = people if record['area'] == 'sahaba' else known.get(record['area'])
    seen = set()
    for volume in rows_of(f'{name}: volumes', record['volumes']):
        fields(f'{name}: volume', volume, 'chapters', 'title')
        worded(f'{name}: volume', volume, 'title')
        for row in rows_of(f'{name}: a volume has no chapters', volume['chapters']):
            chapter = row.get('id') if isinstance(row, dict) else row
            at = f'{name}/{chapter}'
            need(ident(chapter) and chapter not in seen, f'{at}: repeated or invalid ID')
            seen.add(chapter)
            check_chapter(at, row, uses, listed)
            document = documents.get(chapter, {})
            need([document.get(k) for k in ('version', 'edition', 'chapter', 'title')]
                 == [1, name, chapter, row['title']], f'{at}: the file is for another chapter')
            check_document(at, document, row.get('images', {}), uses)


def check_texts(where, value):
    need(isinstance(value, dict) and 'en' in value, f'{where}: needs English')
    need(all(language(k) and filled(v) for k, v in value.items()), where)


def check_person(where, row, known, groups):
    fields(where, row, 'id names', 'variants collections')
    need(ident(row['id']) and not any(row['id'] in ids for ids in known.values()), f'{where}: ID')
    check_texts(f'{where}: names', row['names'])
    need('ar' in row['names'], f'{where}: needs the Arabic name')
    need(all(map(filled, rows_of(f'{where}: variants', row.get('variants', []), some=False))),
         f'{where}: variants')
    need(set(rows_of(f'{where}: collections', row.get('collections', []), some=False)) <= groups,
         f'{where}: collections')


def check_link(where, row, known, people):
    fields(where, row, 'id area subjects language title provider url review')
    worded(where, row, 'title provider')
    need(ident(row['id']) and row['area'] in AREAS and language(row['language']),
         f'{where}: ID, area or language')
    need(address(row['url']), f'{where}: url needs an https address')
    listed = people if row['area'] == 'sahaba' else known.get(row['area'])
    tags = rows_of(f'{where}: subjects', row['subjects'])
    need(all(map(ident, tags)) and (listed is None or set(tags) <= listed), f'{where}: subjects')
    check_review(f'{where}: review', row['review'])


def check_history(where, kind, row, known, people, passages):
    relation = kind == 'relations'
    fields(where, row, 'id area certainty source titles' + (' from to' if relation else ''),
           'notes dates subjects passage' + (' names' if relation else '')
           + (' latitude longitude' if kind == 'places' else ''))
    worded(where, row, 'source')
    need(ident(row['id']) and row['area'] in AREAS and row['certainty'] in CERTAINTY,
         f'{where}: ID, area or certainty')
    for key in {'titles', 'notes', 'dates'} & set(row):
        check_texts(f'{where}: {key}', row[key])
    need(all(map(ident, rows_of(f'{where}: subjects', row.get('subjects', []), some=False))),
         f'{where}: subjects')
    if relation:
        names = row.get('names', {})
        need(isinstance(names, dict), f'{where}: names')
        for who, value in names.items():
            need(ident(who), f'{where}: names')
            check_texts(f'{where}: name {who}', value)
        for who in (row['from'], row['to']):
            need(who in people | set(names) | known.get(row['area'], set()),
                 f'{where}: {who} has no reviewed name')
    if 'passage' in row:
        need(row['passage'] in passages, f"{where}: no passage {row['passage']}")
    if {'latitude', 'longitude'} & set(row):
        spot = [row.get('latitude'), row.get('longitude')]
        need(all(type(v) is int for v in spot) and abs(spot[0]) <= 90000
             and abs(spot[1]) <= 180000, f'{where}: position, in thousandths of a degree')
        need(row['certainty'] in {'established', 'approximate'},
             f'{where}: an uncertain place gets no marker')


# --- Permission -------------------------------------------------------------

def check_register(register, known):
    need(register.get('version') == 1, 'Unknown register version')
    seen = {}
    for row in register['candidates']:
        name = row.get('id')
        need(ident(name) and name not in seen, f'Repeated or invalid candidate: {name}')
        seen[name] = row
        need(row['area'] in AREAS and row['kind'] in FORMATS, f'{name}: area or kind')
        need((row['area'] == 'essentials') == (row['kind'] == 'lesson'), f'{name}: kind')
        need(filled(row['title']) and filled(row['provider']), f'{name}: title or provider')
        need(address(row['source']), f'{name}: source')
        need(set(row['permissions']) == set(USES), f'{name}: permissions')
        for use, proof in row['permissions'].items():
            need(proof is None or isinstance(proof, dict) and filled(proof.get('reference'))
                 and real_date(proof.get('date')), f'{name}: {use} needs a written reference and date')
        for proof in row['evidence']:
            need(address(proof['url']) and filled(proof['finding']) and real_date(proof['date']),
                 f'{name}: evidence')
        need(row['state'] in {'pending', 'approved', 'rejected'}, f'{name}: state')
        if row['state'] == 'approved':
            need(all(row['permissions'][u] for u in REQUIRED), f'{name}: not permitted yet')
    need(set(register['coverage']) == known,
         f"Coverage differs from the app: {sorted(set(register['coverage']) ^ known)}")
    for subject, languages in register['coverage'].items():
        for code, rows in languages.items():
            for link in rows:
                need(link.split('/')[0] in seen, f'{subject} {code}: {link}')
    return seen


def permitted(record, candidates, reviews):
    """Refuse an edition without permission for every use and a full review."""
    name = record['id']
    review = reviews.get(name, {})
    candidate = candidates.get(review.get('candidate'))
    need(candidate is not None, f'{name}: no register entry')
    need(candidate['state'] == 'approved', f'{name}: the source is not approved')
    for use in sorted(record['uses']):
        need(candidate['permissions'][use], f'{name}: no permission for {use}')
    need(record['language'] in candidate['languages'], f'{name}: language not covered')
    need(candidate['kind'] == record['format'] and candidate['area'] == record['area'],
         f'{name}: the format or area differs from the register')
    need(reviewed(review, digest(record)),
         f'{name}: needs three different reviewers of this exact copy')
    # Readers see these names, so they must be the people who approved it.
    shown = record['review']
    need(same(shown['language']) == same(review['languageReviewer'])
         and same(shown['content']) in {same(review['reviewer']), same(review['secondReviewer'])},
         f'{name}: the reviewers readers see differ from the register')


# --- The published library --------------------------------------------------

def chapter_files(record):
    """Yield (path, size, checksum) for everything an edition publishes. The
    current copy of a chapter comes before its earlier ones."""
    for volume in record['volumes']:
        for row in volume['chapters']:
            base = f"library/{record['id']}"
            rows = []
            for copy in [row, *row.get('previous', [])]:
                rows.append((row['id'], 'json', copy))
                rows += [(f"{row['id']}-{key}", image['type'], image)
                         for key, image in copy.get('images', {}).items()]
            if row.get('audio'):
                rows.append((row['id'], 'mp3', row['audio']))
            for name, kind, item in rows:
                yield (f"{base}/{item['sha256'][:12]}/{name}.{kind}",
                       item['bytes'], item['sha256'])


def check(root=ROOT):
    register = read(root / REGISTER)
    catalog = read(root / CATALOG)
    known = area_subjects(root)
    candidates = check_register(register, subjects(root))
    fields('catalog', catalog, 'version revision editions ' + ' '.join(OTHERS))
    need(catalog['version'] == 1, 'Unknown catalog version')
    # Reviews are recorded by ID, so one ID can never stand for two records.
    ids = [row.get('id') for key in ('editions', *OTHERS) for row in catalog[key]]
    need(len(set(ids)) == len(ids), 'An ID is used twice in the catalog')
    people = {row['id'] for row in catalog['people']}
    listed, passages = set(), set()
    for record in catalog['editions']:
        documents = {}
        for path, size, checksum in chapter_files(record):
            data = (root / path).read_bytes()
            need(len(data) == size and sha(data) == checksum, f'{path} changed')
            listed.add(path)
            if path.endswith('.json'):
                document = json.loads(data)
                documents.setdefault(document.get('chapter'), document)
            if catalog['revision']:
                stored = subprocess.run(
                    ['git', 'cat-file', 'blob', f"{catalog['revision']}:{path}"],
                    cwd=root, capture_output=True)
                need(stored.returncode == 0 and stored.stdout == data,
                     f'{path} is missing from the published revision')
        check_edition(record, documents, known, people)
        permitted(record, candidates, register['reviews'])
        passages |= {f"{record['id']}/{chapter}/{row['id']}"
                     for chapter, document in documents.items() for row in document['passages']}
    for key in OTHERS:
        for record in catalog[key]:
            at = f"{key} {record['id']}"
            if key == 'people':
                check_person(at, record, known, collections(root))
            elif key == 'links':
                check_link(at, record, known, people)
            else:
                check_history(at, key, record, known, people, passages)
            need(reviewed(register['reviews'].get(record['id'], {}), digest(record)),
                 f'{at}: needs three different reviewers')
    need(not catalog['editions'] or re.fullmatch('[a-f0-9]{40}', catalog['revision']),
         'Set the revision to the commit that contains library/')
    folder = root / 'library'
    extra = {p.relative_to(root).as_posix() for p in folder.rglob('*') if p.is_file()} \
        if folder.exists() else set()
    need(extra <= listed, f'Files without a catalog record: {sorted(extra - listed)}')
    return register, catalog


# --- Publishing -------------------------------------------------------------

def count_words(document):
    text = ' '.join(p['text'] for p in document['passages'])
    return max(1, len(text.split()))


def prepare(folder, root=ROOT):
    """Return (record, files, documents) for an authorized copy."""
    folder = Path(folder)
    record = read(folder / 'edition.json')
    record.pop('candidate', None)
    need(ident(record.get('id')), f"Invalid edition ID: {record.get('id')}")
    files, documents, used = {}, {}, {folder / 'edition.json'}

    def keep(path, name, kind, data=None):
        used.add(path)
        if data is None:
            need(path.is_file(), f'Missing {path.name}')
            data = path.read_bytes()
            need(re.match(MEDIA[kind], data, re.S), f'{path.name} is not a {kind} file')
        checksum = sha(data)
        files[f"library/{record['id']}/{checksum[:12]}/{name}.{kind}"] = data
        return dict(bytes=len(data), sha256=checksum)

    def pictures(name, passages):
        found = {}
        for key in sorted({p['image'] for p in passages if isinstance(p, dict) and p.get('image')}):
            need(ident(key), f'{name}: image {key}')
            paths = [folder / 'images' / f'{name}-{key}.{kind}' for kind in sorted(PICTURES)]
            paths = [p for p in paths if p.is_file()]
            need(len(paths) == 1, f'{name}: needs one {name}-{key}.png, .jpg or .webp')
            kind = paths[0].suffix[1:]
            found[key] = dict(type=kind, **keep(paths[0], paths[0].stem, kind))
        return found

    catalog = read(root / CATALOG)
    old = {e['id']: e for e in catalog['editions']}.get(record['id'], {'volumes': []})
    earlier = {c['id']: c for v in old['volumes'] for c in v['chapters']}
    for volume in rows_of(f"{record['id']}: volumes", record.get('volumes')):
        for row in volume.get('chapters', []):
            name = row.get('id')
            need(ident(name) and name not in documents, f'Repeated or invalid chapter ID: {name}')
            # Sizes, checksums and earlier copies are always worked out here.
            given = {'words', 'bytes', 'sha256', 'images', 'previous'} & set(row)
            need(not given, f'{name}: leave out {sorted(given)}')
            path = folder / 'chapters' / f'{name}.json'
            need(path.is_file(), f'Missing {path.name}')
            source = read(path)
            fields(name, source, 'passages', 'footnotes quiz')
            document = dict(version=1, edition=record['id'], chapter=name,
                            title=row.get('title'), passages=source['passages'],
                            footnotes=source.get('footnotes', {}),
                            quiz=source.get('quiz', []))
            documents[name] = document
            images = pictures(name, rows_of(f'{name}: no passages', document['passages']))
            check_document(name, document, images, record.get('uses', []))
            row['words'] = count_words(document)
            row.update(keep(path, name, 'json', canonical(document)))
            if images:
                row['images'] = images
            if 'audio' in row:
                need(isinstance(row['audio'], dict), f'{name}: audio')
                row['audio'].update(keep(folder / 'audio' / f'{name}.mp3', name, 'mp3'))
            before = earlier.get(name)
            copies = [before, *before.get('previous', [])] if before else []
            # A wording that returns is the current copy again, not an old one.
            copies = [{k: c[k] for k in ('title', 'bytes', 'sha256', 'images') if k in c}
                      for c in copies if c['sha256'] != row['sha256']]
            if copies:
                row['previous'] = copies
    # A file nothing refers to means a chapter, picture or recording was missed.
    unused = {p for p in folder.rglob('*') if p.is_file()} - used
    need(not unused, f'Not used by this edition: {sorted(p.name for p in unused)}')
    check_edition(record, documents, area_subjects(root), {p['id'] for p in catalog['people']})
    return record, files, list(documents.values())


def add(folder, root=ROOT):
    register = read(root / REGISTER)
    named = read(Path(folder) / 'edition.json').get('candidate')
    record, files, _ = prepare(folder, root)
    candidates = check_register(register, subjects(root))
    permitted(record, candidates, register['reviews'])
    need(named == register['reviews'][record['id']]['candidate'],
         f"{record['id']}: the candidate differs from the register")
    catalog = read(root / CATALOG)
    for path, data in files.items():
        target = root / path
        need(not target.exists() or target.read_bytes() == data, f'{path} already differs')
    for path, data in files.items():
        target = root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
    catalog['editions'] = [e for e in catalog['editions'] if e['id'] != record['id']]
    catalog['editions'].append(record)
    # The files must be in a commit before the app can fetch them.
    catalog['revision'] = ''
    write(root / CATALOG, catalog)
    return record


def plain(document):
    """Everything a reader can see, for a line-by-line comparison."""
    yield f"\n# {document['title']}\n"
    for passage in document['passages']:
        marks = ''.join(document['footnotes'][n]['mark'] for n in passage.get('notes', []))
        if 'label' in passage:
            yield f"({passage['label']})"
        yield passage['text'] + marks
        if 'credit' in passage:
            yield f"({passage['credit']})"
        for ref in passage.get('references', []):
            opens = ' '.join(f'{k} {ref[k]}' for k in ('quran', 'hadith') if k in ref)
            added = 'added by a reviewer, ' if ref.get('role') == 'related' else ''
            yield f"[{ref['printed']}]" + (f' ({added}opens {opens})' if opens else '')
    for note in document['footnotes'].values():
        yield f"{note['mark']} {note['text']}"
    for row in document['quiz']:
        yield f"\n? {row['text']}"
        for i, option in enumerate(row['options']):
            yield f"{'*' if i == row['answer'] else '-'} {option}"
        if 'why' in row:
            yield row['why']


def main():
    sys.stdout.reconfigure(encoding='utf-8')
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('command', choices=['check', 'draft', 'text', 'add'])
    parser.add_argument('folder', nargs='?')
    args = parser.parse_args()
    if args.command == 'check':
        register, catalog = check()
        gaps = sum(not rows for langs in register['coverage'].values() for rows in langs.values())
        total = sum(len(langs) for langs in register['coverage'].values())
        print(f"{len(register['candidates'])} candidates, {len(catalog['editions'])} published editions. "
              f'{gaps} of {total} subject and language pairs have no matched material yet.')
        return
    if not args.folder:
        parser.error('FOLDER is required')
    if args.command == 'add':
        record = add(args.folder)
        print('Commit library/, set "revision" in the catalog to that commit, then add to approvedDigests:')
        print(f"  'library/{record['id']}': '{digest(record)}',")
        return
    record, _, documents = prepare(args.folder)
    if args.command == 'draft':
        print(f"library/{record['id']} {digest(record)}")
        return
    for document in documents:
        print(*plain(document), sep='\n')


if __name__ == '__main__':
    main()
