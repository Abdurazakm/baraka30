import copy
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

import library


class LibraryTool(unittest.TestCase):
    """Uses neutral placeholder text only."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / 'repo'
        self.copy = Path(folder.name) / 'copy'
        for name in (library.CATALOG, library.REGISTER, library.SUBJECTS):
            target = self.root / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes((library.ROOT / name).read_bytes())
        (self.copy / 'chapters').mkdir(parents=True)
        self.edition = dict(
            id='sample', candidate='iiph-prophets', area='prophets', format='detailed',
            language='en', work='sample-work', title='Sample book', author='Sample author',
            publisher='Sample publisher', edition='Sample edition', rights='Sample rights',
            license='Sample terms', source='https://example.org/sample',
            review=dict(content='A B', language='D', date='2026-01-02', scope='All'),
            uses=['display', 'format', 'offline'],
            volumes=[dict(chapters=[dict(id='c1', title='Sample chapter', subjects=['nuh'])])])
        self.chapter = dict(
            passages=[dict(id='p1', kind='text', text='Sample “quoted” words ።', notes=['n1'],
                           references=[dict(printed='Sample reference')])],
            footnotes=dict(n1=dict(mark='1', text='Sample note')))
        self.save()

    def save(self):
        library.write(self.copy / 'edition.json', self.edition)
        library.write(self.copy / 'chapters/c1.json', self.chapter)

    PNG = b'\x89PNG\r\n\x1a\n sample'
    MP3 = b'ID3 sample'

    def put(self, name, data):
        path = self.copy / name
        path.parent.mkdir(exist_ok=True)
        path.write_bytes(data)

    def refuse(self, message, change):
        """[change] alters a good copy, which is then put back."""
        edition, chapter = copy.deepcopy(self.edition), copy.deepcopy(self.chapter)
        change()
        self.save()
        with self.subTest(message), self.assertRaisesRegex(ValueError, message):
            library.prepare(self.copy, self.root)
        self.edition, self.chapter = edition, chapter
        self.save()
        library.prepare(self.copy, self.root)

    def approve(self, uses=(), **change):
        register = library.read(self.root / library.REGISTER)
        row = next(c for c in register['candidates'] if c['id'] == 'iiph-prophets')
        row['state'] = 'approved'
        for use in ('display', 'format', 'offline', *uses):
            row['permissions'][use] = dict(reference='Sample letter', date='2026-01-01')
        record, _, _ = library.prepare(self.copy, self.root)
        register['reviews']['sample'] = {**dict(
            candidate='iiph-prophets', reference='Sample', edition='Sample', rights='Sample',
            reviewer='A B', secondReviewer='C', languageReviewer='D', date='2026-01-03',
            evidence='Sample', state='approved', sha256=library.digest(record)), **change}
        library.write(self.root / library.REGISTER, register)

    def test_shipped_records_pass(self):
        register, catalog = library.check()
        self.assertEqual(catalog['editions'], [])
        self.assertTrue(all(v is None for c in register['candidates']
                            for v in c['permissions'].values()))

    def test_every_subject_is_in_the_register(self):
        register = library.read(self.root / library.REGISTER)
        self.assertEqual(len(library.subjects(self.root)), 48)
        del register['coverage']['q.repent']
        with self.assertRaisesRegex(ValueError, 'q.repent'):
            library.check_register(register, library.subjects(self.root))

    def test_refuses_without_permission_or_review(self):
        with self.assertRaisesRegex(ValueError, 'no register entry'):
            library.add(self.copy, self.root)
        for change in (dict(secondReviewer='a b'), dict(sha256='0' * 64),
                       dict(state='pending'), dict(languageReviewer='')):
            self.approve(**change)
            with self.assertRaisesRegex(ValueError, 'three different reviewers'):
                library.add(self.copy, self.root)
        self.approve()
        self.edition['uses'].append('audio')
        self.save()
        with self.assertRaisesRegex(ValueError, 'no permission for audio'):
            library.add(self.copy, self.root)
        self.assertFalse((self.root / 'library').exists())

    def test_publishes_exact_text_and_notices_changes(self):
        self.approve()
        record = library.add(self.copy, self.root)
        path, size, checksum = next(library.chapter_files(record))
        saved = json.loads((self.root / path).read_bytes())
        self.assertEqual(saved['passages'], self.chapter['passages'])
        self.assertEqual(saved['footnotes'], self.chapter['footnotes'])
        with self.assertRaisesRegex(ValueError, 'Set the revision'):
            library.check(self.root)

        def git(*args):
            return subprocess.run(['git', '-c', 'user.name=t', '-c', 'user.email=t@example.org',
                                   '-c', 'core.autocrlf=false', *args], cwd=self.root,
                                  check=True, capture_output=True, text=True).stdout.strip()
        git('init')
        git('add', 'library')
        git('commit', '-m', 'sample')
        catalog = library.read(self.root / library.CATALOG)
        catalog['revision'] = git('rev-parse', 'HEAD')
        library.write(self.root / library.CATALOG, catalog)
        library.check(self.root)

        (self.root / path).write_bytes(b'x' * size)
        with self.assertRaisesRegex(ValueError, 'changed'):
            library.check(self.root)

    def test_a_revision_keeps_the_earlier_copy(self):
        self.approve()
        first = library.add(self.copy, self.root)
        self.chapter['passages'][0]['text'] += ' Corrected.'
        self.save()
        with self.assertRaisesRegex(ValueError, 'three different reviewers'):
            library.add(self.copy, self.root)
        self.approve()
        second = library.add(self.copy, self.root)
        row = second['volumes'][0]['chapters'][0]
        old = first['volumes'][0]['chapters'][0]
        self.assertEqual(row['previous'], [{k: old[k] for k in ('title', 'bytes', 'sha256')}])

        # The first wording returns. It is current again, not an earlier copy.
        self.chapter['passages'][0]['text'] = self.chapter['passages'][0]['text'][:-11]
        self.save()
        self.approve()
        third = library.add(self.copy, self.root)
        again = third['volumes'][0]['chapters'][0]
        self.assertEqual(again['sha256'], old['sha256'])
        self.assertEqual([p['sha256'] for p in again['previous']], [row['sha256']])

    def test_an_earlier_copy_keeps_its_title_and_pictures(self):
        self.edition['uses'].append('images')
        self.chapter['passages'].append(dict(id='p2', kind='image', text='Sample', image='plan'))
        self.put('images/c1-plan.png', self.PNG)
        self.save()
        self.approve(uses=['images'])
        first = library.add(self.copy, self.root)['volumes'][0]['chapters'][0]
        self.edition['volumes'][0]['chapters'][0]['title'] = 'Corrected title'
        self.chapter['passages'][1]['image'] = 'map'
        (self.copy / 'images/c1-plan.png').unlink()
        self.put('images/c1-map.png', self.PNG + b' new')
        self.save()
        self.approve(uses=['images'])
        record = library.add(self.copy, self.root)
        old = record['volumes'][0]['chapters'][0]['previous'][0]
        self.assertEqual((old['title'], old['images']), ('Sample chapter', first['images']))
        # The earlier picture stays published with its earlier text.
        self.assertEqual({p.rsplit('/', 1)[1] for p, _, _ in library.chapter_files(record)},
                         {'c1.json', 'c1-plan.png', 'c1-map.png'})

    def test_refuses_media_without_permission(self):
        row = self.edition['volumes'][0]['chapters'][0]
        picture = dict(id='p2', kind='image', text='Sample', image='plan')
        question = dict(id='q1', text='Sample?', options=['A', 'B'], answer=0)

        def images():
            self.chapter['passages'].append(picture)
            self.put('images/c1-plan.png', self.PNG)

        def audio():
            self.edition['volumes'][0]['chapters'][0]['audio'] = dict(narrator='N', seconds=5)
            self.put('audio/c1.mp3', self.MP3)
        for use, message, change in (
                ('images', 'no permission for images', images),
                ('audio', 'no permission for audio', audio),
                ('quiz', 'no permission for quiz',
                 lambda: self.chapter.update(quiz=[question]))):
            edition, chapter = copy.deepcopy(self.edition), copy.deepcopy(self.chapter)
            change()
            self.save()
            with self.subTest(use), self.assertRaisesRegex(ValueError, message):
                library.prepare(self.copy, self.root)
            # The edition may name the use, but the register decides.
            self.edition['uses'].append(use)
            self.save()
            self.approve()
            with self.subTest(use), self.assertRaisesRegex(ValueError, f'no permission for {use}'):
                library.add(self.copy, self.root)
            self.edition, self.chapter = edition, chapter
            for path in [*self.copy.glob('images/*'), *self.copy.glob('audio/*')]:
                path.unlink()
            self.save()
        self.assertFalse((self.root / 'library').exists())
        self.assertNotIn('audio', row)

    def test_refuses_what_the_app_would_reject(self):
        def edition(**change):
            return lambda: self.edition.update(change)

        def chapter(**change):
            return lambda: self.edition['volumes'][0]['chapters'][0].update(change)

        def passage(**change):
            return lambda: self.chapter['passages'][0].update(change)

        def reference(**change):
            return passage(references=[dict(dict(printed='Sample'), **change)])

        def again():
            self.edition['volumes'].append(
                dict(chapters=[copy.deepcopy(self.edition['volumes'][0]['chapters'][0])]))
        for message, change in (
                ('empty author', edition(author=' ')),
                ("missing \\['review'\\]", lambda: self.edition.pop('review')),
                ('different reviewers', edition(review=dict(
                    content='A  b', language='a B', date='2026-01-02', scope='All'))),
                ('review: date', edition(review=dict(
                    content='A', language='B', date='2026-02-30', scope='All'))),
                ('https', edition(source='http://example.org/sample')),
                ("unknown \\['authro'\\]", edition(authro='Sample')),
                ('area or format', edition(format='lesson')),
                ('uses', edition(uses=['display', 'format'])),
                ('uses', edition(uses=['display', 'format', 'offline', 'translate'])),
                ('language', edition(language='English')),
                ('volumes', edition(volumes=[])),
                ('Not used', edition(volumes=[dict(chapters=[])])),
                ('Repeated or invalid chapter', again),
                ('subjects', chapter(subjects=[])),
                ('unknown subject', chapter(subjects=['nooh'])),
                ('level', chapter(level='easy')),
                ('empty title', chapter(title=' ')),
                ('leave out', chapter(sha256='0' * 64)),
                ('no passages', lambda: self.chapter.update(passages=[])),
                ('empty text', passage(text=' ')),
                ('kind', passage(kind='poem')),
                ('p1: image', passage(kind='image')),
                ('empty label', passage(label='')),
                ("unknown \\['refrences'\\]", passage(refrences=[])),
                ('missing .*printed', passage(references=[dict(quran='2:255')])),
                ('role', reference(role='other')),
                ('verse 2:287', reference(quran='2:287')),
                ('verse 115:1', reference(quran='115:1')),
                ('verse 2:257-255', reference(quran='2:257-255')),
                ('Hadith 3:43', reference(hadith='3:43')),
                ('Hadith 4:1', reference(hadith='4:1')),
                ('footnote n1', lambda: self.chapter.update(footnotes=dict(n1=dict(mark='1'))))):
            self.refuse(message, change)

    def test_quiz_questions_are_checked(self):
        self.edition['uses'].append('quiz')
        good = dict(id='q1', text='Sample?', options=['A', 'B'], answer=1)
        self.chapter['quiz'] = [good]
        self.save()
        _, _, [document] = library.prepare(self.copy, self.root)
        self.assertIn('* B', list(library.plain(document)))
        for message, change in (('answer', dict(answer=2)), ('answer', dict(answer=True)),
                                ('options', dict(options=['A'])), ('empty why', dict(why=''))):
            self.refuse(message, lambda: self.chapter.update(quiz=[{**good, **change}]))
        self.refuse('repeated', lambda: self.chapter.update(quiz=[good, good]))

    def test_media_files_must_match_the_chapter(self):
        self.edition['uses'] += ['images', 'audio']
        self.chapter['passages'].append(dict(id='p2', kind='image', text='Sample', image='plan'))
        self.edition['volumes'][0]['chapters'][0]['audio'] = dict(narrator='N', seconds=5)
        self.put('images/c1-plan.png', self.PNG)
        self.put('audio/c1.mp3', self.MP3)
        self.save()
        record, _, _ = library.prepare(self.copy, self.root)
        self.assertEqual(set(record['volumes'][0]['chapters'][0]['audio']),
                         {'narrator', 'seconds', 'bytes', 'sha256'})
        for name, data, message in (
                ('images/c1-plan.png', b'<html>', 'not a png'),
                ('audio/c1.mp3', b'<html>', 'not a mp3'),
                ('images/c1-other.png', self.PNG, 'Not used by this edition'),
                ('chapters/c2.json', b'{}', 'Not used by this edition')):
            path = self.copy / name
            before = path.read_bytes() if path.exists() else None
            path.write_bytes(data)
            with self.subTest(name), self.assertRaisesRegex(ValueError, message):
                library.prepare(self.copy, self.root)
            path.unlink() if before is None else path.write_bytes(before)
        (self.copy / 'images/c1-plan.png').rename(self.copy / 'images/c1-plan.jpeg')
        with self.assertRaisesRegex(ValueError, 'needs one c1-plan.png, .jpg or .webp'):
            library.prepare(self.copy, self.root)

    def test_readers_see_the_people_who_approved_it(self):
        self.edition['review']['content'] = 'Someone else'
        self.save()
        self.approve()
        with self.assertRaisesRegex(ValueError, 'reviewers readers see'):
            library.add(self.copy, self.root)
        self.edition['review']['content'] = 'C'
        self.edition['candidate'] = 'darussalam-prophets'
        self.save()
        self.approve()
        with self.assertRaisesRegex(ValueError, 'candidate differs'):
            library.add(self.copy, self.root)
        self.assertFalse((self.root / 'library').exists())

    def test_names_links_and_history_are_checked(self):
        person = dict(id='sample-person', names=dict(en='Sample', ar='تجربة'), collections=['ansar'])
        link = dict(id='sample-link', area='prophets', subjects=['nuh'], language='en',
                    title='Sample', provider='Sample', url='https://example.org',
                    review=dict(content='A', language='B', date='2026-01-02', scope='All'))
        event = dict(id='sample-event', area='prophets', certainty='disputed', source='Sample',
                     titles=dict(en='Sample'))
        relation = {**event, 'id': 'sample-relation', 'from': 'nuh', 'to': 'sample-person'}
        place = dict(event, id='sample-place', certainty='approximate',
                     latitude=21423, longitude=39826)

        def publish(**rows):
            catalog = library.read(library.ROOT / library.CATALOG)
            register = library.read(library.ROOT / library.REGISTER)
            catalog.update(rows)
            for row in [r for rows in rows.values() for r in rows]:
                register['reviews'][row['id']] = dict(
                    reference='S', edition='S', rights='S', reviewer='A', secondReviewer='B',
                    languageReviewer='C', date='2026-01-03', evidence='S', state='approved',
                    sha256=library.digest(row))
            library.write(self.root / library.CATALOG, catalog)
            library.write(self.root / library.REGISTER, register)
            library.check(self.root)
        publish(people=[person], links=[link], events=[event], relations=[relation], places=[place])
        named = dict(relation, names={'sample-person': dict(en='Sample')})
        publish(relations=[named])
        for message, rows in (
                ('no reviewed name', dict(relations=[relation])),
                ('Arabic name', dict(people=[dict(person, names=dict(en='Sample'))])),
                ('collections', dict(people=[dict(person, collections=['other'])])),
                ('people nuh: ID', dict(people=[dict(person, id='nuh')])),
                ('https', dict(links=[dict(link, url='http://example.org')])),
                ('subjects', dict(links=[dict(link, subjects=['other'])])),
                ('empty source', dict(events=[dict(event, source='')])),
                ('needs English', dict(events=[dict(event, titles=dict(ar='تجربة'))])),
                ('no passage', dict(events=[dict(event, passage='a/b/c')])),
                ('gets no marker', dict(places=[dict(place, certainty='disputed')])),
                ('position', dict(places=[dict(place, latitude=21.4)])),
                ('used twice', dict(events=[event], places=[dict(place, id='sample-event')]))):
            with self.subTest(message), self.assertRaisesRegex(ValueError, message):
                publish(**rows)
        catalog = library.read(self.root / library.CATALOG)
        catalog.update(events=[dict(event, source='Changed')], places=[], links=[], people=[],
                       relations=[])
        library.write(self.root / library.CATALOG, catalog)
        with self.assertRaisesRegex(ValueError, 'three different reviewers'):
            library.check(self.root)

    def test_rejects_lost_footnotes(self):
        before = copy.deepcopy(self.chapter)
        self.chapter['footnotes'] = {}
        self.save()
        with self.assertRaisesRegex(ValueError, 'missing footnote'):
            library.prepare(self.copy, self.root)
        self.chapter = before
        self.chapter['passages'][0]['notes'] = []
        self.save()
        with self.assertRaisesRegex(ValueError, 'never marked'):
            library.prepare(self.copy, self.root)

    def test_digest_matches_the_app(self):
        # The same record and digest are checked in test/library_test.dart.
        record = {'id': 'a', 'text': 'ሰላም “x” / \\ \n\t\x01\x7f', 'n': [1, True, None]}
        self.assertEqual(library.digest(record),
                         '56d1a6ca8f00a812b7506a23f053057838cf55c498476b10a8690dba2499640e')


if __name__ == '__main__':
    unittest.main()
