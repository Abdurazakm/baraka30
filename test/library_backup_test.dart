import 'package:baraka30/features/library/record.dart';
import 'package:baraka30/features/library/reminders.dart';
import 'package:baraka30/features/library/store.dart';
import 'package:baraka30/features/library/subjects.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final key = LibraryRecord.keyFor('book');
  late SharedPreferences prefs;
  late LibraryShelf shelf;

  Map<String, Object> backup({
    LibraryRecord record = const LibraryRecord(
      places: {'c1': LibraryPlace('p9', .5, 9)},
      done: {'c2': '2026-01-02'},
      notes: {'c1/p1': LibraryNote('From the backup', 2)},
    ),
  }) => ReadingArchive.parse(
    ReadingArchive.encode({
      key: record.encode(),
      LibrarySettings.key: const LibrarySettings(
        languages: {LibraryArea.prophets: 'ar', LibraryArea.sahaba: 'en'},
      ).encode(),
    }),
    const {},
    const {},
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      key: const LibraryRecord(
        places: {'c1': LibraryPlace('p1', 0, 5)},
        done: {'c1': '2026-01-01'},
        bookmarks: {'c1/p1': 1},
        notes: {
          'c1/p1': LibraryNote('Older', 1),
          'c1/p2': LibraryNote('Only on this device', 1),
        },
      ).encode(),
      LibrarySettings.key: const LibrarySettings(
        languages: {LibraryArea.prophets: 'am'},
      ).encode(),
      LibraryReminders.key: '{"sahaba":600}',
    });
    prefs = await SharedPreferences.getInstance();
    shelf = LibraryShelf(prefs);
  });

  test('a backup holds library records but not reminder delivery', () {
    final saved = ReadingArchive.snapshot(prefs);
    expect(saved.keys, containsAll([key, LibrarySettings.key]));
    expect(saved.keys, isNot(contains(LibraryReminders.key)));
    expect(
      () => ReadingArchive.parse(
        ReadingArchive.encode({LibraryReminders.key: '{"sahaba":600}'}),
        const {},
        const {},
      ),
      throwsFormatException,
    );
  });

  for (final replace in [false, true]) {
    test(
      '${replace ? 'replacing' : 'merging'} keeps every mark and newest place',
      () async {
        // Read first, so a stale copy in memory would be noticed.
        expect(shelf.record('book').places['c1']!.passage, 'p1');
        for (int i = 0; i < 2; i++) {
          await ReadingArchive.merge(prefs, backup(), replace: replace);
          shelf.reloadAfterRestore();
          final record = shelf.record('book');
          expect(record.places['c1']!.passage, 'p9');
          expect(record.done.keys.toSet(), {'c1', 'c2'});
          expect(record.bookmarks.keys, ['c1/p1']);
          expect(record.notes['c1/p1']!.text, 'From the backup');
          expect(record.notes['c1/p2']!.text, 'Only on this device');
          // The existing choice wins a merge. A replacement restores it.
          expect(shelf.settings.languages, {
            LibraryArea.prophets: replace ? 'ar' : 'am',
            LibraryArea.sahaba: 'en',
          });
          expect(prefs.getString(LibraryReminders.key), '{"sahaba":600}');
          expect(prefs.containsKey(ReadingArchive.pending), isFalse);
        }
      },
    );
  }

  test('a damaged library record is refused before anything changes', () async {
    for (final bad in ['{broken', '{"version":2}']) {
      expect(
        () => ReadingArchive.parse(
          ReadingArchive.encode({key: bad}),
          const {},
          const {},
        ),
        throwsFormatException,
      );
    }
    expect(shelf.record('book').places['c1']!.passage, 'p1');
  });

  test('one damaged record does not spoil a new backup', () async {
    await prefs.setString(LibraryRecord.keyFor('other'), '{broken');
    await prefs.setString('streak.settings.v1', '{broken');
    final saved = ReadingArchive.snapshot(prefs);
    expect(saved.keys, containsAll([key, LibrarySettings.key]));
    expect(saved.keys, isNot(contains(LibraryRecord.keyFor('other'))));
    expect(
      ReadingArchive.parse(ReadingArchive.encode(saved), const {}, const {}),
      saved,
    );
    expect(
      ReadingArchive.unreadable(prefs),
      contains(LibraryRecord.keyFor('other')),
    );
    // It stays on the device, exactly as it was.
    expect(prefs.getString(LibraryRecord.keyFor('other')), '{broken');
  });
}
