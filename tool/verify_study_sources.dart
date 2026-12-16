import 'package:flutter/widgets.dart';
import 'dart:io';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';

// Explicit live smoke test. flutter test --no-pub tool/verify_study_sources.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  test(
    'Published edition catalog, Fatihah and Bukhari commentary',
    () async {
      await Quran.initialize();
      final dir = await Directory.systemTemp.createTemp('study-live');
      addTearDown(() => dir.delete(recursive: true));
      final repo = TafsirRepository(directory: dir);
      addTearDown(repo.close);
      final editions = await repo.catalog();
      expect(
        editions.map((e) => e.work).toSet(),
        containsAll([
          'Ibn Kathir',
          'Al-Tabari',
          'Al-Qurtubi',
          "As-Sa'di",
          'Al-Muyassar',
        ]),
      );
      const key = (surah: 1, verse: 1);
      final reading = await repo.read(
        editions.singleWhere((e) => e.slug == 'en-tafisr-ibn-kathir'),
        key,
      );
      expect(reading?.saved, true);
      expect(reading!.references, contains((surah: 15, verse: 87)));
      final arabic = await repo.read(
        editions.singleWhere((e) => e.slug == 'ar-tafsir-ibn-kathir'),
        key,
      );
      expect(arabic!.references, contains((surah: 15, verse: 87)));
      final english = editions.singleWhere(
        (e) => e.slug == 'en-tafisr-ibn-kathir',
      );
      await repo.chapter(english, 108, fetch: true);
      final shared = await repo.read(english, (surah: 108, verse: 2));
      expect(shared?.range, (1, 3));
      expect(await repo.words(key), hasLength(4));
      expect((await repo.annotated(key, amharic: true)).notes, isNotEmpty);
      expect((await repo.annotated(key, amharic: false)).text, isNotEmpty);
      expect((await repo.grammar(key)).first, contains('1:1:1:1'));
      expect(await repo.muslim(), hasLength(39));
      final reports = await repo.reports();
      expect(reportsFor(reports, key).map((r) => r.number), contains(4474));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
