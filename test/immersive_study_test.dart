import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'dart:io';
import 'package:baraka30/widgets/reader_overlay.dart';
import 'package:baraka30/widgets/edition_page.dart';
import 'package:baraka30/tafsir/controller.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_flutter/quran_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  testWidgets(
    'Taps only toggle chrome. Holding highlights until actions finish.',
    (tester) async {
      final done = Completer<void>();
      final calls = <String>[];
      final haptics = <dynamic>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        },
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReaderOverlay(
              paper: Paper.cream,
              top: const Text('top'),
              bottom: const Text('bottom'),
              actions: (ref) {
                calls.add(ref);
                return done.future;
              },
              canvas: (selected, hold) => EditionPage(
                edition: 'test',
                number: 1,
                aspectRatio: 1,
                artwork: const ColoredBox(color: Colors.white),
                regions: const [
                  VerseRegion('1:1', Rect.fromLTWH(.2, .2, .6, .6)),
                ],
                highlighted: selected,
                options: hold,
              ),
            ),
          ),
        ),
      );
      final page = find.byType(EditionPage);
      final before = tester.getRect(page);
      await tester.pump(const Duration(milliseconds: 1799));
      expect(find.text('top').hitTestable(), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('bottom').hitTestable(), findsNothing);
      expect(tester.getRect(page), before);
      await tester.tap(page);
      await tester.pumpAndSettle();
      expect(find.text('top').hitTestable(), findsOneWidget);
      await tester.tapAt(const Offset(15, 200));
      await tester.pumpAndSettle();
      expect(find.text('top').hitTestable(), findsNothing);
      expect(calls, isEmpty);
      await tester.longPress(page);
      await tester.pump();
      expect(calls, ['1:1']);
      expect(haptics, ['HapticFeedbackType.mediumImpact']);
      expect(tester.widget<EditionPage>(page).highlighted, '1:1');
      done.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<EditionPage>(page).highlighted, isNull);
      expect(find.text('top').hitTestable(), findsNothing);
    },
  );

  test(
    'catalog language, missing verses, stale responses and offline reuse',
    () async {
      final dir = await Directory.systemTemp.createTemp('study-fixture');
      addTearDown(() => dir.delete(recursive: true));
      const ayah = (surah: 1, verse: 1);
      final slow = Completer<http.Response>();
      final started = Completer<void>();
      final catalog = jsonEncode([
        for (final (slug, lang) in [
          ('en-tafisr-ibn-kathir', 'english'),
          ('ar-tafsir-ibn-kathir', 'arabic'),
          ('ur-tafseer-ibn-e-kaseer', 'urdu'),
          ('ar-tafsir-al-tabari', 'arabic'),
          ('fr-tafsir-as-saadi', 'persian'),
        ])
          {
            'slug': slug,
            'language_name': lang,
            'name': slug,
            'source': 'fixture',
          },
      ]);
      final digest = sha256.convert(utf8.encode(catalog)).toString();
      final client = MockClient((req) async {
        final path = req.url.path;
        if (path.endsWith('editions.json')) {
          return http.Response(catalog, 200);
        }
        if (path.contains('ur-tafseer')) return http.Response('', 404);
        if (path.contains('ar-tafsir-ibn')) {
          return http.Response(
            '{"surah":1,"ayah":2,"text":"wrong verse"}',
            200,
          );
        }
        if (path.contains('tabari')) {
          started.complete();
          return slow.future;
        }
        return http.Response(
          '{"surah":1,"ayah":1,"text":"fixture (15:87)"}',
          200,
        );
      });
      final repo = TafsirRepository(
        client: client,
        directory: dir,
        catalogDigest: digest,
      );
      final state = StudyController(repo, ayah, 'english');
      addTearDown(state.dispose);
      await state.load();
      expect(state.languages, ['english']);
      expect(state.selected!.saved, isTrue);
      expect(state.selected!.references, contains((surah: 15, verse: 87)));
      final pending = state.load(scholar: 'Al-Tabari');
      await started.future;
      await state.load(scholar: "As-Sa'di");
      slow.complete(http.Response('{"surah":1,"ayah":1,"text":"late"}', 200));
      await pending;
      expect(state.languages, ['persian']);
      final offline = TafsirRepository(
        catalogDigest: digest,
        directory: dir,
        client: MockClient((_) async => fail('cache missed')),
      );
      addTearDown(offline.close);
      final editions = await offline.catalog();
      expect(
        (await offline.read(editions.first, ayah))!.text,
        'fixture (15:87)',
      );
    },
  );
  test('citation bounds, ranges and Bukhari numbering', () {
    expect(citations('[الْحِجْرِ: ٨٧]'), contains((surah: 15, verse: 87)));
    expect(
      citations('sample (7:199-200) (1:8) (0:1) (115:1) (7:199)').length,
      2,
    );
    expect(
      reportsFor([(number: 4475, text: 'fixture (1.7)')], (surah: 1, verse: 7)),
      hasLength(1),
    );
  });
  test(
    'Chapter ranges stop across gaps and reject duplicate or foreign entries',
    () {
      final rows = [
        for (final n in [1, 2, 4]) {'surah': 2, 'ayah': n, 'text': 'sample'},
      ];
      final book = decodeStudyChapter(rows, 2, 286);
      expect(sharedRange(book, 2), (1, 2));
      expect(sharedRange(book, 4), (4, 4));
      expect(
        () => decodeStudyChapter([...rows, rows.first], 2, 286),
        throwsFormatException,
      );
      expect(() => decodeStudyChapter(rows, 3, 200), throwsFormatException);
      expect(
        () => decodeWords(
          {
            'verse': {'verse_key': '2:2', 'words': []},
          },
          (surah: 2, verse: 1),
        ),
        throwsFormatException,
      );
    },
  );
}
