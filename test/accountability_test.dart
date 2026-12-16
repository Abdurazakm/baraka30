import 'dart:convert';
import 'package:baraka30/features/khatmah/dwell.dart';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/reminders.dart';
import 'package:baraka30/features/khatmah/rhythm.dart';
import 'package:baraka30/features/khatmah/schedule.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/services/khatmah.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final start = DateTime(2026, 12, 30);
  List<DateTime> times(DateTime date) => [
    for (final h in [5, 12, 15, 18, 20])
      DateTime(date.year, date.month, date.day, h),
  ];
  final p = KhatmahPlan(start: start);
  test(
    'overdue blocks include the earlier unread gap in the catch-up range',
    () {
      final plan = p.edit(afterPrayer: true).mark(2, start);
      final rows = reminders(plan, start, times)[dayId(start)]!;
      expect(rows[1]['body'], contains('Read 8 pages · 1, 3–9'));
      expect(rows[1]['body'], contains('4 earlier pages'));
      final next = reminders(
        plan.mark(9, start, through: true),
        start,
        times,
      )[dayId(start)]!;
      expect(next.first['slot'], 2);
      expect(next.first['body'], 'Read 4 pages · 10–13');
    },
  );
  const routine = ReminderPreferences(
    routines: {0: 480, 2: 1050},
    review: 1150,
    followUp: true,
  );
  test(
    'routines work without a prayer location, survive JSON, and update on progress',
    () {
      final copy = ReminderPreferences.fromJson(
        jsonDecode(jsonEncode(routine.toJson())),
      );
      expect(copy.toJson(), routine.toJson());
      final result = reminders(
        p.mark(3, start),
        start,
        (_) => [],
        preferences: copy,
      );
      final today = result[dayId(start)]!;
      expect(today.map((e) => e['minute']), [480, 1050]);
      expect(today.first['body'], contains('1–2, 4–5'));
      expect(today.first['body'], contains('1/21 pages read'));
      expect(reminders(p, start, times), isEmpty);
      expect(
        ReminderPreferences.fromJson({
          'routines': {'2': 1440, '10': -1},
          'review': -2,
        }).hasSchedule,
        false,
      );
    },
  );
  test(
    'evening follow-up is optional, respects midnight, quiet time, cancellation and undo',
    () {
      final plan = p.edit(evening: 1260);
      List<int> slots(
        KhatmahPlan plan, [
        ReminderPreferences pref = routine,
      ]) => [
        for (final e
            in reminders(plan, start, times, preferences: pref)[dayId(start)] ??
                [])
          e['slot'] as int,
      ];
      expect(slots(plan), [5, 11, 6, 8]);
      expect(slots(plan, const ReminderPreferences()), [5]);
      expect(
        slots(
          plan,
          const ReminderPreferences(followUp: true, from: 1300, to: 400),
        ),
        [5],
      );
      expect(slots(plan.edit(evening: 1410)), [5, 6, 8]);
      final done = plan.mark(21, start, through: true);
      expect(slots(done), isEmpty);
      expect(slots(done.mark(2, start, undo: true)), [5, 11, 6, 8]);
      expect(slots(plan.edit(clearEvening: true)), [6, 8]);
    },
  );
  test(
    'three missed days get one small restart, days off are excluded, a read restores the plan',
    () {
      final plan = p.edit(afterPrayer: true, evening: 1260);
      final all = reminders(plan, start, times, preferences: routine);
      expect(all['2027-01-01']!.length, 9);
      expect(all['2027-01-02']!.single['body'], contains('Read 1 page · 1'));
      final now = DateTime(2027, 1, 2);
      expect(
        reminders(
          plan.mark(1, now),
          now,
          times,
          preferences: routine,
        )['2027-01-02']!.length,
        9,
      );
      final rest = plan.edit(rhythm: const Rhythm(limits: {'2026-12-31': 0}));
      expect(
        reminders(rest, now, times, preferences: routine)['2027-01-02']!.length,
        9,
      );
      expect(
        reminders(
          plan,
          now,
          times,
          preferences: const ReminderPreferences(easeBack: false),
        )['2027-01-02']!.length,
        6,
      );
    },
  );
  test(
    'review summarizes the preceding seven full calendar days of the current plan',
    () {
      final week = DateTime(2027, 1, 6);
      final plan = p.edit(
        pages: {
          1: '2026-12-30',
          2: '2026-12-30',
          3: '2027-01-04',
          4: '2027-01-06',
        },
        targets: {'2026-12-30': 2, '2027-01-04': 3},
      );
      final rows = reminders(
        plan,
        start,
        times,
        preferences: const ReminderPreferences(review: 1150),
      );
      expect(rows.keys.first, dayId(week));
      final body = rows[dayId(week)]!.single['body'];
      expect(body, contains('Reading days 2/7 · Goals met 1 · Pages 3'));
      expect(body, contains('Resume on page 5'));
    },
  );
  test(
    'all interface languages have distinct reminder copy and round-specific ranges',
    () {
      final plan = p.edit(first: 604, rounds: 2, afterPrayer: true);
      final texts = <Object>{};
      for (final language in ['en', 'am', 'ar', 'om', 'ti', 'so']) {
        final first = reminders(
          plan,
          start,
          times,
          language: language,
        )[dayId(start)]!.first;
        texts.add(first['body']!);
        expect(first['body'], contains('604'));
        expect(first['body'], contains('1–4'));
      }
      expect(texts.length, 6);
    },
  );
  test(
    'pause, resume, disable last routine, and restore keep current device choices',
    () async {
      final prefs = await SharedPreferences.getInstance();
      final db = KhatmahStore(prefs);
      Map events() => jsonDecode(prefs.getString(KhatmahStore.key)!)['events'];
      await db.changeAlerts(routine);
      expect(events(), isNotEmpty);
      expect(db.nextAlert(DateTime.now()), isNotNull);
      await Khatmah(prefs).pause(true);
      expect(events(), isEmpty);
      await Khatmah(prefs).pause(false);
      expect(events(), isNotEmpty);
      await db.changeAlerts(const ReminderPreferences());
      expect(events(), isEmpty);
      await prefs.setString(
        KhatmahStore.key,
        jsonEncode({
          'plan': KhatmahPlan(
            start: DateTime.now(),
            afterPrayer: true,
            evening: 1200,
          ).toJson(),
        }),
      );
      await db.reloadAfterRestore();
      expect(events(), isEmpty);
      await db.changeAlerts(routine);
      await db.mark(21, through: true);
      expect(events().containsKey(dayId(DateTime.now())), false);
    },
  );
  test(
    'personalized time cannot lower the selected floor or count a stale visit',
    () async {
      final db = KhatmahStore(await SharedPreferences.getInstance());
      await db.configure(
        p.edit(
          pages: {
            for (int i = 1; i <= 5; i++)
              i: dayId(start.add(Duration(days: i % 3))),
          },
          times: {1: 120, 2: 120, 3: 110, 4: 300, 5: 115},
        ),
      );
      final old = db.generation;
      expect(db.minimumSeconds, 30);
      await db.verification(learn: true);
      expect(db.minimumSeconds, 60);
      expect(await db.creditVisit(6, old, 30), false);
      await db.setMinimumSeconds(90);
      expect(db.minimumSeconds, 90);
    },
  );
  testWidgets(
    'confirmation only appears after uninterrupted dwell on this exact page',
    (tester) async {
      final db = KhatmahStore(await SharedPreferences.getInstance());
      await db.verification(requireTap: true);
      Widget reader(int id) => MaterialApp(
        theme: ThemeData(splashFactory: InkRipple.splashFactory),
        home: Scaffold(
          body: ReadingDwell(
            store: db,
            id: id,
            active: true,
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpWidget(reader(1));
      await tester.pump(const Duration(seconds: 30));
      expect(db.plan.pages, isEmpty);
      expect(find.text('Count this page'), findsOneWidget);
      await tester.pumpWidget(reader(2));
      await tester.pump(const Duration(seconds: 29));
      expect(find.text('Count this page'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Count this page'));
      await tester.pumpAndSettle();
      expect(db.plan.pages.keys, [2]);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('schedule options keep saved choices on first open', (
    tester,
  ) async {
    final db = KhatmahStore(await SharedPreferences.getInstance());
    await db.changeAlerts(routine);
    await tester.pumpWidget(MaterialApp(home: AlertOptions(db)));
    expect(find.text('After breakfast'), findsOneWidget);
    expect(find.text('Weekly review'), findsOneWidget);
    expect(find.text('Save preferences'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  test('maximum duration projection remains bounded with 30 rounds', () {
    final watch = Stopwatch()..start();
    final all = reminders(
      p.edit(days: 604, rounds: 30, afterPrayer: true, evening: 1260),
      start,
      times,
      preferences: routine,
    );
    final bytes = utf8.encode(jsonEncode(all)).length;
    watch.stop();
    debugPrint(
      'Khatmah projection ${watch.elapsedMilliseconds} ms, $bytes bytes',
    );
    expect(all.length, 604);
    expect(bytes, lessThan(500000));
    expect(all.values.last.single['body'], contains('1 page'));
  });
}
