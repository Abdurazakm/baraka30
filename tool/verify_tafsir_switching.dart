import 'dart:io';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';

// Explicit network check. Only public reference numbers are requested.
// Discard test content. No approvals or bundled copies are generated here.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  test(
    'All five Arabic sources return the selected verse and reopen offline',
    () async {
      await Quran.initialize();
      final dir = await Directory.systemTemp.createTemp('five-tafsir');
      addTearDown(() => dir.delete(recursive: true));
      final repo = TafsirRepository(directory: dir);
      addTearDown(repo.close);
      final catalog = await repo.catalog();
      final offline = TafsirRepository(
        directory: dir,
        client: MockClient((_) async => fail('Unexpected network request')),
      );
      addTearDown(offline.close);
      const passage = (surah: 2, verse: 158);
      for (final slug in [
        'en-tafsir-al-mukhtasar',
        'en-asbab-al-nuzul-by-al-wahidi',
        'tadabbur-wa-amal',
      ]) {
        final edition = catalog.singleWhere((e) => e.slug == slug);
        final value = await repo.read(edition, passage);
        expect(value?.saved, isTrue, reason: slug);
        expect(
          (await offline.savedReading(edition, passage))?.text,
          value!.text,
        );
        expect(
          value.paragraphs.join(' '),
          value.text.replaceAll(RegExp(r'\s+'), ' ').trim(),
        );
      }
      for (final muslim in [false, true]) {
        final rows = (await repo.collection(muslim: muslim))!;
        final cached = await offline.collection(
          muslim: muslim,
          cacheOnly: true,
        );
        expect(cached, rows);
        for (final r in rows) {
          final arabic = repo.original(r.number, muslim: muslim);
          if (!muslim && const {4569, 4669, 4913}.contains(r.number)) {
            expect(arabic, isNull);
          } else {
            expect(arabic, isNotEmpty, reason: 'Missing original ${r.number}');
          }
          expect(offline.original(r.number, muslim: muslim), arabic);
        }
      }
      for (final entry in Edition.core) {
        final edition = catalog.singleWhere((e) => e.slug == entry.slug);
        expect(edition.work, entry.work);
        expect(edition.language, 'arabic');
        for (final key in [(surah: 1, verse: 1), (surah: 2, verse: 255)]) {
          final value = await repo.read(edition, key);
          expect(value?.saved, isTrue, reason: '${entry.work} $key');
          expect(value!.text.trim(), isNotEmpty);
          expect((await offline.savedReading(entry, key))?.text, value.text);
          debugPrint(
            '${entry.work} ${key.surah}:${key.verse} verified online and offline',
          );
        }
        for (final surah in [1, 114]) {
          final chapter = await repo.chapter(edition, surah, fetch: true);
          expect(chapter, isNotNull, reason: '${entry.work} chapter $surah');
          expect(chapter!, isNotEmpty);
          final reopened = await offline.chapter(entry, surah);
          expect(reopened, equals(chapter));
          debugPrint(
            '${entry.work} chapter $surah · ${chapter.length} entries verified offline',
          );
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
