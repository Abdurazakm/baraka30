import 'package:intl/date_symbol_data_local.dart';
import 'dart:convert';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/dwell.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/features/khatmah/reminders.dart';
import 'package:baraka30/screens/planner_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  TestWidgetsFlutterBinding.ensureInitialized();
  final start = DateTime(2026, 1, 31);
  final tomorrow = DateTime(2026, 2, 1);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'daily opening balance and exact weighted allocation across civil months',
    () {
      final p = KhatmahPlan(start: start, rounds: 2);
      expect(p.total, 1208);
      expect(p.on(start).quotas, [9, 8, 8, 8, 8]);
      expect(p.on(tomorrow).target, 42);
      final ahead = p.mark(80, start, through: true);
      expect(ahead.on(start).target, 41);
      expect(ahead.on(tomorrow).target, 39);
      expect(ahead.streak(tomorrow), 1);
      final next = ahead.mark(81, tomorrow);
      expect(next.streak(tomorrow), 2);
      expect(next.mark(81, tomorrow, undo: true).streak(tomorrow), 1);
      expect(next.on(DateTime(2026, 3, 10)).target, 1127);
      expect(splitPages(12, [0, 1, 1, 2, 0]), [0, 3, 3, 6, 0]);
      for (var i = 0; i <= 604; i++) {
        expect(splitPages(i, [1, 2, 3, 0, 4]).reduce((a, b) => a + b), i);
      }
    },
  );
  test('start mid-round, skip marked pages, wrap once and handle undo', () {
    var p = KhatmahPlan(start: start, first: 603, rounds: 2, days: 1);
    expect(p.total, 606);
    p = p.mark(604, start);
    expect(p.next, 603);
    expect(p.mark(604, tomorrow), same(p));
    expect(pageRanges(p.unread.take(3), rounds: true), 'R1 · 603, R2 · 1–2');
    p = p.mark(603, start);
    expect(p.round, 2);
    expect(p.idFor(1), 605);
    expect(p.mark(604, tomorrow), same(p));
    p = p.mark(1208, tomorrow, through: true);
    expect(p.next, isNull);
    expect(p.on(tomorrow).left, 0);
    expect(p.mark(604, tomorrow, undo: true).next, 604);
    expect(KhatmahPlan.fromJson(jsonDecode(jsonEncode(p.toJson()))).log, p.log);
  });
  test(
    'project deficits, recompute gaps and suppress satisfied blocks and days',
    () {
      List<DateTime> times(DateTime d) => [
        for (final h in [5, 12, 15, 18, 20]) d.add(Duration(hours: h)),
      ];
      var p = KhatmahPlan(start: start, afterPrayer: true, evening: 1290);
      List<Map<String, Object>> today() =>
          reminders(p, start, times)[dayId(start)] ?? [];
      expect(today(), hasLength(6));
      expect(
        today().first['at'],
        DateTime.utc(2026, 1, 31, 5, 15).millisecondsSinceEpoch,
      );
      p = p.mark(2, start);
      expect(today().first['body'], 'Read 4 pages · 1, 3–5');
      p = p.mark(5, start, through: true);
      expect(today().first['slot'], 1);
      expect(today().first['body'], 'Read 4 pages · 6–9');
      expect(today().last['body'], contains('5/21 pages read · 16 left'));
      p = p.mark(21, start, through: true);
      expect(today(), isEmpty);
      expect(
        reminders(p, start, times)[dayId(tomorrow)]!.first['body'],
        contains('22–26'),
      );
      p = p.mark(21, start, undo: true);
      expect(today().map((e) => e['slot']), [4, 5]);
      p = p.mark(604, start, through: true);
      expect(reminders(p, start, times), isEmpty);
    },
  );
  test(
    'migrate known marks without inventing dates and serialize concurrent credits',
    () async {
      final date = dayId(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'quran_progress_month': date.substring(0, 7),
        'quran_progress_date': date,
        'quran_pages_read_month': <String>['1', '3'],
        'quran_pages_read_today': <String>['3'],
      });
      final p = await SharedPreferences.getInstance();
      final db = KhatmahStore(p);
      expect(db.plan.next, 2);
      expect(db.plan.log, {date: 1});
      expect(await Future.wait([db.mark(2), db.mark(2), db.mark(4)]), [
        true,
        false,
        true,
      ]);
      final raw = p.getString(KhatmahStore.key)!;
      SharedPreferences.setMockInitialValues({KhatmahStore.key: raw});
      final restored = KhatmahStore(await SharedPreferences.getInstance());
      expect(restored.plan.next, 5);
      expect(restored.plan.log[date], 3);
      await restored.configure(
        KhatmahPlan(start: DateTime.now(), first: 604),
        restart: true,
      );
      expect(restored.archives.single.pages.length, 4);
      expect(restored.plan.next, 604);
    },
  );
  testWidgets('inactive, covered, background and skimmed pages get no credit', (
    tester,
  ) async {
    final db = KhatmahStore(await SharedPreferences.getInstance());
    final nav = GlobalKey<NavigatorState>();
    Widget app(int id, bool active) => MaterialApp(
      navigatorKey: nav,
      home: Scaffold(
        body: ReadingDwell(
          store: db,
          id: id,
          active: active,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpWidget(app(1, false));
    await tester.pump(const Duration(seconds: 45));
    await tester.pumpWidget(app(1, true));
    await tester.pump(const Duration(seconds: 29));
    await tester.pumpWidget(app(2, true));
    await tester.pump(const Duration(seconds: 29));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 45));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 29));
    nav.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 45));
    expect(db.plan.pages, isEmpty);
    nav.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 28));
    expect(db.plan.pages, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(db.plan.pages.keys, [2]);
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byIcon(Icons.done_rounded), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'dashboard updates without polling and supports custom duration',
    (tester) async {
      final db = KhatmahStore(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            theme: ThemeData(splashFactory: InkRipple.splashFactory),
            home: const PlannerScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('0 / 21 pages today'), findsOneWidget);
      await db.mark(5, through: true);
      await tester.pump();
      expect(find.text('5 / 21 pages today'), findsOneWidget);
      await tester.tap(find.text('Edit plan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '10');
      await tester.ensureVisible(find.text('Save plan'));
      await tester.tap(find.text('Save plan'));
      await tester.pumpAndSettle();
      expect(find.text('5 / 61 pages today'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a slow swipe never counts and the next page starts at zero', (
    tester,
  ) async {
    final store = KhatmahStore(await SharedPreferences.getInstance());
    final controller = PageController();
    await tester.pumpWidget(
      MaterialApp(
        home: PageView.builder(
          controller: controller,
          itemCount: 3,
          itemBuilder: (_, i) => ReadingDwell(
            store: store,
            id: i + 1,
            active: true,
            controller: controller,
            child: Text('Page $i'),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 29));
    final swipe = await tester.startGesture(const Offset(740, 200));
    await swipe.moveBy(const Offset(-450, 0));
    await tester.pump(const Duration(seconds: 65));
    expect(store.plan.pages, isEmpty);
    await swipe.moveBy(const Offset(-230, 0));
    await swipe.up();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 28));
    expect(store.plan.pages, isEmpty);
    await tester.pump(const Duration(seconds: 2));
    expect(store.plan.pages.keys, [2]);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets(
    'the exact page needs a continuous minimum, even after returning',
    (tester) async {
      final db = KhatmahStore(await SharedPreferences.getInstance());
      expect(db.minimumSeconds, 30);
      Widget view(int id) => MaterialApp(
        home: ReadingDwell(
          store: db,
          id: id,
          active: true,
          child: const SizedBox.expand(),
        ),
      );
      await tester.pumpWidget(view(42));
      await tester.pump(const Duration(seconds: 29));
      await tester.pumpWidget(view(43));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpWidget(view(42));
      await tester.pump(const Duration(milliseconds: 29999));
      expect(db.plan.pages, isEmpty);
      await tester.pump(const Duration(milliseconds: 1));
      expect(db.plan.pages.keys, [42]);
      await tester.pumpWidget(view(43));
      await tester.pumpWidget(view(42));
      await tester.pump(const Duration(minutes: 2));
      expect(db.plan.pages.keys, [42]);
      expect(db.plan.log.values.single, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'two visible pages never share time and a held gesture earns nothing',
    (tester) async {
      final db = KhatmahStore(await SharedPreferences.getInstance());
      final moving = ValueNotifier(false);
      Widget spread(int selected) => MaterialApp(
        home: Row(
          children: [
            for (final n in [7, 8])
              Expanded(
                child: ReadingDwell(
                  store: db,
                  id: n,
                  active: n == selected,
                  dragging: moving,
                  child: Text('$n'),
                ),
              ),
          ],
        ),
      );
      await tester.pumpWidget(spread(8));
      await tester.pump(const Duration(minutes: 2));
      expect(db.plan.pages.keys, [8]);
      await tester.pumpWidget(spread(7));
      await tester.pump(const Duration(seconds: 29));
      moving.value = true;
      await tester.pump(const Duration(minutes: 1));
      moving.value = false;
      await tester.pump(const Duration(seconds: 29));
      expect(db.plan.pages.keys, [8]);
      await tester.pump(const Duration(seconds: 1));
      expect(db.plan.pages.keys, unorderedEquals([7, 8]));
      await tester.pumpWidget(const SizedBox());
      moving.dispose();
    },
  );

  testWidgets('minimum changes restart the timer and persist across sessions', (
    tester,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final db = KhatmahStore(prefs);
    await tester.pumpWidget(
      MaterialApp(
        home: ReadingDwell(
          store: db,
          id: 9,
          active: true,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 29));
    await db.setMinimumSeconds(60);
    await tester.pump(const Duration(seconds: 59));
    expect(db.plan.pages, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(db.plan.pages.keys, [9]);
    await tester.pumpWidget(const SizedBox());
    SharedPreferences.setMockInitialValues({
      for (final k in prefs.getKeys()) k: prefs.get(k)!,
    });
    final reopened = KhatmahStore(await SharedPreferences.getInstance());
    expect(reopened.minimumSeconds, 60);
    await expectLater(reopened.setMinimumSeconds(0), throwsArgumentError);
    expect(reopened.minimumSeconds, 60);
  });

  testWidgets('round rollover cannot re-credit the page left open', (
    tester,
  ) async {
    final db = KhatmahStore(await SharedPreferences.getInstance());
    await db.configure(
      KhatmahPlan(start: DateTime.now(), first: 604, rounds: 2),
    );
    Widget view(int id) => MaterialApp(
      home: ReadingDwell(
        store: db,
        id: id,
        active: true,
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(view(604));
    await tester.pump(const Duration(seconds: 30));
    expect(db.plan.next, 605);
    await tester.pump(const Duration(minutes: 2));
    expect(db.plan.pages.keys, [604]);
    await tester.pumpWidget(view(605));
    await tester.pump(const Duration(seconds: 29));
    expect(db.plan.pages.keys, [604]);
    await tester.pump(const Duration(seconds: 1));
    expect(db.plan.pages.keys, [604, 605]);
    await tester.pumpWidget(const SizedBox());
  });
}
