import 'dart:convert';
import 'dart:io';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/screens/calendar_screen.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/screens/study_screen.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/screens/journal_screen.dart';
import 'package:baraka30/screens/reflections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'reading archive round trips private history, excluding credentials',
    () async {
      final p = await SharedPreferences.getInstance();
      final raw = <String, Object>{
        'schedule.days': 28,
        'quran_progress_date': '2026-12-14',
        'quran_progress_month': '2026-12',
        'quran_pages_read_month': ['12', '13'],
        'quran_pages_read_today': ['13'],
        'reading.days': ['2026-12-14'],
        'journal.2026-12-14': ['fajr', 'lesson'],
        'reflection.1797156963111432': [
          '2026-12-14',
          'Entry',
          '#tag',
          '1:1',
          '3:1',
        ],
        'local.v1.SAR.2026-12': [
          '2026-12-14|Zakat|Test|2400',
          '2026-12-14|Service|Test|0',
        ],
        'circle.goal.0': ['1', 'First', 'Second'],
        'circle.done.0': ['1', '2'],
        'hadith.saved': ['0:1'],
        'seerah.saved': ['0'],
        'seerah.highlights': ['1:2'],
        'seerah.last': 3,
      };
      await p.setBool('private.journal', true);
      await p.setString('prayer.city', 'Riyadh');
      await p.setStringList('journal.2026-12-14', ['isha']);
      final parsed = ReadingArchive.parse(ReadingArchive.encode(raw), {
        '1:1',
      }, {});
      await ReadingArchive.merge(p, parsed, replace: true);
      expect(ReadingArchive.snapshot(p), raw);
      expect(p.getBool('private.journal'), true);
      for (final key in [
        'journal.private',
        'reflection.1797156963111432',
        'quran_pages_read_month',
        'hadith.saved',
        'circle.goal.0',
        'private.journal',
      ]) {
        expect(
          () => ReadingArchive.parse(
            ReadingArchive.encode({
              key: ['-99'],
            }),
            {},
            {},
          ),
          throwsFormatException,
        );
      }
    },
  );
  test(
    'Khatmah backup preserves page dates without importing device reminders',
    () async {
      final p = await SharedPreferences.getInstance();
      final plan = KhatmahPlan(
        start: DateTime(2026, 12, 1),
        days: 45,
        rounds: 2,
        pages: const {1: '2026-12-01', 605: '2026-12-02'},
        evening: 1290,
        afterPrayer: true,
      );
      final raw = jsonEncode({
        'plan': plan.toJson(),
        'events': {'external': true},
      });
      await p.setString(KhatmahStore.key, raw);
      final snapshot = ReadingArchive.snapshot(p);
      final exported = jsonDecode(snapshot[KhatmahStore.key] as String);
      expect(exported['events'], isEmpty);
      expect(KhatmahPlan.fromJson(exported['plan']).evening, isNull);
      await p.remove(KhatmahStore.key);
      final incoming = ReadingArchive.parse(
        ReadingArchive.encode({KhatmahStore.key: raw}),
        {},
        {},
      );
      final store = KhatmahStore(p);
      await ReadingArchive.merge(p, incoming, replace: true);
      await store.reloadAfterRestore();
      expect(store.plan.afterPrayer, isFalse);
      expect(store.plan.evening, isNull);
      expect(store.plan.pages, plan.pages);
      expect(store.plan.days, 45);
      expect(store.plan.rounds, 2);
      expect(store.streak(DateTime(2026, 12, 2)), 2);
    },
  );
  test(
    'chapter prose, source lines and all offline Hadith IDs are readable',
    () {
      final chapters = Chapter.parse(
        File('assets/data/seerah.txt').readAsStringSync(),
      );
      expect(chapters.length, greaterThan(30));
      expect(chapters.map((c) => c.title).toSet(), hasLength(chapters.length));
      for (final chapter in chapters) {
        expect(chapter.sources, matches(RegExp('Quran|Bukhari|Muslim')));
        expect(chapter.body.length, greaterThanOrEqualTo(3));
      }
      for (int book = 0; book < hadithBooks.length; book++) {
        final data = File(
          'assets/data/${hadithFiles[book]}.json',
        ).readAsStringSync();
        final rows = parseHadith(book, data);
        expect(rows.length, hadithCounts[book]);
        expect(rows.map((e) => e.id).toSet(), hasLength(rows.length));
        expect(
          rows.every(
            (r) =>
                r.ar.isNotEmpty && r.chapter.isNotEmpty && r.grade.isNotEmpty,
          ),
          true,
        );
        if (book == 3) {
          expect(rows.first.index, contains(searchForm('الأعمال')));
          expect(rows.first.index, contains('motives'));
        }
      }
    },
  );
  test(
    'calendar labels overlap correctly and never promise a specific Night of Decree',
    () {
      expect(observances(9, 23), hasLength(2));
      expect(observances(9, 24), ['Ramadan']);
      expect(observances(12, 13), contains('Days of Tashriq'));
      expect(observances(10, 1), ['Eid al-Fitr']);
      expect(observances(1, 10), ['Ashura']);
    },
  );
  Widget wrap(Widget child) => AppLanguageScope(
    controller: AppLanguageController(),
    child: MaterialApp(
      theme: ThemeData(splashFactory: InkRipple.splashFactory),
      home: child,
    ),
  );
  testWidgets('Seerah progress, bookmark and paragraph highlight persist', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = File('assets/data/seerah.txt').readAsStringSync();
    await tester.pumpWidget(wrap(Seerah(loadText: () async => raw)));
    await tester.pumpAndSettle();
    final begin = find.textContaining('Begin ·');
    await tester.ensureVisible(begin);
    await tester.tap(begin);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bookmark'));
    await tester.pumpAndSettle();
    final paragraph = find.textContaining('Begin in a valley');
    await Scrollable.ensureVisible(tester.element(paragraph), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(paragraph);
    await tester.pumpAndSettle();
    expect(prefs.getStringList('seerah.saved'), ['0']);
    expect(prefs.getStringList('seerah.highlights'), ['0:0']);
    await tester.scrollUntilVisible(
      find.text('Finish & continue'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Finish & continue'));
    await tester.pumpAndSettle();
    expect(prefs.getInt('seerah.last'), 1);
    expect(prefs.getStringList('seerah.read'), ['0']);
  });
  testWidgets('counter stops after seven and undo is persisted', (
    tester,
  ) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('travel.tawaf', 6);
    await tester.pumpWidget(wrap(const TravelCounters()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Count one').first);
    await tester.tap(find.text('Count one').first);
    await tester.pumpAndSettle();
    expect(p.getInt('travel.tawaf'), 7);
    expect(find.text('Completed'), findsOneWidget);
    await tester.ensureVisible(find.text('Undo').first);
    await tester.tap(find.text('Undo').first);
    await tester.pumpAndSettle();
    expect(p.getInt('travel.tawaf'), 6);
  });
  testWidgets('reflection remains searchable by tag after saving', (
    tester,
  ) async {
    final p = await SharedPreferences.getInstance();
    await tester.pumpWidget(wrap(Reflections(p, '2026-12-14')));
    await tester.tap(find.textContaining('Write'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Personal example',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '#kindness');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pumpAndSettle();
    expect(find.text('Personal example'), findsNothing);
    await tester.enterText(find.byType(TextField), '#kindness');
    await tester.pumpAndSettle();
    expect(find.text('Personal example'), findsOneWidget);
    expect(jsonEncode(ReadingArchive.snapshot(p)), contains('#kindness'));
  });
}
