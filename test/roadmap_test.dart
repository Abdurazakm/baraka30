import 'dart:convert';
import 'dart:io';
import 'package:baraka30/services/review_questions.dart';
import 'package:baraka30/screens/circle_exchange.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/learning_tools.dart';
import 'package:baraka30/screens/local_goals.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:baraka30/screens/rhythm.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/reading_privacy.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/services/study_lessons.dart';
import 'package:baraka30/services/report_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('chapters retain their original order with two studies and quiz', () {
    final chapters = Chapter.parse(
      File('assets/data/seerah.txt').readAsStringSync(),
    );
    expect(chapters.length, 36);
    for (final chapter in chapters) {
      for (final ref in sourceParts(chapter.sources)) {
        if (!RegExp(r'^(Bukhari|Muslim) \d').hasMatch(ref)) continue;
        final id = reportLinks[ref.toLowerCase().replaceFirst(' ', ':')];
        expect(id, isNotNull, reason: ref);
        expect(
          id,
          inInclusiveRange(1, ref.startsWith('Bukhari') ? 7277 : 7459),
        );
      }
    }
    expect(studies.length, chapters.length);
    expect(reviewQuestions, hasLength(36));
    expect(
      reviewQuestions.every(
        (row) => row.length == 6 && row.every((s) => s.trim().isNotEmpty),
      ),
      isTrue,
    );
    final titles = <String>{};
    for (final row in studies) {
      expect(row, hasLength(14));
      for (final i in [6, 10]) {
        expect(titles.add(row[i]), true);
        expect(row[i + 1].length, greaterThan(120));
        expect(row[i + 2], matches(RegExp('[ء-ي]')));
        expect(row[i + 3], matches(RegExp('[ሀ-ፐ]')));
      }
      expect(row[4], isNot(row[5]));
    }
    expect(sourceParts('Bukhari 2731–2732 • Muslim 1218a'), [
      'Bukhari 2731',
      'Bukhari 2732',
      'Muslim 1218a',
    ]);
    expect(reportLinks['bukhari:3905'], 3742);
    expect(reportLinks['muslim:1218a'], 2833);
  });
  test('Arabic normalization, number, narrator, theme and phrase', () {
    final r = HadithRecord(0, [
      3,
      1,
      'إِنَّمَا الأَعْمَالُ',
      'Narrated Aisha: A lesson about mercy.',
      'collection',
    ], 'Revelation');
    expect(matchesReport(r, [reportSearch('انما الاعمال')], null, false), true);
    expect(matchesReport(r, [reportSearch('٣')], null, false), true);
    expect(matchesReport(r, ['aisha'], 'Mercy', true), true);
    expect(matchesReport(r, ['mercy'], null, true), false);
    expect(matchesReport(r, ['aisha mercy'], null, false), false);
  });
  test(
    'circle exchange rejects bad assignments, duplicate aliases and impossible pages',
    () {
      String packet(List<String> goal, List<String> done) =>
          jsonEncode({'format': 'circle-1', 'goal': goal, 'done': done});
      final (goal, ids) = parseCircle(
        packet(['0', 'North', 'South'], ['2', '2', '604']),
        (_) => 604,
      );
      expect(goal.first, '0');
      expect(ids, {'2', '604'});
      for (final raw in [
        packet(['0', 'x', 'x'], []),
        packet(['1', 'x'], ['8']),
        packet(['115', 'x'], []),
        packet(['1', 'x'], ['01']),
      ]) {
        expect(() => parseCircle(raw, (_) => 7), throwsFormatException);
      }
    },
  );
  test(
    'encrypted storage boundary migrates journal, keeps other preferences usable',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(studyChannel, (call) async {
        final data = call.arguments['text'] as String;
        return call.method == 'seal'
            ? base64Encode(utf8.encode(data))
            : utf8.decode(base64Decode(data));
      });
      addTearDown(() => messenger.setMockMethodCallHandler(studyChannel, null));
      final disk = SharedPreferencesStorePlatform.instance;
      const key = 'flutter.reflection.123456789123';
      await disk.setValue('StringList', key, ['private']);
      await disk.setValue('Int', 'flutter.quran_current_page', 32);
      await disk.setValue('Double', 'flutter.user_lat', 21.0);
      await disk.setValue('String', 'flutter.prayer.city', 'Riyadh');
      await disk.setValue('StringList', 'flutter.personal.azkar.am', [
        'private',
      ]);
      final safe = PrivateStore(disk);
      expect((await safe.getAll())[key], ['private']);
      final migrated = await safe.getAll();
      expect(migrated['flutter.user_lat'], isA<double>());
      expect(migrated['flutter.user_lat'], 21.0);
      expect(migrated['flutter.prayer.city'], 'Riyadh');
      expect(migrated['flutter.personal.azkar.am'], ['private']);
      for (final name in ['user_lat', 'prayer.city', 'personal.azkar.am']) {
        expect(
          (await disk.getAll())['flutter.$name'],
          startsWith(PrivateStore.marker),
        );
      }
      expect(PrivateStore.protects('flutter.khatmah.v1'), isFalse);
      expect(PrivateStore.protects('flutter.dhikr.reminders.v1'), isFalse);
      expect((await disk.getAll())[key], startsWith(PrivateStore.marker));
      expect((await safe.getAll())[key], ['private']);
      expect((await safe.getAll())['flutter.quran_current_page'], 32);
      await safe.setValue('StringList', key, ['changed']);
      expect((await safe.getAll())[key], ['changed']);
      await safe.remove(key);
      expect((await safe.getAll()).containsKey(key), false);
    },
  );
  test(
    'automatic copies stay opt-in, bounded and free of nested archives',
    () async {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('seerah.quiz', ['2']);
      await p.setStringList('seerah.days', ['2026-01-10']);
      expect(await ReadingSnapshots.save(p), false);
      await p.setBool('backup.auto', true);
      expect(await ReadingSnapshots.save(p), true);
      expect(await ReadingSnapshots.save(p), false);
      for (int i = 0; i < 3; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 3));
        await ReadingSnapshots.save(p, force: true);
      }
      final copies = ReadingSnapshots.history(p);
      expect(copies, hasLength(3));
      final restored = ReadingArchive.parse(p.getString(copies.first)!, {}, {});
      expect(restored.keys, unorderedEquals(['seerah.days', 'seerah.quiz']));
      await p.setString(ReadingArchive.pending, '{}');
      expect(await ReadingSnapshots.save(p, force: true), false);
    },
  );
  test('giving summaries keep separate currencies, months and deeds', () async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList('local.v1.SAR.2026-02', [
      '2026-02-03|860',
      '2026-02-05|Service|Time|0',
      '2026-02-07|Zakat|Gift|300',
    ]);
    final g = givingTotals(p, 'SAR', 2026, 2);
    expect([g.money, g.zakat, g.service], [1160, 300, 1]);
    expect(givingTotals(p, 'ETB', 2026, 2).money, 0);
    expect(givingTotals(p, 'SAR', 2026, 3).money, 0);
  });
  test(
    'events follow local offset and reminders honor weekday and dismissals',
    () async {
      final p = await SharedPreferences.getInstance();
      final now = DateTime(2026, 12, 18, 10);
      final first = upcomingDates(now, 0).first;
      expect(
        upcomingDates(now, 1).first.$1,
        first.$1.subtract(const Duration(days: 1)),
      );
      await p.setString('worship.time.0', '9:00');
      await p.setString('worship.time.1', '8:30');
      expect(
        dueToday(p, now, ['a', 'b', 'c', 'd']).single.$1,
        'worship.time.0',
      );
      await p.setString('dismiss.worship.time.0', '2026-12-18');
      expect(dueToday(p, now, ['a', 'b', 'c', 'd']), isEmpty);
    },
  );
  Widget wrap(Widget body) => AppLanguageScope(
    controller: AppLanguageController(),
    child: MaterialApp(
      theme: ThemeData(splashFactory: InkRipple.splashFactory),
      home: body,
    ),
  );
  testWidgets('quiz persists a correct answer and supports review', (
    tester,
  ) async {
    final p = await SharedPreferences.getInstance();
    await tester.pumpWidget(wrap(StudyQuiz(0, p)));
    await tester.tap(find.text(studies[0][5]));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text(studies[0][4]));
    await tester.pumpAndSettle();
    expect(p.getStringList('seerah.quiz'), ['0']);
  });
  testWidgets('More filters tools and keeps favorites', (tester) async {
    final p = await SharedPreferences.getInstance();
    await tester.pumpWidget(wrap(const MoreScreen()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'calendar');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add favorite'));
    await tester.pumpAndSettle();
    expect(p.getStringList('more.pins'), ['calendar']);
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Favorites'), findsOneWidget);
  });

  testWidgets(
    'resume reading and change study languages without losing the current chapter',
    (tester) async {
      final p = await SharedPreferences.getInstance();
      await p.setInt('seerah.last', 13);
      final raw = File('assets/data/seerah.txt').readAsStringSync();
      await tester.pumpWidget(
        wrap(Seerah(resume: true, loadText: () async => raw)),
      );
      await tester.pumpAndSettle();
      expect(find.text('14 / 36'), findsOneWidget);
      await tester.tap(find.text('العربية · موجز'));
      await tester.pumpAndSettle();
      expect(find.text(studies[13][1]), findsOneWidget);
      expect(p.getInt('seerah.language'), 1);
      await tester.tap(find.text('አማርኛ · ማጠቃለያ'));
      await tester.pumpAndSettle();
      expect(find.text(studies[13][2]), findsOneWidget);
      expect(p.getInt('seerah.last'), 13);
    },
  );
  testWidgets(
    'the route diagram opens a chapter and the Arabic hub fits narrow layouts',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final language = AppLanguageController();
      await language.setLanguage(AppLanguage.arabic);
      int? selected;
      Widget app(Widget child) => AppLanguageScope(
        controller: language,
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(1.5),
            ),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child,
            ),
          ),
        ),
      );
      await tester.pumpWidget(app(const MoreScreen()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(
        app(Scaffold(body: JourneyMap((i) => selected = i))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Thawr'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(studies[13][0]),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(selected, 13);
      expect(tester.takeException(), isNull);
    },
  );
}
