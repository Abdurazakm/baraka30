import 'dart:convert';
import 'dart:io';

import 'package:baraka30/features/library/catalog.dart';
import 'package:baraka30/features/library/document.dart';
import 'package:baraka30/features/library/files.dart';
import 'package:baraka30/features/library/record.dart';
import 'package:baraka30/features/library/store.dart';
import 'package:baraka30/features/library/subjects.dart';
import 'package:baraka30/features/streak/records.dart';
import 'package:baraka30/features/streak/store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'library_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(Quran.initialize);

  group('Published catalog', () {
    test('ships empty until an edition is approved', () {
      final catalog = LibraryCatalog.parse(
        File('assets/data/library.json').readAsStringSync(),
      );
      expect(catalog.editions, isEmpty);
      expect(catalog.links, isEmpty);
      expect(catalog.people, isEmpty);
      expect(catalog.history, isEmpty);
      expect(catalog.withheld, 0);
    });

    test('keeps unapproved, changed and withdrawn editions out', () {
      final sample = SampleLibrary()..edition('one');
      expect(sample.catalog().editions.single.id, 'one');

      final none = sample.catalog(approvals: const {});
      expect(none.editions, isEmpty);
      expect(none.withheld, 1);

      // One changed letter after approval is a different, unreviewed record.
      final pins = sample.manifest;
      sample.editions.single['author'] = 'Sample author.';
      expect(sample.catalog(approvals: pins).editions, isEmpty);

      sample.withdrawn.add(sample.manifest.values.single);
      expect(sample.catalog().editions, isEmpty);
    });

    test('a withdrawn chapter removes the whole edition', () {
      final sample = SampleLibrary()..edition('one');
      final hash = sample.catalog().editions.single.chapters[1].file.hash;
      sample.withdrawn.add(hash);
      expect(sample.catalog().editions, isEmpty);
    });

    test('an approval cannot stand in for missing rights or review', () {
      for (final field in [
        'rights',
        'license',
        'source',
        'review',
        'author',
        'publisher',
        'edition',
      ]) {
        final sample = SampleLibrary();
        sample.edition('one').remove(field);
        expect(sample.catalog, throwsFormatException, reason: field);
      }
      for (final uses in [
        ['display', 'format'],
        ['display', 'offline'],
        ['format', 'offline'],
      ]) {
        final sample = SampleLibrary()..edition('one', uses: uses);
        expect(sample.catalog, throwsFormatException, reason: '$uses');
      }
      final same = SampleLibrary()
        ..edition(
          'one',
          extra: {
            'review': {
              'content': 'One person',
              'language': 'One person',
              'date': '2026-01-02',
              'scope': 'All',
            },
          },
        );
      expect(same.catalog, throwsFormatException);
    });

    test('audio and images each need their own permission', () {
      final sample = SampleLibrary();
      final sound = {
        ...sample.file('one', 'c1', 'mp3', utf8.encode('sound')),
        'narrator': 'Sample narrator',
        'seconds': 5,
      };
      sample.edition(
        'one',
        chapters: [sample.chapter('one', 'c1', audio: sound)],
      );
      expect(sample.catalog, throwsFormatException);
      sample.editions.single['uses'] = [
        'display',
        'format',
        'offline',
        'audio',
      ];
      expect(
        sample.catalog().editions.single.chapters.single.audio!.narrator,
        'Sample narrator',
      );

      final art = SampleLibrary();
      art.edition(
        'two',
        chapters: [
          art.chapter(
            'two',
            'c1',
            images: {
              'fig1': {
                'type': 'png',
                ...art.file('two', 'c1-fig1', 'png', [1, 2, 3]),
              },
            },
          ),
        ],
      );
      expect(art.catalog, throwsFormatException);
    });

    test('never substitutes another language or hides the real format', () {
      final sample = SampleLibrary()
        ..edition('short-en', format: 'short')
        ..edition('full-en')
        ..edition('tales-am', language: 'am', format: 'stories');
      final catalog = sample.catalog();
      expect(
        [
          for (final e in catalog.choices(
            LibraryArea.prophets,
            'en',
            subject: 'nuh',
          ))
            e.id,
        ],
        ['full-en', 'short-en'],
      );
      final am = catalog.choices(LibraryArea.prophets, 'am', subject: 'nuh');
      expect(am.single.format, LibraryFormat.stories);
      expect(catalog.choices(LibraryArea.prophets, 'om'), isEmpty);
      expect(
        catalog.choices(LibraryArea.prophets, 'en', subject: 'musa'),
        isEmpty,
      );
      expect(catalog.languages(LibraryArea.prophets), ['en', 'am']);
    });

    test('a family link needs two reviewed names', () {
      Map<String, Object?> link(String to, [Object? names]) => {
        'id': 'r-$to',
        'area': 'prophets',
        'certainty': 'established',
        'source': 'Sample source',
        'titles': {'en': 'Sample relation'},
        'from': 'nuh',
        'to': to,
        'names': ?names,
      };
      final sample = SampleLibrary()
        ..edition('one')
        ..relations.addAll([
          link('hud'),
          link('someone'),
          link('relative', {
            'relative': {'en': 'Sample relative'},
          }),
        ]);
      final catalog = sample.catalog();
      expect(catalog.history.map((r) => r.to), ['hud', 'relative']);
      expect(catalog.withheld, 1);
    });

    test('history needs a source, and uncertain sites get no marker', () {
      Map<String, Object?> place(String certainty) => {
        'id': 'site',
        'area': 'prophets',
        'certainty': certainty,
        'source': 'Sample source, page 1',
        'titles': {'en': 'Sample place'},
        'latitude': 21000,
        'longitude': 39000,
      };
      final good = SampleLibrary()..places.add(place('approximate'));
      expect(good.catalog().history.single.latitude, 21);
      final bad = SampleLibrary()..places.add(place('unknown'));
      expect(bad.catalog, throwsFormatException);
      final bare = SampleLibrary()
        ..places.add(place('approximate')..remove('source'));
      expect(bare.catalog, throwsFormatException);
    });
  });

  group('Subjects', () {
    test('lists the 25 prophets once each with Arabic names', () {
      expect(prophets.length, 25);
      expect(prophets.map((p) => p.id).toSet().length, 25);
      expect(prophets.map((p) => p.arabic).toSet().length, 25);
      expect(prophets.first.id, 'adam');
      expect(prophets.last.id, 'muhammad');
      expect(prophets.every((p) => libraryId(p.id)), isTrue);
    });

    test('matches the published table in the specification', () {
      final spec = File('docs/NEW_FEATURES.md').readAsStringSync();
      for (final p in prophets) {
        expect(spec, contains(p.arabic!.replaceAll(' ﷺ', '')), reason: p.id);
      }
      for (final q in essentialQuestions) {
        expect(spec, contains(q.title), reason: q.id);
      }
      for (final group in CompanionGroup.values) {
        expect(
          spec.toLowerCase(),
          contains(group.label.toLowerCase().replaceFirst(RegExp('^the '), '')),
          reason: group.name,
        );
      }
    });

    test('questions only point to topics that exist', () {
      final ids = essentialTopics.map((t) => t.id).toSet();
      for (final q in essentialQuestions) {
        expect(q.related, isNotEmpty);
        expect(ids.containsAll(q.related), isTrue, reason: q.id);
      }
      for (final section in EssentialsSection.values) {
        expect(
          section.subjects.map((s) => s.id).toSet().length,
          section.subjects.length,
        );
      }
    });
  });

  group('Chapters', () {
    LibraryDocument parse(
      List<Map<String, Object?>> passages, {
      Map<String, Object?> footnotes = const {},
      List<Map<String, Object?>> quiz = const [],
      List<String> uses = const ['display', 'format', 'offline'],
    }) {
      final sample = SampleLibrary();
      sample.edition(
        'one',
        uses: uses,
        chapters: [
          sample.chapter(
            'one',
            'c1',
            passages: passages,
            footnotes: footnotes,
            quiz: quiz,
          ),
        ],
      );
      final edition = sample.catalog().editions.single;
      final chapter = edition.chapters.single;
      return LibraryDocument.parse(
        sample.files[chapter.file.path]!,
        edition,
        chapter,
      );
    }

    Map<String, Object?> text(Object? reference) => {
      'id': 'p1',
      'kind': 'text',
      'text': 'Sample',
      'references': [reference],
    };

    test('accepts only real Quran ranges', () {
      LibraryReference at(String verses) => parse([
        text({'printed': 'Sample $verses', 'quran': verses}),
      ]).passages.single.references.single;
      expect(at('2:255').verses, (2, 255, 255));
      expect(at('2:285-286').verses, (2, 285, 286));
      expect(at('114:6').verses, (114, 6, 6));
      for (final bad in [
        '0:1',
        '115:1',
        '2:0',
        '2:287',
        '2:285-287',
        '2:5-4',
        '2',
        'x',
      ]) {
        expect(() => at(bad), throwsFormatException, reason: bad);
      }
    });

    test('separates the author’s citations from reviewed passages', () {
      final refs = parse([
        {
          'id': 'p1',
          'kind': 'text',
          'text': 'Sample',
          'references': [
            {'printed': 'Sample 1', 'quran': '1:1'},
            {'printed': 'Sample 2', 'quran': '1:2', 'role': 'related'},
            {'printed': 'Sample 3'},
            {'printed': 'Sample 4', 'hadith': '1:8'},
          ],
        },
      ]).passages.single.references;
      expect(refs.map((r) => r.role), [
        ReferenceRole.cited,
        ReferenceRole.related,
        ReferenceRole.cited,
        ReferenceRole.cited,
      ]);
      expect(refs.map((r) => r.opens), [true, true, false, true]);
      expect(
        () => parse([
          text({'quran': '1:1'}),
        ]),
        throwsFormatException,
      );
    });

    test('rejects a file from another chapter or edition', () {
      final sample = SampleLibrary()
        ..edition('one')
        ..edition('two');
      final catalog = sample.catalog();
      final one = catalog.edition('one')!, two = catalog.edition('two')!;
      final bytes = sample.files[one.chapters[0].file.path]!;
      expect(
        () => LibraryDocument.parse(bytes, one, one.chapters[1]),
        throwsFormatException,
      );
      expect(
        () => LibraryDocument.parse(bytes, two, two.chapters[0]),
        throwsFormatException,
      );
    });

    test('rejects repeated passages, unknown kinds and missing notes', () {
      Map<String, Object?> row(String id, [String kind = 'text']) => {
        'id': id,
        'kind': kind,
        'text': 'Sample',
      };
      expect(() => parse([row('p1'), row('p1')]), throwsFormatException);
      expect(() => parse([row('p1', 'advice')]), throwsFormatException);
      expect(() => parse([row('p1', 'image')]), throwsFormatException);
      expect(
        () => parse([
          {
            ...row('p1'),
            'notes': ['n1'],
          },
        ]),
        throwsFormatException,
      );
    });

    test('quiz questions need their own identifiers', () {
      Map<String, Object?> ask(String id) => {
        'id': id,
        'text': 'Sample question',
        'options': ['A', 'B'],
        'answer': 0,
      };
      final sample = SampleLibrary();
      sample.edition(
        'one',
        uses: ['display', 'format', 'offline', 'quiz'],
        chapters: [
          sample.chapter('one', 'c1', quiz: [ask('q1'), ask('q1')]),
        ],
      );
      final book = sample.catalog().editions.single;
      expect(
        () => LibraryDocument.parse(
          sample.files[book.chapters.single.file.path]!,
          book,
          book.chapters.single,
        ),
        throwsFormatException,
      );
    });

    test('a quiz appears only with permission', () {
      final quiz = [
        {
          'id': 'q1',
          'text': 'Sample question',
          'options': ['A', 'B'],
          'answer': 1,
        },
      ];
      final rows = [
        {'id': 'p1', 'kind': 'text', 'text': 'Sample'},
      ];
      expect(parse(rows, quiz: quiz).quiz, isEmpty);
      expect(
        parse(
          rows,
          quiz: quiz,
          uses: ['display', 'format', 'offline', 'quiz'],
        ).quiz.single.answer,
        1,
      );
    });
  });

  group('Reader records', () {
    late SharedPreferences prefs;
    late LibraryShelf shelf;
    late LibraryEdition book;
    late LibraryCatalog catalog;
    late DateTime now;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      now = DateTime(2026, 3, 10, 9);
      LibraryShelf.clock = () => now;
      StreakStore.clock = () => now;
      StreakStore.deliver = (_) async => true;
      StreakStore(prefs).start();
      shelf = LibraryShelf(prefs);
      catalog =
          (SampleLibrary()
                ..edition('full')
                ..edition('short', format: 'short'))
              .catalog();
      book = catalog.edition('full')!;
    });
    tearDown(() {
      LibraryShelf.clock = DateTime.now;
      StreakStore.clock = DateTime.now;
    });

    test('resumes the exact edition, chapter and passage', () async {
      await shelf.choose(catalog.edition('short')!, subject: 'nuh');
      expect(
        shelf
            .preferred(catalog, LibraryArea.prophets, 'en', subject: 'nuh')!
            .id,
        'short',
      );
      await shelf.remember('full', 'c2', 'p5', .25);
      now = now.add(const Duration(minutes: 1));
      await shelf.remember('short', 'c3', 'p2', .5);
      expect(shelf.latest(catalog)!.id, 'short');
      expect(shelf.start(catalog.edition('short')!).id, 'c3');
      expect(shelf.start(book).id, 'c2');
      final place = shelf.record('full').places['c2']!;
      expect((place.passage, place.fraction), ('p5', .25));
      // Two editions never share a position.
      expect(shelf.record('full').places.containsKey('c3'), isFalse);
    });

    test('finishing a chapter counts once and can be undone', () async {
      await shelf.finish(book, 'c1');
      now = now.add(const Duration(hours: 1));
      await shelf.finish(book, 'c1');
      expect(shelf.record('full').done, {'c1': '2026-03-10'});
      expect(shelf.progress(book), closeTo(1 / 3, .001));
      expect(
        StreakStore(prefs).day('2026-03-10').activities,
        contains(StreakActivity.prophets),
      );
      await shelf.unfinish(book, 'c1');
      expect(shelf.record('full').done, isEmpty);
      expect(StreakStore(prefs).day('2026-03-10').activities, isEmpty);
    });

    test('a correction finds its own day after travel', () async {
      await shelf.finish(book, 'c1');
      now = now.add(const Duration(days: 2));
      await shelf.finish(book, 'c1');
      // The phone now reports another local date for the same moment.
      now = now.subtract(const Duration(days: 1));
      await shelf.unfinish(book, 'c1');
      final streak = StreakStore(prefs);
      expect(streak.day('2026-03-12').active, isFalse);
      expect(streak.day('2026-03-10').active, isTrue, reason: 'An earlier day');
    });

    test('a finished session leaves the chapter open', () async {
      await shelf.session(book, 'c1');
      expect(shelf.record('full').done, isEmpty);
      expect(shelf.sessionDone(book, 'c1'), isTrue);
      expect(shelf.sessionDone(book, 'c2'), isFalse);
    });

    test('marks, notes and bookmarks stay with their edition', () async {
      const text = 'Sample passage for marks';
      final key = passageKey('c1', 'p2');
      await shelf.highlight('full', key, 0, 'Sample');
      await shelf.highlight('full', key, 0, 'Sample passage');
      await shelf.highlight('full', key, 2, 'mple');
      final marks = shelf.record('full').highlights[key]!;
      expect(marks.single.text, 'Sample passage');
      expect(marks.single.within(text), (0, 14));
      expect(marks.single.within('A Sample passage moved'), (2, 16));
      expect(marks.single.within('Other words'), isNull);
      await shelf.note('full', key, ' My note ');
      await shelf.bookmark('full', key, true);
      expect(shelf.record('full').notes[key]!.text, 'My note');
      expect(shelf.record('short').notes, isEmpty);
      await shelf.note('full', key, '  ');
      await shelf.bookmark('full', key, false);
      await shelf.removeHighlight('full', key, 0);
      final record = shelf.record('full');
      expect(record.notes, isEmpty);
      expect(record.bookmarks, isEmpty);
      expect(record.highlights, isEmpty);
    });

    test('one damaged record does not hide other books', () async {
      await shelf.remember('short', 'c1', 'p1', 0);
      await prefs.setString(LibraryRecord.keyFor('full'), '{broken');
      expect(shelf.latest(catalog)!.id, 'short');
      expect(() => shelf.record('full'), throwsA(isA<FormatException>()));
      // The damaged text is not overwritten by a later action.
      await expectLater(
        shelf.remember('full', 'c1', 'p1', 0),
        throwsA(isA<FormatException>()),
      );
      expect(prefs.getString(LibraryRecord.keyFor('full')), '{broken');
    });

    test('damaged reading options fall back and can be repaired', () async {
      await prefs.setString(LibrarySettings.key, '{broken');
      expect(shelf.settings.links, isTrue);
      expect(shelf.language(LibraryArea.prophets, 'en'), 'en');
      expect(shelf.preferred(catalog, LibraryArea.prophets, 'en'), isNotNull);
      await shelf.configure((s) => s.copy(links: false));
      expect(shelf.settings.links, isFalse);
      expect(
        LibraryArchive.valid(
          LibrarySettings.key,
          prefs.get(LibrarySettings.key),
        ),
        isTrue,
      );
    });

    test('backups keep the newest place and every private mark', () {
      const a = LibraryRecord(
        places: {'c1': LibraryPlace('p1', 0, 5)},
        done: {'c1': '2026-03-01'},
        bookmarks: {'c1/p1': 1},
        notes: {'c1/p1': LibraryNote('Old', 1)},
        highlights: {
          'c1/p1': [LibraryHighlight(0, 'One', 1)],
        },
      );
      const b = LibraryRecord(
        places: {'c1': LibraryPlace('p9', .5, 9)},
        done: {'c2': '2026-03-02'},
        notes: {'c1/p1': LibraryNote('New', 2)},
        highlights: {
          'c1/p1': [
            LibraryHighlight(0, 'One', 1),
            LibraryHighlight(9, 'Two', 1),
          ],
        },
      );
      final key = LibraryRecord.keyFor('full');
      expect(LibraryArchive.owns(key), isTrue);
      expect(LibraryArchive.owns('shelf.reminders'), isFalse);
      expect(LibraryArchive.owns('shelf.v1.Not valid'), isFalse);
      for (final replace in [true, false]) {
        final merged = LibraryRecord.decode(
          LibraryArchive.combine(key, a.encode(), b.encode(), replace: replace),
        );
        expect(merged.places['c1']!.passage, 'p9');
        expect(merged.done.keys.toSet(), {'c1', 'c2'});
        expect(merged.bookmarks.keys, ['c1/p1']);
        expect(merged.notes['c1/p1']!.text, 'New');
        expect(merged.highlights['c1/p1']!.length, 2);
      }
      expect(LibraryArchive.valid(key, '{"version":1}'), isTrue);
      expect(LibraryArchive.valid(key, '{"version":2}'), isFalse);
      expect(LibraryArchive.valid(key, 5), isFalse);
      expect(
        LibraryArchive.valid(
          LibrarySettings.key,
          const LibrarySettings(links: false).encode(),
        ),
        isTrue,
      );
    });
  });

  group('Saved files', () {
    late Directory root;
    late SampleLibrary sample;
    setUp(() {
      root = Directory.systemTemp.createTempSync('baraka_library_test');
      sample = SampleLibrary()..edition('one');
    });
    tearDown(() => root.deleteSync(recursive: true));

    test('a saved chapter opens without a connection', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single;
      expect(await files.saved(book.chapters.first.reading), isFalse);
      await files.chapter(book, book.chapters.first);
      expect(await files.saved(book.chapters.first.reading), isTrue);
      sample.offline = true;
      final again = sample.open(root);
      final doc = await again.chapter(book, book.chapters.first);
      expect(doc.passages.length, 12);
      await expectLater(
        again.chapter(book, book.chapters[1]),
        throwsA(isA<SocketException>()),
      );
    });

    test('damaged and changed files are never shown', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single, c = book.chapters.first;
      await files.chapter(book, c);
      final saved = files.store.file(files.store.items[c.file.path]!);
      final bytes = await saved.readAsBytes();
      await saved.writeAsBytes([...bytes]..[20] ^= 1);
      sample.offline = true;
      await expectLater(files.chapter(book, c), throwsA(anything));

      sample
        ..offline = false
        ..files[c.file.path] = utf8.encode('{"changed":true}');
      await expectLater(files.chapter(book, c), throwsA(anything));
      expect(await files.local(c.file), isNull);
    });

    test('pauses, resumes and reports every state', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single;
      final pack = LibraryPack.reading('one', book.chapters);
      final states = <TransferState>{};
      files.addListener(() {
        states.add(files.state(pack));
        if (sample.requests.length == 1) files.pause(pack);
      });
      sample.offline = true;
      await files.save(pack);
      expect(files.state(pack), TransferState.failed);
      sample.offline = false;
      await files.save(pack);
      final kept = await files.savedBytes(pack);
      await files.save(pack);
      expect(files.state(pack), TransferState.done);
      expect(await files.savedBytes(pack), pack.bytes);
      expect(kept, lessThanOrEqualTo(pack.bytes));
      // Finished files were not fetched again.
      expect(sample.requests.length, book.chapters.length);
      expect(states, contains(TransferState.running));
      await files.remove(pack);
      expect(await files.savedBytes(pack), 0);
    });

    test('removing files keeps the reader’s own records', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final shelf = LibraryShelf(prefs);
      final files = sample.open(root);
      final book = files.catalog.editions.single;
      final pack = LibraryPack.reading('one', book.chapters);
      await files.save(pack);
      await shelf.remember('one', 'c1', 'p3', .1);
      await shelf.note('one', 'c1/p3', 'Mine');
      await files.remove(pack);
      expect(shelf.record('one').places['c1']!.passage, 'p3');
      expect(shelf.record('one').notes['c1/p3']!.text, 'Mine');
    });

    test('an approved earlier copy stays readable until replaced', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single, old = book.chapters.first;
      await files.chapter(book, old);

      final next = SampleLibrary();
      next.files.addAll(sample.files);
      next.edition(
        'one',
        chapters: [
          next.chapter(
            'one',
            'c1',
            marker: ' corrected',
            previous: [
              {
                'title': old.title,
                'bytes': old.file.bytes,
                'sha256': old.file.hash,
              },
            ],
          ),
        ],
      );
      next.offline = true;
      final updated = next.open(root);
      final edition = updated.catalog.editions.single;
      final chapter = edition.chapters.single;
      final before = await updated.chapter(edition, chapter);
      expect(before.passages.first.text, isNot(contains('corrected')));
      next.offline = false;
      final after = await updated.chapter(edition, chapter);
      expect(after.passages.first.text, contains('corrected'));
      expect(await updated.local(old.file), isNull);

      // A withdrawn earlier copy is not a fallback.
      next.withdrawn.add(old.file.hash);
      expect(next.catalog().editions.single.chapters.single.previous, isEmpty);
    });

    const pictures = ['display', 'format', 'offline', 'chapters', 'images'];
    List<Map<String, Object?>> drawn(String image) => [
      {'id': 'p1', 'kind': 'text', 'text': 'Sample text'},
      {
        'id': 'p2',
        'kind': 'image',
        'text': 'Sample description',
        'image': image,
      },
    ];
    Map<String, Object?> image(SampleLibrary s, String key, [int extra = 0]) =>
        {
          key: {
            'type': 'png',
            ...s.file('one', 'c1-$key', 'png', [
              ...SampleLibrary.picture,
              for (int i = 0; i < extra; i++) i,
            ]),
          },
        };

    test('an earlier copy keeps its own title and pictures', () async {
      final first = SampleLibrary();
      final old = first.chapter(
        'one',
        'c1',
        title: 'First title',
        passages: drawn('plan'),
        images: image(first, 'plan'),
      );
      first.edition('one', uses: pictures, chapters: [old]);
      final before = first.open(root);
      final book = before.catalog.editions.single;
      await before.save(LibraryPack.reading('one', book.chapters));

      final next = SampleLibrary()..files.addAll(first.files);
      next.edition(
        'one',
        uses: pictures,
        chapters: [
          next.chapter(
            'one',
            'c1',
            title: 'Corrected title',
            passages: drawn('map'),
            images: image(next, 'map', 3),
            previous: [SampleLibrary.earlier(old)],
          ),
        ],
      );
      next.offline = true;
      final files = next.open(root);
      await files.sweep();
      final edition = files.catalog.editions.single;
      final chapter = edition.chapters.single;
      final kept = await files.chapter(edition, chapter);
      expect(kept.copy.title, 'First title');
      expect(await files.media(kept.copy.images['plan']!), isNotEmpty);

      // The new words alone do not make the old pictures unnecessary.
      next.offline = false;
      final now = await files.chapter(edition, chapter);
      expect(now.copy.title, 'Corrected title');
      expect(await files.saved(kept.copy.reading), isTrue);
      await files.save(LibraryPack.reading('one', edition.chapters));
      expect(await files.local(kept.copy.file), isNull);
      expect(await files.local(kept.copy.images['plan']!), isNull);
      expect(await files.saved(chapter.reading), isTrue);
    });

    test('a wording that returns is never removed as an old one', () async {
      final s = SampleLibrary();
      final a = s.chapter('one', 'c1', passages: drawn('plan'));
      final b = s.chapter('one', 'c1', marker: ' other');
      s.edition(
        'one',
        uses: pictures,
        chapters: [
          s.chapter(
            'one',
            'c1',
            passages: drawn('plan'),
            images: image(s, 'plan'),
            previous: [
              {...SampleLibrary.earlier(b), 'images': image(s, 'plan')},
              SampleLibrary.earlier(a),
            ],
          ),
        ],
      );
      final files = s.open(root);
      final book = files.catalog.editions.single, c = book.chapters.single;
      expect(c.previous.map((r) => r.file.hash), [b['sha256']]);
      expect(c.retired.map((f) => f.hash), [b['sha256']]);
      final pack = LibraryPack.reading('one', book.chapters);
      await files.save(pack);
      expect(files.state(pack), TransferState.done);
      await files.chapter(book, c);
      expect(await files.savedBytes(pack), pack.bytes);
    });

    test('an update that cannot be opened keeps the working copy', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single, old = book.chapters.first;
      await files.chapter(book, old);

      final next = SampleLibrary()..files.addAll(sample.files);
      final broken = next.file(
        'one',
        'c1',
        'json',
        utf8.encode('{"version":2}'),
      );
      next.edition(
        'one',
        chapters: [
          {
            'id': 'c1',
            'title': old.title,
            'subjects': ['nuh'],
            'words': 10,
            ...broken,
            'previous': [
              {
                'title': old.title,
                'bytes': old.file.bytes,
                'sha256': old.file.hash,
              },
            ],
          },
        ],
      );
      final updated = next.open(root);
      final edition = updated.catalog.editions.single;
      final chapter = edition.chapters.single;
      for (int i = 0; i < 2; i++) {
        final doc = await updated.chapter(edition, chapter);
        expect(doc.passages.length, 12);
        await updated.save(LibraryPack.reading('one', edition.chapters));
        expect(await updated.local(old.file), isNotNull);
      }
    });

    test('a damaged file of the right size is not listed as saved', () async {
      final book = sample.open(root).catalog.editions.single;
      final pack = LibraryPack.reading('one', book.chapters);
      await sample.open(root).save(pack);
      final files = sample.open(root);
      final path = files.store.file(
        files.store.items[book.chapters.first.file.path]!,
      );
      final bytes = await path.readAsBytes();
      await path.writeAsBytes([...bytes]..[20] ^= 1);
      expect(await files.savedBytes(pack), pack.bytes - bytes.length);
      expect(files.changes, 1);
      await files.save(pack);
      expect(await files.savedBytes(pack), pack.bytes);
    });

    test('files that are no longer listed are cleared away', () async {
      final files = sample.open(root);
      final book = files.catalog.editions.single;
      final pack = LibraryPack.reading('one', book.chapters);
      await files.save(pack);
      final other = File('${root.path}/library/assets/other.txt')
        ..createSync(recursive: true);
      final stale = File('${root.path}/library/library/one/old/c1.json')
        ..createSync(recursive: true);
      await files.sweep();
      expect(stale.existsSync(), isFalse);
      // Nothing outside the library folder is touched.
      expect(other.existsSync(), isTrue);
      expect(await files.savedBytes(pack), pack.bytes);

      // A withdrawal also removes the copy on the device.
      sample.withdrawn.add(book.chapters.first.file.hash);
      final withdrawn = sample.open(root);
      expect(withdrawn.catalog.editions, isEmpty);
      await withdrawn.sweep();
      expect(
        Directory(
          '${root.path}/library/library',
        ).listSync(recursive: true).whereType<File>(),
        isEmpty,
      );
    });

    test('a complete collection follows its subjects and permissions', () {
      final books = SampleLibrary()
        ..edition(
          'divided',
          chapters: [
            for (final (id, who) in const [('a', 'nuh'), ('b', 'hud')])
              sample.chapter('divided', id, subjects: [who]),
          ],
        )
        ..edition(
          'whole',
          uses: const ['display', 'format', 'offline'],
          chapters: [
            for (final (id, who) in const [('a', 'nuh'), ('b', 'salih')])
              sample.chapter('whole', id, subjects: [who]),
          ],
        )
        ..edition('arabic', language: 'ar');
      final catalog = books.catalog();
      List<String> ids(String language, {Set<String>? subjects}) {
        final pack = LibraryPack.collection(
          catalog,
          LibraryArea.prophets,
          language,
          'all',
          subjects: subjects,
        );
        return [
          for (final edition in catalog.editions)
            for (final chapter in edition.chapters)
              if (pack.files.any((f) => f.path == chapter.file.path))
                '${edition.id}/${chapter.id}',
        ];
      }

      // Everything in the chosen language, and never another language.
      expect(ids('en'), ['divided/a', 'divided/b', 'whole/a', 'whole/b']);
      expect(ids('ar'), ['arabic/c1', 'arabic/c2', 'arabic/c3']);
      expect(ids('am'), isEmpty);
      // A work that may not be divided is saved complete or not at all.
      expect(ids('en', subjects: {'nuh'}), ['divided/a', 'whole/a', 'whole/b']);
      expect(ids('en', subjects: {'hud'}), ['divided/b']);
    });

    test('audio is a separate download', () async {
      final s = SampleLibrary();
      final sound = {
        ...s.file('one', 'c1', 'mp3', utf8.encode('sample sound')),
        'narrator': 'Sample narrator',
        'seconds': 5,
      };
      s.edition(
        'one',
        uses: ['display', 'format', 'offline', 'audio'],
        chapters: [s.chapter('one', 'c1', audio: sound)],
      );
      final files = s.open(root);
      final book = files.catalog.editions.single;
      final text = LibraryPack.reading('one', book.chapters);
      final audio = LibraryPack.audio('one', book.chapters);
      await files.save(text);
      expect(await files.savedBytes(audio), 0);
      await files.save(audio);
      expect(await files.savedBytes(audio), audio.bytes);
    });
  });

  test('the publishing tool and the app agree on a digest', () {
    // The same record and digest are checked in tool/test_library.py.
    expect(
      LibraryCatalog.digest({
        'id': 'a',
        'text': 'ሰላም “x” / \\ \n\t\x01\x7f',
        'n': [1, true, null],
      }),
      '56d1a6ca8f00a812b7506a23f053057838cf55c498476b10a8690dba2499640e',
    );
  });

  test('every published chapter opens', () {
    final catalog = LibraryCatalog.parse(
      File(LibraryCatalog.asset).readAsStringSync(),
    );
    for (final edition in catalog.editions) {
      for (final chapter in edition.chapters) {
        LibraryDocument.parse(
          File(chapter.file.path).readAsBytesSync(),
          edition,
          chapter,
        );
      }
    }
    expect(catalog.withheld, 0);
  });
}
