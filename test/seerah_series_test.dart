import 'package:baraka30/screens/learning_tools.dart';
import 'package:baraka30/services/seerah_prompts.dart';
import 'package:baraka30/services/seerah_evidence.dart';
import 'package:baraka30/services/seerah_context.dart';
import 'dart:io';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/services/seerah_episodes.dart';
import 'package:baraka30/services/seerah_series.dart';
import 'package:baraka30/services/seerah_catalog.dart';
import 'package:baraka30/services/seerah_narratives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final raw = File('assets/data/seerah.txt').readAsStringSync();
  final chapters = Chapter.parse(raw);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('108 distinct episode IDs have three readings and usable evidence', () {
    expect(chapters.length + companionReadings.length, 108);
    for (int lang = 0; lang < 3; lang++) {
      final names = <String>{}, texts = <String>{};
      for (final (k, e) in companionReadings.indexed) {
        expect(e.paragraph, inInclusiveRange(0, 2));
        expect(e.titles, hasLength(3));
        expect(e.text, hasLength(3));
        expect(names.add(e.titles[lang]), isTrue, reason: e.titles[lang]);
        expect(texts.add(e.text[lang]), isTrue);
        expect(e.text[lang].length, greaterThan(35));
        expect(
          e.text[lang],
          matches(RegExp(['[a-z]', '[ء-ي]', '[ሀ-ፐ]'][lang])),
        );
        final ch = k ~/ 2;
        expect(
          passageSources(ch, chapters[ch].sources, e.paragraph),
          isNotEmpty,
        );
        if (lang > 0) expect(seerahNarratives[ch][lang - 1], hasLength(3));
      }
    }
  });
  test(
    'series saves distinct completions, respects local days and preserves old anchors',
    () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('seerah.last', 4);
      await prefs.setStringList('seerah.highlights', ['4:2']);
      var now = DateTime(2026, 12, 31, 23, 55);
      final model = SeerahSeries(prefs, clock: () => now);
      expect(model.current, 12);
      await model.complete(13);
      await model.complete(13);
      expect(model.current, 14);
      expect(model.today, {13});
      expect(prefs.getStringList('seerah.read'), isNull);
      await model.star(13);
      await model.complete(12);
      expect(prefs.getStringList('seerah.read'), ['4']);
      expect(prefs.getStringList('seerah.highlights'), ['4:2']);
      expect(prefs.getInt('seerah.last'), 4);
      now = DateTime(2027, 1, 1);
      expect(model.today, isEmpty);
      expect(model.finished, {12, 13});
      await model.complete(107);
      expect(model.current, inInclusiveRange(0, 107));
      await expectLater(model.move(108), throwsRangeError);
      final snapshot = ReadingArchive.snapshot(prefs);
      final archive = ReadingArchive.parse(
        ReadingArchive.encode(snapshot),
        {},
        {},
      );
      expect(archive[SeerahSeries.starredKey], ['13']);
      expect(archive[SeerahSeries.finishedKey], contains('107'));
      expect(archive, isNot(contains(SeerahSeries.todayKey)));
      for (final bad in [
        {
          'seerah.stars': ['108'],
        },
        {'seerah.episode': -1},
        {'seerah.pace': 5},
      ]) {
        expect(
          () => ReadingArchive.parse(ReadingArchive.encode(bad), {}, {}),
          throwsFormatException,
        );
      }
    },
  );
  test('all localized profiles and questions have a matching chapter', () {
    expect(translatedPrompts, hasLength(36));
    expect(recallParagraph, hasLength(36));
    expect(recallParagraph, everyElement(inInclusiveRange(0, 2)));
    expect(
      companions.map((e) => e.$1.name),
      everyElement(isIn(companionTranslations.keys)),
    );
    expect(placeTitles, hasLength(9));
    expect(placeDescriptions, hasLength(9));
    for (var k = 0; k < 108; k++) {
      final refs = episodeSources(k, chapters[k ~/ 3].sources);
      expect(refs, isNotEmpty);
      expect(refs.toSet(), hasLength(refs.length));
    }
  });
  testWidgets('an Abyssinian stop on the map opens the corresponding chapter', (
    t,
  ) async {
    int? opened;
    await t.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          home: Scaffold(body: JourneyMap((id) => opened = id, language: 2)),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('ሐበሻ'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byType(FilledButton), 160);
    await t.ensureVisible(find.byType(FilledButton));
    await t.tap(find.byType(FilledButton));
    await t.pumpAndSettle();
    expect(opened, 8);
  });
  for (final lang in [0, 1, 2]) {
    testWidgets(
      'series navigation, recall and bookmark at 340 px in language $lang',
      (t) async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('seerah.language', lang);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(340, 790);
        addTearDown(t.view.resetDevicePixelRatio);
        addTearDown(t.view.resetPhysicalSize);
        await t.pumpWidget(
          AppLanguageScope(
            controller: AppLanguageController(),
            child: MaterialApp(
              theme: barakaTheme(dark: lang == 1),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(340, 790),
                  textScaler: TextScaler.linear(1.2),
                ),
                child: Seerah(loadText: () async => raw),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        Future<void> go(Finder f) async {
          await t.ensureVisible(f.first);
          await t.pumpAndSettle();
          await t.tap(f.first);
          await t.pumpAndSettle();
        }

        await go(find.byKey(const ValueKey('seerah.series.start')));
        expect(
          find.byKey(const ValueKey('seerah.series.next')),
          findsOneWidget,
        );
        await go(find.byKey(const ValueKey('seerah.series.next')));
        expect(
          prefs.getStringList('seerah.read'),
          ['0'],
          reason: prefs.getKeys().map((k) => '$k=${prefs.get(k)}').join(', '),
        );
        expect(find.text(companionReadings.first.titles[lang]), findsOneWidget);
        await go(find.byTooltip('Bookmark'));
        expect(prefs.getStringList(SeerahSeries.starredKey), ['1']);
        await go(find.text('Review'));
        if (lang == 0) {
          await go(find.text('Show answer'));
          await go(find.text('Why this answer?'));
          expect(find.textContaining('Begin in a valley'), findsOneWidget);
        }
        await go(find.text('Story'));
        expect(find.text(companionReadings.first.titles[lang]), findsOneWidget);
        await go(find.byKey(const ValueKey('seerah.series.next')));
        expect(prefs.getInt(SeerahSeries.positionKey), 2);
        await t.pageBack();
        await t.pumpAndSettle();
        await go(find.byKey(const ValueKey('seerah.series.start')));
        expect(find.text(companionReadings[1].titles[lang]), findsOneWidget);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }
}
