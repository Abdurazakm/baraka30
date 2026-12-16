import 'dart:convert';
import 'dart:io';
import 'package:baraka30/screens/local_recordings.dart';
import 'package:baraka30/services/hadith_search.dart';
import 'package:baraka30/tafsir/controller.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/offline_commentary.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter/material.dart';
import 'package:baraka30/screens/study_downloads.dart';
import 'package:baraka30/screens/passage_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';

class _FiveRepository extends TafsirRepository {
  @override
  Future<List<Edition>> catalog() async => Edition.core.reversed.toList();
  @override
  Future<Map<int, int>> sizes(Edition ed) async => {};
  @override
  Future<Map<int, int>> personalSizes(Edition ed) async => {};
  @override
  Future<Reading?> read(Edition ed, Ayah ref) async =>
      Reading(ed, '${ed.slug} · ${ref.surah}:${ref.verse}', true);
}

Widget _host(Widget child) => AppLanguageScope(
  controller: AppLanguageController(),
  child: MaterialApp(home: child),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  const edition = Edition(
    'Ibn Kathir',
    'en-tafisr-ibn-kathir',
    'english',
    'Ibn Kathir',
    'fixture',
  );
  test(
    'Open reader sees a chapter downloaded, refreshed or removed on a different screen',
    () async {
      final root = await Directory.systemTemp.createTemp('study-versions');
      addTearDown(() => root.delete(recursive: true));
      final reader = TafsirRepository(
        directory: root,
        client: MockClient((_) async => fail('offline')),
      );
      var text = 'first';
      final library = TafsirRepository(
        directory: root,
        client: MockClient(
          (_) async => http.Response(
            jsonEncode([
              {'surah': 1, 'ayah': 1, 'text': text},
            ]),
            200,
          ),
        ),
      );
      addTearDown(reader.close);
      addTearDown(library.close);
      expect(await reader.chapter(edition, 1), isNull);
      await library.chapter(edition, 1, fetch: true);
      const key = (surah: 1, verse: 1);
      expect((await reader.read(edition, key))!.text, 'first');
      text = 'second';
      await library.refreshChapter(edition, 1);
      expect((await reader.read(edition, key))!.text, 'second');
      expect((await library.sizes(edition)).keys, contains(1));
      expect(library.coverage(edition, 1), 1);
      await library.removeChapter(edition, 1);
      expect(await reader.chapter(edition, 1), isNull);
      expect(await library.sizes(edition), isEmpty);
    },
  );

  test(
    'An unavailable commentary catalog leaves no spinner and can be retried',
    () async {
      final folder = await Directory.systemTemp.createTemp('study-empty');
      addTearDown(() => folder.delete(recursive: true));
      var online = false;
      final repository = TafsirRepository(
        directory: folder,
        client: MockClient((request) async {
          if (!online) return http.Response('[]', 200);
          if (request.url.path.endsWith('editions.json')) {
            return http.Response(
              jsonEncode([
                {
                  'slug': edition.slug,
                  'name': edition.title,
                  'language_name': edition.language,
                  'source': edition.source,
                },
              ]),
              200,
            );
          }
          return http.Response('{"surah":1,"ayah":1,"text":"recovered"}', 200);
        }),
      );
      final study = StudyController(repository, (
        surah: 1,
        verse: 1,
      ), 'english');
      addTearDown(study.dispose);
      await study.load();
      expect(study.failed, isTrue);
      expect(study.loading, isFalse);
      online = true;
      await study.load(scholar: 'retired edition');
      expect(study.selected?.text, 'recovered');
      expect(study.failed, isFalse);
    },
  );

  test(
    'The bundled Tafsir index uses explicit references, with local book numbering',
    () async {
      final rows = await offlineCommentary();
      expect(rows, isNotEmpty);
      expect(rows.every((r) => r.chapterId == 65 && r.book == 0), isTrue);
      final example = rows.singleWhere((r) => r.number == 4274);
      expect(example.citations.any((c) => c.includes(1, 7)), isTrue);
      expect(example.citations.any((c) => c.includes(1, 1)), isFalse);
      expect(example.ar, isNotEmpty);
      expect(example.en, isNotEmpty);
      expect(await offlineCommentary(), same(rows));
    },
  );
  test(
    'Personal chapter copies are independent and cancellation preserves the old file',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final files = <String, String>{
        'personal-recitation-1': 'private/first',
        'personal-recitation-114': 'private/last',
      };
      messenger.setMockMethodCallHandler(PersonalAudio.channel, (call) async {
        if (call.method == 'localChapters') return [0, 1, 114, 115];
        final key = call.arguments['key'] as String;
        return switch (call.method) {
          'choose' => null,
          'find' => files[key],
          'forget' => files.remove(key) != null,
          _ => fail('Unexpected operation'),
        };
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(PersonalAudio.channel, null),
      );
      expect(await PersonalAudio.saved(), {1, 114});
      expect(await PersonalAudio.file(1, choose: true), isNull);
      expect(await PersonalAudio.file(1), 'private/first');
      await PersonalAudio.remove(114);
      expect(await PersonalAudio.file(114), isNull);
      expect(await PersonalAudio.file(1), 'private/first');
      expect(() => PersonalAudio.arguments(115), throwsRangeError);
    },
  );
  test(
    'Private commentary stays separate, rejects wrong surahs, and survives offline restart',
    () async {
      final folder = await Directory.systemTemp.createTemp('personal-tafsir');
      addTearDown(() => folder.delete(recursive: true));
      final repo = TafsirRepository(directory: folder);
      final offline = TafsirRepository(
        directory: folder,
        client: MockClient((_) async => fail('offline')),
      );
      addTearDown(repo.close);
      addTearDown(offline.close);
      for (final work in Edition.core) {
        final raw = jsonEncode([
          {'surah': 1, 'ayah': 2, 'text': work.slug},
        ]);
        await repo.importPersonal(work, 1, raw);
        await expectLater(
          repo.importPersonal(work, 2, raw),
          throwsFormatException,
        );
        await expectLater(
          repo.importPersonal(work, 1, '[]'),
          throwsFormatException,
        );
        expect((await offline.personalSizes(work)).keys, [1]);
        expect(await offline.chapter(work, 1), isNull);
      }
      for (final work in Edition.core) {
        final value = await offline.savedReading(work, (surah: 1, verse: 2));
        expect(value?.personal, isTrue);
        expect(value?.text, work.slug);
        await repo.removePersonal(work, 1);
        expect(await offline.personalChapter(work, 1), isNull);
      }
    },
  );

  testWidgets('Deep Tafsir switches all five authors at the same ayah', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      _host(
        PassageScreen(
          surah: 1,
          ayah: 3,
          tafsir: true,
          prefs: prefs,
          language: QuranLanguage.english,
          repositoryFactory: _FiveRepository.new,
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final item in [...Edition.core.skip(1), Edition.core.first]) {
      final picker = find.byKey(const ValueKey('tafsir-work'));
      await tester.ensureVisible(picker);
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item.work).last);
      await tester.pumpAndSettle();
      expect(find.text('${item.slug} · 1:3'), findsOneWidget);
      expect(prefs.getString('study.tafsir.1:3'), item.work);
      expect(prefs.containsKey('study.tafsir.1:4'), false);
    }
  });

  testWidgets('Offline downloads lists the same five authors in stable order', (
    tester,
  ) async {
    final repo = _FiveRepository();
    addTearDown(repo.close);
    await tester.pumpWidget(_host(StudyDownloads(repository: repo)));
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('download-tafsir-work'));
    expect(
      tester.widget<DropdownButton<String>>(picker).items!.map((e) => e.value),
      ['Ibn Kathir', 'Al-Tabari', "As-Sa'di", 'Al-Jalalayn', 'Al-Qurtubi'],
    );
    for (final item in Edition.core.skip(1)) {
      await tester.tap(picker);
      await tester.pumpAndSettle();
      await tester.tap(find.text(item.work).last);
      await tester.pumpAndSettle();
      expect(find.textContaining(item.slug), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
    }
  });
}
