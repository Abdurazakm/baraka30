import 'package:baraka30/tafsir/repository.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/screens/downloads_screen.dart';
import 'dart:convert';
import 'dart:io';
import 'package:baraka30/screens/focus_reader.dart';
import 'package:baraka30/screens/passage_screen.dart';
import 'package:baraka30/screens/verse_navigation.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/widgets/madani_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineRepository extends TafsirRepository {
  @override
  Future<List<Edition>> catalog() async =>
      throw const SocketException('offline');
}

class StudyFixture extends TafsirRepository {
  static const english = Edition(
    'Ibn Kathir',
    'en-example',
    'english',
    'English edition',
    'fixture',
  );
  static const arabic = Edition(
    'Ibn Kathir',
    'ar-example',
    'arabic',
    'Arabic edition',
    'fixture',
  );
  static const missing = Edition(
    'Ibn Kathir',
    'am-example',
    'amharic',
    'Unavailable',
    'fixture',
  );
  static const other = Edition(
    'Al-Tabari',
    'other',
    'arabic',
    'Another edition',
    'fixture',
  );

  @override
  Future<List<Edition>> catalog() async => [english, arabic, missing, other];
  @override
  Future<Reading?> read(Edition edition, Ayah ayah) async =>
      edition == missing ? null : Reading(edition, 'Sample (15:87)', true);
  @override
  Future<List<WordDetail>> words(Ayah key) async => [
    (arabic: 'مثال', meaning: 'Example', latin: 'fixture'),
  ];
  @override
  Future<List<String>> grammar(Ayah key) async => [
    '1:1:1:1\tمثال\tN\tROOT:مثل',
  ];
  @override
  Future<Meaning> annotated(Ayah key, {required bool amharic}) async =>
      (text: 'Translation fixture', notes: 'Footnote fixture');
  @override
  Future<Map<int, String>?> chapter(
    Edition edition,
    int surah, {
    bool fetch = false,
    bool refresh = false,
  }) async => surah == 1 ? {1: 'Sample chapter', 2: 'Sample chapter'} : null;
  @override
  Future<List<Report>> reports() async => [
    (number: 4474, text: 'Report fixture'),
  ];
}

Widget host(Widget child) => AppLanguageScope(
  controller: AppLanguageController(),
  child: MaterialApp(home: child),
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await Quran.initialize();
  });
  test('All quarter references match the page index', () {
    final rows =
        jsonDecode(File('assets/madani/divisions.json').readAsStringSync())
            as List;
    expect(rows.length, 240);
    for (final row in rows) {
      final key = '${row[0]}:${row[1]}';
      expect(exactVerse(key)?.page, row[2], reason: key);
    }
    for (final key in ['115:1', '1:8', '0:1', '1:0', '2:', '2:1:2']) {
      expect(exactVerse(key), isNull);
    }
  });
  testWidgets('unreviewed downloads show offline availability at large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const DownloadsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('604 pages'),
      280,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('604 pages'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('independent review'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('independent review'), findsOneWidget);
    expect(find.byIcon(Icons.download), findsNothing);
  });
  testWidgets(
    'focus paper can be changed and restored without moving the page',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        host(
          FocusReader(
            initial: 1,
            preferences: p,
            highlights: const {},
            select: (_) {},
            changed: (_) => fail('page changed'),
          ),
        ),
      );
      for (final entry in {
        'Night': 'night',
        'Original paper': 'original',
      }.entries) {
        await tester.tap(find.byTooltip('Reading options'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(entry.key));
        await tester.tap(
          find.widgetWithText(CheckedPopupMenuItem<String>, entry.key),
        );
        await tester.pumpAndSettle();
        expect(p.getString('reader.paper'), entry.value);
        expect(
          find.ancestor(
            of: find.byType(MadaniPage),
            matching: find.byType(ColorFiltered),
          ),
          entry.value == 'night' ? findsOneWidget : findsNothing,
        );
      }
    },
  );
  testWidgets('Tafsir stays empty when only a meaning is available', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'quran_current_page': 16});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      host(
        PassageScreen(
          surah: 108,
          ayah: 2,
          prefs: prefs,
          language: QuranLanguage.english,
          tafsir: true,
          repositoryFactory: OfflineRepository.new,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Personal note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'private fixture');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(prefs.getString('note.108:2'), 'private fixture');
    expect(find.textContaining('No independently'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    await tester.tap(find.text('Meaning'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNWidgets(2));
    await tester.tap(find.text('Tafsir'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsOneWidget);
    for (final ref in ['108:3', '109:1']) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(prefs.getString('reader.studied'), ref);
      expect(find.textContaining('No independently'), findsOneWidget);
    }
    expect(prefs.getInt('quran_current_page'), 16);
  });
  testWidgets(
    'Study chips reflect loaded editions and references stay in app',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        host(
          PassageScreen(
            surah: 1,
            ayah: 1,
            prefs: prefs,
            language: QuranLanguage.english,
            tafsir: true,
            repositoryFactory: StudyFixture.new,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Amharic'), findsNothing);
      await tester.tap(find.text('Arabic'));
      await tester.pumpAndSettle();
      expect(find.text('Arabic edition'), findsOneWidget);
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Al-Tabari').last);
      await tester.pumpAndSettle();
      expect(find.text('English'), findsNothing);
      expect(find.text('Another edition'), findsOneWidget);
      await tester.tap(find.text('Verses & Hadith'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Report fixture'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('15:87'), findsOneWidget);
      expect(find.text('Report fixture'), findsOneWidget);
    },
  );
  testWidgets('Study tools keep the main verse and reading marker intact', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'quran_current_page': 42});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      host(
        PassageScreen(
          surah: 1,
          ayah: 1,
          prefs: prefs,
          language: QuranLanguage.english,
          tafsir: true,
          repositoryFactory: StudyFixture.new,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> open(String label) async {
      await tester.tap(find.byTooltip('Study tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await open('Compare Tafsir');
    expect(find.text('Sample (15:87)'), findsNWidgets(2));
    await tester.enterText(find.byType(TextField), 'absent');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsNWidgets(2));
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open('Word study');
    expect(find.text('Example'), findsOneWidget);
    await tester.tap(find.text('Roots & grammar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Root مثل'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open('Downloads & search');
    await tester.enterText(find.byType(TextField), 'chapter');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('1 matches'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(prefs.getInt('quran_current_page'), 42);
    expect(prefs.getString('reader.studied'), '1:1');
  });
  testWidgets('Landscape spread keeps page 603 on the right and stops at 604', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final changes = <int>[];
    await tester.pumpWidget(
      host(
        FocusReader(
          initial: 603,
          highlights: const {},
          select: (_) {},
          changed: changes.add,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Reading options'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(
        CheckedPopupMenuItem<String>,
        'Two pages in landscape',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MadaniPage), findsNWidgets(2));
    expect(
      tester.getCenter(find.byKey(const ValueKey(603))).dx,
      greaterThan(tester.getCenter(find.byKey(const ValueKey(604))).dx),
    );
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(changes, isEmpty);
    await tester.tap(find.byTooltip('Previous page'));
    await tester.pumpAndSettle();
    expect(changes.last, 601);
    await tester.tap(find.byTooltip('Zoom in'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<InteractiveViewer>(find.byType(InteractiveViewer))
          .transformationController!
          .value
          .getMaxScaleOnAxis(),
      greaterThan(1),
    );
  });
}
