import 'package:baraka30/screens/study_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/quran_finder.dart' hide searchForm;
import 'package:baraka30/tafsir/repository.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sources extends TafsirRepository {
  @override
  Future<List<Edition>> catalog() async => const [
    Edition('Ibn Kathir', 'first', 'english', 'First edition', 'Test'),
    Edition('Al-Tabari', 'other', 'arabic', 'Second edition', 'Test'),
  ];
  @override
  Future<Reading?> read(Edition edition, Ayah ayah) async =>
      Reading(edition, '${edition.slug} ${ayah.surah}:${ayah.verse}', true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  Future<SharedPreferences> open(WidgetTester t, {String ref = '1:1'}) async {
    final p = await SharedPreferences.getInstance();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(375, 750);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          home: StudyScreen(
            initialReference: ref,
            repositoryFactory: _Sources.new,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return p;
  }

  test(
    'All study languages open, including wrapped Italian lines',
    () async {
      for (final lang in QuranLanguage.values) {
        final text = await StudyText.open(lang);
        expect(text.meaning((1, 1)), isNotEmpty, reason: lang.name);
        expect(text.meaning((114, 6)), isNotEmpty, reason: lang.name);
        if (lang == QuranLanguage.italian) {
          expect(text.meaning((3, 121)), contains('tutto ascolta'));
          expect(text.meaning((3, 122)), contains('ripongano fede'));
          expect(text.meaning((3, 153)), contains('Allora [Allah]'));
        }
      }
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets('Reader and search fit narrow screens with larger text', (
    t,
  ) async {
    await open(t, ref: '2:255');
    t.view.physicalSize = const Size(320, 675);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.tap(find.byIcon(Icons.search));
    await t.pumpAndSettle();
    await t.tap(find.text('Exact Arabic'));
    await t.enterText(find.byType(TextField), 'الرحمن');
    await t.pump(const Duration(milliseconds: 200));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('hit-1:1')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test(
    'Whole Arabic words preserve boundaries, spelling and the original display',
    () async {
      final index = (await QuranFinder.build(
        await StudyText.open(QuranLanguage.english),
      ))!;
      final found = index.find('رَبِّ', Lookup.exact);
      expect(found.any((h) => h.ref == (1, 2)), true);
      expect(found.any((h) => h.ref == (114, 1)), false);
      expect(
        index.find('رب', Lookup.arabic).any((h) => h.ref == (114, 1)),
        true,
      );
      final hit = index.find('الحمد لله رب العالمين', Lookup.exact).first;
      expect(hit.ref, (1, 2));
      expect(hit.text, arabicVerse((1, 2)));
      expect(hit.span, (0, hit.text.length));
      expect(index.find('٢ : ٢٥٥', Lookup.any).single.ref, (2, 255));
      expect(index.find('۲:۲۵۵', Lookup.any).single.ref, (2, 255));
      expect(index.find('2:287', Lookup.any), isEmpty);
      expect(index.find('ۛ', Lookup.any), isEmpty);
      expect(index.find('mercy', Lookup.translated), isNotEmpty);
      expect(
        index
            .find(
              'unique clue',
              Lookup.notes,
              note: (k) => k == '108:3' ? 'Unique clue' : null,
            )
            .single
            .ref,
        (108, 3),
      );
      expect(index.recited(['wrong', 'قل هو الله أحد الله الصمد']).first.ref, (
        112,
        1,
      ));
      final partial = index.recited(['قل هو خطأ أحد']);
      expect(partial.where((h) => h.ref == (112, 1)).first.possible, isTrue);
    },
  );
  test(
    'Global search uses only the chosen translation and excludes damaged rows',
    () async {
      final french = (await QuranFinder.build(
        await StudyText.open(QuranLanguage.french),
      ))!;
      expect(french.find('Louange à Allah', Lookup.translated).first.ref, (
        1,
        2,
      ));
      expect(french.find('ምስጋና', Lookup.translated), isEmpty);
      final am = (await QuranFinder.build(
        await StudyText.open(QuranLanguage.amharic),
      ))!;
      expect(am.find('ምስጋና', Lookup.translated).first.ref, (1, 2));
      expect(am.text.meaning((11, 82)), isNull);
    },
  );
  testWidgets('Reading stops at one chapter and changes only after a tap', (
    t,
  ) async {
    final prefs = await open(t, ref: '112:1');
    expect(find.byKey(const ValueKey('study-112:1')), findsOneWidget);
    expect(find.text('English meaning'), findsNothing);
    expect(find.byIcon(Icons.edit_note), findsNothing);
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -2300));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('study-113:1')), findsNothing);
    await t.tap(find.byKey(const ValueKey('next-surah')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('study-113:1')), findsOneWidget);
    expect(prefs.getString('reader.studied'), '113:1');
  });
  testWidgets(
    'Global search deep links to the target and preserves context above it',
    (t) async {
      final p = await open(t);
      await t.tap(find.byIcon(Icons.search));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), '٢:٢٥٥');
      await t.pump(const Duration(milliseconds: 200));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('hit-2:255')));
      await t.pumpAndSettle();
      expect(
        t.getTopLeft(find.byKey(const ValueKey('study-2:255'))).dy,
        closeTo(t.getTopLeft(find.byType(CustomScrollView).first).dy, 1),
      );
      expect(p.getString('reader.studied'), '2:255');
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 460));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('study-2:254')), findsOneWidget);
    },
  );
  testWidgets(
    'Recitation search uses Android suggestions and finds another chapter',
    (t) async {
      final messenger = t.binding.defaultBinaryMessenger;
      const channel = MethodChannel('baraka30/reader');
      messenger.setMockMethodCallHandler(channel, (c) async {
        expect(c.method, 'reciteSearch');
        return ['قل هو الله احد'];
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await open(t);
      await t.tap(find.byIcon(Icons.search));
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.mic_none_rounded));
      await t.pumpAndSettle();
      await t.tap(find.text('Start'));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('hit-112:1')), findsOneWidget);
    },
  );
  testWidgets('Tafsir switches works for the selected ayah only', (t) async {
    final prefs = await open(t, ref: '1:3');
    await t.tap(find.byKey(const ValueKey('study-1:3')));
    await t.pumpAndSettle();
    await t.tap(find.text('Tafsir'));
    await t.pumpAndSettle();
    expect(find.text('first 1:3'), findsOneWidget);
    await t.tap(find.text('Ibn Kathir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Al-Tabari').last);
    await t.pumpAndSettle();
    expect(find.text('other 1:3'), findsOneWidget);
    expect(prefs.getString('study.tafsir.1:3'), 'Al-Tabari');
    expect(prefs.getString('study.tafsir.1:4'), isNull);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('study-1:3')), findsOneWidget);
  });
}
