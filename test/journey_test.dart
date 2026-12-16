import 'package:intl/date_symbol_data_local.dart';
import 'dart:convert';
import 'dart:io';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/features/khatmah/folios.dart';
import 'package:baraka30/features/khatmah/folio_index.dart';
import 'package:baraka30/features/khatmah/insights.dart';
import 'package:baraka30/features/khatmah/rhythm.dart';
import 'package:baraka30/features/khatmah/reminders.dart';
import 'package:baraka30/features/khatmah/dashboard.dart';
import 'package:baraka30/features/khatmah/journey.dart';
import 'package:baraka30/features/khatmah/schedule.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => initializeDateFormatting());
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final start = DateTime.utc(2026, 1, 1);
  final p = KhatmahPlan(start: start);
  test('recovery and light days only modify forecasts after confirmation', () {
    final date = DateTime.utc(2026, 1, 5);
    expect(p.behind(date), 84);
    expect(p.behind(start.add(const Duration(days: 1))), 21);
    final quick = p.recover(Recovery.quick, date);
    expect(quick.on(date).target, 37);
    expect(quick.rhythm.windows.values.reduce((a, b) => a + b), 84);
    final extended = p.recover(Recovery.extend, date);
    expect(extended.deadline, DateTime.utc(2026, 2, 2));
    expect(extended.on(date).target, 21);
    final custom = p.recover(Recovery.custom, date, custom: 10);
    expect(custom.on(date).target, 10);
    expect(custom.days, 65);
    expect(p.on(date).target, 24);
    expect(p.light(date, 0).on(date).target, 0);
    expect(p.light(date, 3).on(date).target, 3);
    final last = p.light(p.deadline, 0);
    expect(last.days, 31);
    expect(last.on(last.deadline).target, 604);
    expect(p.pages, isEmpty);
  });
  test('weekly weighting, carry-over and forecasts reconcile exactly', () {
    final plan = p.edit(
      rhythm: const Rhythm(factor: 2, free: 96, freeWeights: [1, 0, 0, 0, 0]),
    );
    expect(
      plan.on(DateTime.utc(2026, 1, 3)).quotas.skip(1).reduce((a, b) => a + b),
      0,
    );
    expect(
      plan.on(DateTime.utc(2026, 1, 3)).target,
      greaterThan(plan.on(start).target),
    );
    final moved = p.mark(2, start, through: true).moveMissed(start, 2);
    expect(moved.on(start).quotas.take(2).toList(), [2, 0]);
    expect(moved.on(start).left, 19);
    for (final option in Recovery.values) {
      var test = p.recover(option, DateTime.utc(2026, 1, 9), custom: 16);
      for (
        var date = DateTime.utc(2026, 1, 9);
        !date.isAfter(test.deadline);
        date = date.add(const Duration(days: 1))
      ) {
        final d = test.on(date);
        expect(d.quotas.reduce((a, b) => a + b), d.target);
        for (final id in test.unread.take(d.left).toList()) {
          test = test.mark(id, date);
        }
      }
      expect(test.remaining, 0);
    }
  });
  test('every alternate page maps in both directions and split pages wait', () {
    expect(indoStarts.length, 611);
    expect(madaniStarts.length, 605);
    expect(indoStarts.last, 6236);
    final rows = jsonDecode(
      File('assets/madani/index.json').readAsStringSync(),
    )['pages'];
    for (int i = 0; i < 6236; i++) {
      expect(ordinal(referenceAt(i)), i);
      final page = pageForOrdinal(madaniStarts, i);
      final row = rows['$page'][3] as List;
      final v = verseAt(i);
      expect(
        row.any((r) => r[0] == v.$1 && r[1] == v.$2),
        isTrue,
        reason: '$i',
      );
    }
    var plan = KhatmahPlan(start: start, rounds: 2);
    for (int n = 1; n <= 1220; n++) {
      final before = plan;
      plan = plan.finishFolio(n, start);
      for (final id in pagesForFolio(n)) {
        expect(foliosFor(id), contains(n));
        expect(plan.pages.containsKey(id), foliosFor(id).last <= n);
      }
      expect(plan.finishFolio(n, start), same(plan));
      expect(before.pages.length, lessThanOrEqualTo(plan.pages.length));
    }
    expect(plan.remaining, 0);
    expect(plan.completedRounds, 2);
    final undo = plan.mark(17, start, undo: true);
    expect(undo.next, 17);
    expect(foliosFor(17).any(undo.folios.contains), false);
  });
  test(
    'quiet overnight, gentle frequency, evening and widget cancellation',
    () {
      const pref = ReminderPreferences(
        style: 'Gentle',
        from: 22 * 60,
        to: 6 * 60,
      );
      expect(pref.quiet(23 * 60), true);
      expect(pref.quiet(360), false);
      List<DateTime> times(DateTime d) => [
        for (final h in [5, 12, 16, 18, 20])
          DateTime(d.year, d.month, d.day, h),
      ];
      final plan = p.edit(afterPrayer: true, evening: 22 * 60);
      final events = reminders(plan, start, times, preferences: pref);
      expect(events[dayId(start)]!.map((e) => e['slot']), [4]);
      final light = plan.light(start, 0);
      expect(reminders(light, start, times).containsKey(dayId(start)), false);
      expect(widgetProjection(plan, start)[dayId(start)], contains('Fajr'));
      expect(
        widgetProjection(light, start)[dayId(start)],
        contains('Rest day'),
      );
      expect(
        widgetProjection(plan, start, paused: true)[dayId(start)],
        contains('paused'),
      );
    },
  );
  test(
    'pace uses median after three dates and ignores listening or revision',
    () {
      final sample = p.edit(
        pages: {
          1: '2026-01-01',
          2: '2026-01-01',
          3: '2026-01-02',
          4: '2026-01-03',
          5: '2026-01-03',
        },
        targets: {'2026-01-03': 2},
        times: {1: 600, 2: 60, 3: 75, 4: 80, 5: 70},
        activity: {'2026-01-01/read/1': 80, '2026-01-02/revision/0': 600},
      );
      final info = Insights(sample, [], DateTime.utc(2026, 1, 3));
      expect(info.learned, true);
      expect(info.pace, 75);
      expect(info.longest, 3);
      expect(info.met, {'2026-01-03'});
      expect(info.seconds, 80);
      expect(info.revision, 600);
      expect(info.prediction, isNotNull);
      expect(info.preferred, 1);
    },
  );
  test('partial Ayah, archive and stale timer safety', () async {
    final prefs = await SharedPreferences.getInstance();
    final db = KhatmahStore(prefs);
    await db.progressAt(2, '2:3');
    expect(db.plan.resumeId, 2);
    expect(db.plan.log, isEmpty);
    final saved = ReadingArchive.parse(
      ReadingArchive.encode(ReadingArchive.snapshot(prefs)),
      {},
      {},
    );
    expect(
      KhatmahPlan.fromJson(
        jsonDecode(saved[KhatmahStore.key] as String)['plan'],
      ).partial[2],
      '2:3',
    );
    final generation = db.generation;
    await db.configure(db.plan.edit(days: 21));
    expect(await db.creditVisit(1, generation, db.minimumSeconds), false);
    await db.mark(2);
    expect(db.plan.partial, isEmpty);
    expect(db.plan.targets[dayId(DateTime.now())], 29);
  });
  testWidgets(
    'dashboard, recovery, calendar and print log are usable at narrow widths',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final store = KhatmahStore(await SharedPreferences.getInstance());
      Future<void> show(Widget view) async {
        await tester.pumpWidget(
          AppLanguageScope(
            controller: AppLanguageController(),
            child: MaterialApp(
              theme: ThemeData(splashFactory: InkRipple.splashFactory),
              home: MediaQuery(
                data: const MediaQueryData(
                  size: Size(360, 800),
                  textScaler: TextScaler.linear(1.35),
                ),
                child: Scaffold(body: view),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await show(ListView(children: [NextAssignment(store, home: true)]));
      expect(find.text('Read from page 1'), findsOneWidget);
      await show(RecoveryScreen(store));
      await tester.tap(find.text('Light day'));
      await tester.pumpAndSettle();
      expect(store.plan.on(DateTime.now()).target, 21);
      await show(JourneyScreen(store));
      await tester.tap(find.text('Year'));
      await tester.pumpAndSettle();
      await show(SessionLog(store));
      await tester.ensureVisible(find.text('Confirm reading'));
      await tester.tap(find.text('Confirm reading'));
      await tester.pumpAndSettle();
      expect(store.plan.pages.keys, [1]);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
