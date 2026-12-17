import 'dart:convert';
import 'dart:io';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/testing.dart';

void main() {
  setUp(
    () => SharedPreferences.setMockInitialValues({
      'journal.private': ['private'],
      'user_lat': 9.0,
      'study.saved': ['1:1'],
      'quran_bookmark': 15,
      'note.1:1': 'keep',
    }),
  );
  test(
    'archive excludes personal history and merges without overwrites',
    () async {
      final p = await SharedPreferences.getInstance();
      final exported = ReadingArchive.encode(ReadingArchive.snapshot(p));
      expect(exported, isNot(contains('private')));
      expect(exported, isNot(contains('user_lat')));
      final incoming = ReadingArchive.parse(
        ReadingArchive.encode({
          'study.saved': ['1:1', '1:2'],
          'quran_bookmark': 45,
          'note.1:1': 'replace',
          'note.1:2': 'new',
          'adhkar.saved': ['entry-000001'],
        }),
        {'1:1', '1:2'},
        {'entry-000001'},
      );
      await ReadingArchive.merge(p, incoming);
      await ReadingArchive.merge(p, incoming);
      final marks = ReadingArchive.parse(
        ReadingArchive.encode({
          'study.sections.1:1': ['mark.tafsir', 'save.hadith'],
        }),
        {'1:1'},
        {},
      );
      await ReadingArchive.merge(p, marks);
      expect(ReadingArchive.snapshot(p)['study.sections.1:1'], [
        'mark.tafsir',
        'save.hadith',
      ]);
      expect(p.getInt('quran_bookmark'), 15);
      expect(p.getString('note.1:1'), 'keep');
      expect(p.getString('note.1:2'), 'new');
      expect(p.getStringList('study.saved'), ['1:1', '1:2']);
      expect(p.getStringList('adhkar.saved'), ['entry-000001']);
      expect(p.containsKey(ReadingArchive.pending), isFalse);
    },
  );
  test(
    'rejects other settings, unknown references and invalid page ranges',
    () {
      for (final row in <Map<String, Object>>[
        {'prayer.city': 'Riyadh'},
        {'quran_bookmark': 605},
        {'note.1:9': 'unknown'},
        {
          'study.sections.1:9': ['mark.lessons'],
        },
        {
          'study.sections.1:1': ['save.unknown'],
        },
        {
          'adhkar.saved': ['unknown'],
        },
        {
          'study.saved': ['1:8'],
        },
      ]) {
        expect(
          () => ReadingArchive.parse(ReadingArchive.encode(row), {'1:1'}, {}),
          throwsFormatException,
        );
      }
    },
  );
  test(
    'interrupted restore rolls back precisely the touched keys on startup',
    () async {
      final p = await SharedPreferences.getInstance();
      await p.setString(
        ReadingArchive.pending,
        jsonEncode({
          'study.saved': ['1:1'],
          'note.1:2': null,
        }),
      );
      await p.setStringList('study.saved', ['1:1', '1:2']);
      await p.setString('note.1:2', 'interrupted');
      await ReadingArchive.recover(p);
      await ReadingArchive.recover(p);
      expect(p.getStringList('study.saved'), ['1:1']);
      expect(p.getString('note.1:2'), isNull);
      expect(p.getString('note.1:1'), 'keep');
      expect(p.containsKey(ReadingArchive.pending), false);
    },
  );
  test('local search never downloads missing reports or books', () async {
    final dir = await Directory.systemTemp.createTemp('offline-search-');
    final repo = TafsirRepository(
      directory: dir,
      client: MockClient((_) async => throw StateError('Unexpected network')),
    );
    addTearDown(() async {
      repo.close();
      await dir.delete(recursive: true);
    });
    expect(await repo.collection(muslim: false, cacheOnly: true), isNull);
    expect(await repo.collection(muslim: true, cacheOnly: true), isNull);
    expect(await repo.offlineChapters().toList(), isEmpty);
  });
}
