import 'dart:convert';
import 'dart:io';
import 'package:baraka30/screens/local_recordings.dart';
import 'package:crypto/crypto.dart';
import 'package:baraka30/tafsir/controller.dart';
import 'package:baraka30/tafsir/models.dart';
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
    'A tampered commentary catalog is rejected and can be retried',
    () async {
      final folder = await Directory.systemTemp.createTemp('study-empty');
      addTearDown(() => folder.delete(recursive: true));
      final catalog = jsonEncode([
        {
          'slug': edition.slug,
          'name': edition.title,
          'language_name': edition.language,
          'source': edition.source,
        },
      ]);
      final digest = sha256.convert(utf8.encode(catalog)).toString();
      var online = false;
      final repository = TafsirRepository(
        catalogDigest: digest,
        directory: folder,
        client: MockClient((request) async {
          if (!online) {
            return http.Response(
              catalog.replaceAll('fixture', 'tampered'),
              200,
            );
          }
          if (request.url.path.endsWith('editions.json')) {
            return http.Response(catalog, 200);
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
  test('Ignore legacy imports before and after a provider download', () async {
    final folder = await Directory.systemTemp.createTemp('study-provider');
    addTearDown(() => folder.delete(recursive: true));
    final work = Edition.core.first;
    const ayah = (surah: 1, verse: 2);
    String body(String text) => jsonEncode([
      {'surah': 1, 'ayah': 2, 'text': text},
    ]);
    final id = 'spa5k/tafsir_api@v1.2.3/tafsir/${work.slug}/1.json';
    final hash = sha256.convert(utf8.encode(id));
    final old = File('${folder.path}/study/personal/$hash.json');
    await old.parent.create(recursive: true);
    await old.writeAsString(body('Imported text'));
    final hosts = <String>[];
    final repo = TafsirRepository(
      directory: folder,
      client: MockClient((request) async {
        hosts.add(request.url.host);
        expect(request.url.scheme, 'https');
        expect(request.url.path, contains(TafsirRepository.revision));
        expect(request.url.path, endsWith('/tafsir/${work.slug}/1.json'));
        if (hosts.length == 1) return http.Response('', 503);
        return http.Response(body('Provider text'), 200);
      }),
    );
    addTearDown(repo.close);
    final offline = TafsirRepository(
      directory: folder,
      client: MockClient((_) async => fail('offline')),
    );
    addTearDown(offline.close);
    expect(await offline.savedReading(work, ayah), isNull);
    expect(await offline.sizes(work), isEmpty);
    await repo.chapter(work, 1, fetch: true);
    expect(hosts, ['cdn.jsdelivr.net', 'raw.githubusercontent.com']);
    expect((await offline.sizes(work)).keys, [1]);
    expect(offline.coverage(work, 1), 1);
    expect((await offline.read(work, ayah))?.text, 'Provider text');
    await repo.removeChapter(work, 1);
    expect(await offline.savedReading(work, ayah), isNull);
    expect(await old.readAsString(), body('Imported text'));
  });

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
    await tester.tap(find.byTooltip('About this Tafsir'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    for (final text in [
      'Quranic Universal Library · Spa5k\nv1.2.3',
      'Saved offline',
      'Ismail ibn Umar ibn Kathir\nإسماعيل بن عمر بن كثير\nDied 774 AH',
      'Independent review of this text is not finished. Ask a qualified scholar before you rely on it.',
    ]) {
      expect(
        find.descendant(of: sheet, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(find.text('Copy source'), findsNothing);
    Navigator.pop(tester.element(sheet));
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
      expect(find.textContaining(item.title), findsOneWidget);
      expect(find.text('Download'), findsOneWidget);
      expect(find.text('Import my chapter'), findsNothing);
      expect(find.byIcon(Icons.file_open_outlined), findsNothing);
      expect(find.byIcon(Icons.share), findsNothing);
    }
  });
}
