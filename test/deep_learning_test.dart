import 'package:baraka30/screens/passage_screen.dart';
import 'package:baraka30/screens/study_notebook.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/quran_finder.dart';
import 'package:baraka30/tafsir/controller.dart';
import 'package:baraka30/tafsir/learning.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/navigation.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Study extends TafsirRepository {
  final calls = <(String, Ayah), int>{};
  @override
  Future<List<Edition>> catalog() async => [
    ...Edition.core,
    for (final (work, slug) in [
      ('Al-Mukhtasar', 'summary'),
      ('Al-Wahidi · Asbab al-Nuzul', 'context'),
      ("Tadabbur wa ‘Amal", 'practice'),
    ])
      Edition(work, slug, 'english', work, 'test'),
    const Edition('Ibn Kathir', 'missing', 'french', 'Blank', 'test'),
  ];
  @override
  Future<Reading?> read(Edition ed, Ayah a) async {
    calls.update((ed.slug, a), (n) => n + 1, ifAbsent: () => 1);
    return Reading(
      ed,
      ed.slug == 'missing' ? '  ' : '${ed.slug} for ${a.surah}:${a.verse}',
      true,
    );
  }

  @override
  Future<List<Report>> reports() async => [
    (number: 4495, text: 'Provider report (2:158)'),
    (number: 4496, text: 'Different verse (2:159)'),
  ];
}

Widget _host(Widget screen) => AppLanguageScope(
  controller: AppLanguageController(),
  child: MaterialApp(theme: ThemeData.dark(), home: screen),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(Quran.initialize);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const a = (surah: 2, verse: 158);
  test(
    'Topic matches retain complete source lines and avoid inferring rulings',
    () {
      const line = 'وَاخْتَلَفَ الْفُقَهَاءُ فِي الْقِيَاسِ';
      final r = Reading(Edition.core.last, '$line\nثم قال', true);
      expect(r.topics['Qiyas'], [line]);
      expect(r.topics['Fiqh'], [line]);
      expect(r.topics['Language'], isNull);
    },
  );
  test('Very long entries preserve every word and heading', () {
    final raw =
        'القول في تأويل\n\n${"قال أهل العلم. " * 7200}\n\n${"a" * 600} 🕌';
    final blocks = studyParagraphs(raw);
    expect(blocks.length, greaterThan(180));
    expect(blocks.join(' '), raw.replaceAll(RegExp(r'\s+'), ' '));
    expect(validProse('n/a'), false);
    expect(validProse('  '), false);
  });
  test('Cached work switches are synchronous and scoped to an ayah', () async {
    final repo = _Study();
    final c = StudyController(repo, a, 'arabic');
    addTearDown(c.dispose);
    await c.load();
    expect(c.languages, ['arabic']);
    final original = c.selected;
    await c.load(scholar: 'Al-Tabari');
    final pending = c.load(scholar: 'Ibn Kathir');
    expect(c.selected, same(original));
    await pending;
    expect(repo.calls[(Edition.core.first.slug, a)], 1);
    await c.load(target: (surah: 2, verse: 159));
    expect(c.selected!.text, endsWith('2:159'));
  });
  test('Related verses come only from the selected commentary', () {
    const verse = (surah: 2, verse: 255);
    expect(relatedPassages(verse, null), isEmpty);
    final work = Edition.core.first;
    final reading = Reading(work, 'See (2:255) and (3:2).', true);
    expect(relatedPassages(verse, reading), {(surah: 3, verse: 2): work.title});
  });
  testWidgets('Seven sections keep the ayah and display provider evidence', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      _host(
        PassageScreen(
          surah: 2,
          ayah: 158,
          prefs: prefs,
          language: QuranLanguage.english,
          tafsir: true,
          repositoryFactory: _Study.new,
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> show(StudySection s) async {
      await tester.tap(find.byTooltip('Study sections'));
      await tester.pumpAndSettle();
      final row = find.byKey(ValueKey('section-${s.name}'));
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(prefs.getString('reader.studied'), '2:158');
      expect(find.byType(ScholarBar), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    for (final s in StudySection.values) {
      await show(s);
      if (s == StudySection.meaning) {
        expect(find.text('summary for 2:158'), findsOneWidget);
      }
      if (s == StudySection.scholars) {
        await tester.tap(find.text('Al-Tabari'));
        await tester.pumpAndSettle();
        expect(find.textContaining('speakers behind'), findsOneWidget);
      }
      if (s == StudySection.hadith) {
        expect(find.textContaining('Hadith #4495'), findsOneWidget);
        expect(find.textContaining('#4496'), findsNothing);
        await tester.tap(find.byTooltip('Save section'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Highlight section'));
        await tester.pumpAndSettle();
      }
      if (s == StudySection.lessons) {
        expect(find.text('practice for 2:158'), findsOneWidget);
      }
    }
    final marks = SectionMarks(prefs, '2:158');
    expect(marks.has(StudySection.hadith), isTrue);
    expect(marks.has(StudySection.hadith, highlight: true), isTrue);
    expect(marks.has(StudySection.lessons), isFalse);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('practice for 2:159'), findsOneWidget);
    expect(find.text('practice for 2:158'), findsNothing);
    final text = await StudyText.open(QuranLanguage.english);
    await tester.pumpWidget(
      _host(StudyNotebook(prefs: prefs, text: text, practice: false)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hadith & reports'), findsOneWidget);
  });
  testWidgets(
    'Narrow dark reading with enlarged system text keeps the shelf pinned',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        _host(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.8),
            ),
            child: PassageScreen(
              surah: 2,
              ayah: 282,
              prefs: prefs,
              language: QuranLanguage.english,
              tafsir: true,
              repositoryFactory: _Study.new,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final bar = find.byType(ScholarBar);
      final pos = tester.getTopLeft(bar);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(bar), pos);
      expect(tester.takeException(), isNull);
    },
  );
}
