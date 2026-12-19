import 'dart:convert';

import 'package:baraka30/features/khatmah/folios.dart';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/features/streak/alerts.dart';
import 'package:baraka30/features/streak/records.dart';
import 'package:baraka30/features/streak/store.dart';
import 'package:baraka30/features/streak/summary.dart';
import 'package:baraka30/features/streak/target.dart';
import 'package:baraka30/services/daily_checklist.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/services/reading_privacy.dart';
import 'package:baraka30/services/seerah_progress.dart';
import 'package:baraka30/services/seerah_series.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

StreakSummary replay(
  String pattern, {
  String since = '2026-01-01',
  bool Function(String)? protection,
  bool Function(String)? tracking,
}) {
  // a = active, . = not active. The final mark is today.
  final dates = {
    for (int i = 0; i < pattern.length; i++)
      streakDayAfter(since, i): pattern[i] == 'a',
  };
  return StreakSummary.replay(
    today: streakDayAfter(since, pattern.length - 1),
    since: since,
    active: (d) => dates[d] ?? false,
    protection: protection ?? (_) => true,
    tracking: tracking ?? (_) => true,
  );
}

/// A full or failing disk for chosen keys.
bool Function(String key) refuses = (_) => false;

class _Disk extends SharedPreferencesStorePlatform {
  _Disk(this.inner);
  final SharedPreferencesStorePlatform inner;
  bool _refused(String key) => refuses(key.replaceFirst('flutter.', ''));
  @override
  Future<bool> clear() => inner.clear();
  @override
  Future<Map<String, Object>> getAll() => inner.getAll();
  @override
  Future<bool> remove(String key) async =>
      !_refused(key) && await inner.remove(key);
  @override
  Future<bool> setValue(String type, String key, Object value) async =>
      !_refused(key) && await inner.setValue(type, key, value);
}

/// Use the production storage boundary, so writes announce themselves just as
/// they do on a phone.
Future<SharedPreferences> storage([
  Map<String, Object> values = const {},
]) async {
  SharedPreferences.setMockInitialValues(values);
  SharedPreferencesStorePlatform.instance = PrivateStore(
    _Disk(SharedPreferencesStorePlatform.instance),
    encrypt: false,
  );
  return SharedPreferences.getInstance();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('streak calculation', () {
    test('counts one per active date and leaves today open', () {
      expect(replay('aaa').current, 3);
      final open = replay('aaa.');
      expect(open.current, 3);
      expect(open.on('2026-01-04'), StreakState.pending);
      expect(open.complete, isFalse);
      expect(replay('.').current, 0);
    });

    test(
      'a missed day without a freeze ends the streak and keeps the best',
      () {
        final s = replay('aaaaa.a');
        expect(s.current, 1);
        expect(s.longest, 5);
        expect(s.previous, 5);
        expect(s.total, 6);
        expect(s.on('2026-01-06'), StreakState.missed);
      },
    );

    test('seven active days earn one freeze and fourteen earn two', () {
      expect(replay('a' * 6).balance, 0);
      expect(replay('a' * 6).towardFreeze, 6);
      expect(replay('a' * 7).balance, 1);
      expect(replay('a' * 7).towardFreeze, 0);
      expect(replay('a' * 13).balance, 1);
      expect(replay('a' * 14).balance, 2);
      expect(replay('a' * 35).balance, 2);
      expect(replay('a' * 35).earned, hasLength(2));
    });

    test('day eight is protected and day nine continues at eight', () {
      final waiting = replay('aaaaaaa.');
      expect(waiting.balance, 1, reason: 'Today is still open');
      expect(waiting.used, isEmpty);

      final held = replay('aaaaaaa..');
      expect(held.current, 7);
      expect(held.balance, 0);
      expect(held.on('2026-01-08'), StreakState.protected);
      expect(held.used, ['2026-01-08']);

      final resumed = replay('aaaaaaa.a');
      expect(resumed.current, 8);
      expect(resumed.total, 8);
      expect(resumed.towardFreeze, 1);
    });

    test('a protected day breaks the seven-day earning sequence', () {
      expect(replay('${'a' * 7}.${'a' * 6}').balance, 0);
      expect(replay('${'a' * 7}.${'a' * 7}').balance, 1);
    });

    test('consecutive missed dates spend freezes in order, then end it', () {
      final s = replay('${'a' * 14}....');
      expect(s.used, ['2026-01-15', '2026-01-16']);
      expect(s.on('2026-01-17'), StreakState.missed);
      expect(s.current, 0);
      expect(s.previous, 14);
      expect(s.longest, 14);
      expect(replay('${'a' * 14}...a').current, 1);
    });

    test('protection uses the setting from the missed date', () {
      final off = replay('${'a' * 7}.a', protection: (d) => d != '2026-01-08');
      expect(off.on('2026-01-08'), StreakState.missed);
      expect(off.current, 1);
      expect(off.balance, 1, reason: 'An unused freeze stays available');
      final never = replay('${'a' * 14}.a', protection: (_) => false);
      expect(never.balance, 0);
      expect(never.current, 1);
      // Turning protection on begins a new block of seven.
      final late = replay(
        'a' * 12,
        protection: (d) => d.compareTo('2026-01-05') >= 0,
      );
      expect(late.earned, ['2026-01-11']);
    });

    test('days with tracking off have no record and spend no freeze', () {
      final s = replay(
        '${'a' * 7}..a',
        tracking: (d) => d != '2026-01-08' && d != '2026-01-09',
      );
      expect(s.on('2026-01-08'), StreakState.none);
      expect(s.used, isEmpty);
      expect(s.current, 1);
    });

    test('days before the first activity are not missed', () {
      final s = replay('.....aa');
      expect(s.on('2026-01-01'), StreakState.none);
      expect(s.on('2026-01-05'), StreakState.none);
      expect(s.first, '2026-01-06');
      expect(s.consistency('2026-01-01', '2026-01-31'), (2, 2));
      expect(replay('...').first, isNull);
      expect(replay('...').on('2026-01-03'), StreakState.pending);
    });

    test('every milestone is reached on its own day, never by protection', () {
      final all = replay('a' * 365);
      expect(all.milestones.keys, streakMilestones.keys);
      for (final size in streakMilestones.keys) {
        expect(all.milestones[size], streakDayAfter('2026-01-01', size - 1));
        expect(replay('a' * (size - 1)).milestones, isNot(contains(size)));
      }
      expect(replay('${'a' * 13}..').milestones, isNot(contains(14)));
      expect(replay('${'a' * 13}.a').milestones[14], '2026-01-15');
      expect(streakMilestones, {
        3: 'A Beautiful Beginning',
        7: 'One Week of Consistency',
        14: 'Building a Habit',
        30: 'One Month of Commitment',
        60: 'Growing Stronger',
        100: '100 Days of Consistency',
        180: 'Half-Year Journey',
        365: 'A Year of Consistency',
      });
    });

    test('consistency counts active days, not protected or open ones', () {
      final s = replay('aaaaaaa..');
      expect(s.consistency('2026-01-01', '2026-01-31'), (7, 8));
      expect(s.consistency('2026-01-08', '2026-01-09'), (0, 1));
      expect(s.consistency('2025-12-01', '2025-12-31'), (0, 0));
    });

    test('dates stay whole across leap days and clock changes', () {
      expect(streakDayAfter('2028-02-28'), '2028-02-29');
      expect(streakDayAfter('2026-03-28', 2), '2026-03-30');
      expect(streakDayAfter('2026-12-31'), '2027-01-01');
      expect(streakDate('2026-02-30'), isFalse);
      expect(streakDate('2026-2-3'), isFalse);
    });

    test('a clock moved back ignores later records until their date', () {
      final active = {'2026-01-01', '2026-01-02', '2026-01-03'};
      StreakSummary at(String today) => StreakSummary.replay(
        today: today,
        since: '2026-01-01',
        active: active.contains,
        protection: (_) => true,
        tracking: (_) => true,
      );
      expect(at('2026-01-02').current, 2);
      expect(at('2026-01-03').current, 3);
    });
  });

  group('dated settings', () {
    test('a later change never rewrites an earlier date', () {
      final s = const DatedSetting(
        true,
      ).set('2026-01-05', false).set('2026-01-09', true);
      expect(s.on('2026-01-04'), isTrue);
      expect(s.on('2026-01-05'), isFalse);
      expect(s.on('2026-01-08'), isFalse);
      expect(s.on('2026-01-09'), isTrue);
      // The last choice on one date is the one in effect.
      expect(s.set('2026-01-09', false).changes, hasLength(1));
      // Off from the evening of the 5th until the 9th.
      expect(
        [for (int d = 4; d < 10; d++) s.within('2026-01-0$d')],
        [true, true, false, false, false, true],
      );
    });

    test('damaged records are refused', () {
      for (final raw in [
        '{}',
        '{"version":2,"days":{}}',
        '{"version":1,"days":{"2026-02-01":{"done":{}}}}',
        '{"version":1,"days":{"2026-01-01":{"done":{"unknown":["x"]}}}}',
        '{"version":1,"days":{"2026-01-01":{"done":{"quran":[]}}}}',
        '{"version":1,"days":{"2026-01-01":{"done":{},"listened":-1}}}',
      ]) {
        expect(
          () => StreakMonth.decode(raw, '2026-01'),
          throwsFormatException,
          reason: raw,
        );
      }
      const month = StreakMonth({
        '2026-01-01': StreakDay(
          done: {
            StreakActivity.hadith: {'0:1'},
          },
          listened: 12,
        ),
      });
      expect(
        StreakMonth.decode(month.encode(), '2026-01').encode(),
        month.encode(),
      );
      final settings = const StreakSettings(since: '2026-01-01').copy(
        hidden: true,
        times: {StreakSlot.night: 1300},
        protection: const DatedSetting(true).set('2026-01-04', false),
      );
      expect(
        StreakSettings.decode(settings.encode()).encode(),
        settings.encode(),
      );
      expect(
        () => StreakSettings.decode(settings.encode().replaceAll('1300', '30')),
        throwsFormatException,
        reason: 'A last reminder belongs before midnight',
      );
    });
  });

  group('completions', () {
    late SharedPreferences prefs;
    late StreakStore streak;
    late DateTime now;

    Future<void> begin([Map<String, Object> values = const {}]) async {
      prefs = await storage(values);
      streak = StreakStore(prefs)..start();
      await streak.refresh();
    }

    setUp(() {
      now = DateTime.now();
      StreakStore.clock = () => now;
      StreakStore.deliver = (_) async => true;
    });
    tearDown(() {
      refuses = (_) => false;
      streak.stop();
      StreakStore.clock = DateTime.now;
      StreakStore.deliver = StreakAlerts.sync;
    });

    String day([int offset = 0]) =>
        dayId(DateTime(now.year, now.month, now.day + offset));
    Set<StreakActivity> activities([int offset = 0]) =>
        streak.day(day(offset)).activities.toSet();
    void nextDay([int days = 1]) =>
        now = DateTime(now.year, now.month, now.day + days, 9);

    test('opening the app alone earns nothing', () async {
      await begin();
      await prefs.setString('hadith.last', '0:1');
      await prefs.setInt('quran_current_page', 4);
      await streak.settled;
      expect(activities(), isEmpty);
      expect(streak.summary.current, 0);
      expect(streak.settings.since, day());
    });

    test('each saved activity qualifies on its own', () async {
      final actions = <StreakActivity, Future<void> Function()>{
        StreakActivity.quran: () => KhatmahStore(prefs).mark(1),
        StreakActivity.listening: () =>
            prefs.setInt('listen.day.${day()}', streakListeningSeconds),
        StreakActivity.morning: () => prefs.setString('adhkar.done.0', day()),
        StreakActivity.evening: () =>
            prefs.setBool('azkar.${day()}.1.done', true),
        StreakActivity.salah: () =>
            DailyChecklist.write(prefs, day(), 'fajr', true, 4),
        StreakActivity.night: () =>
            DailyChecklist.write(prefs, day(), 'taraweeh', true, 4),
        StreakActivity.seerah: () => SeerahSeries(prefs).complete(1),
        for (final (a, ref) in const [
          (StreakActivity.tasbih, 'after'),
          (StreakActivity.hadith, '0:1'),
          (StreakActivity.tafsir, '2:255'),
          (StreakActivity.essentials, 'lesson'),
          (StreakActivity.sahaba, 'chapter'),
          (StreakActivity.prophets, 'chapter'),
        ])
          a: () => streak.complete(a, ref),
      };
      expect(actions.keys.toSet(), StreakActivity.values.toSet());
      for (final entry in actions.entries) {
        await begin();
        await entry.value();
        await streak.settled;
        expect(activities(), {entry.key});
        expect(streak.summary.current, 1);
        expect(streak.moment.value?.streak, 1);
        streak.stop();
      }
    });

    test('several activities make one active day and one message', () async {
      await begin();
      var messages = 0;
      streak.moment.addListener(() => messages++);
      await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
      await streak.complete(StreakActivity.hadith, '0:1');
      await streak.complete(StreakActivity.hadith, '0:1');
      await KhatmahStore(prefs).mark(1);
      await streak.settled;
      expect(messages, 1);
      expect(streak.summary.current, 1);
      expect(streak.summary.total, 1);
      expect(activities(), {
        StreakActivity.salah,
        StreakActivity.hadith,
        StreakActivity.quran,
      });
      expect(streak.day(day()).refs(StreakActivity.hadith), {'0:1'});
    });

    test('listening needs five full minutes on one local date', () async {
      await begin();
      await prefs.setInt('listen.day.${day()}', 299);
      await streak.settled;
      expect(activities(), isEmpty);
      await prefs.setInt('listen.day.${day()}', 300);
      await streak.settled;
      expect(activities(), {StreakActivity.listening});
      expect(streak.day(day()).listened, 300);
      // Playback across midnight keeps each date's own time.
      nextDay();
      await prefs.setInt('listen.day.${day()}', 200);
      await streak.settled;
      expect(activities(), isEmpty);
      expect(activities(-1), {StreakActivity.listening});
    });

    test(
      'one prayer reported twice counts once and can be corrected',
      () async {
        await begin();
        await DailyChecklist.write(prefs, day(), 'asr', true, 4);
        await prefs.setStringList('journal.${day()}', ['asr']);
        await streak.settled;
        expect(streak.day(day()).refs(StreakActivity.salah), {'asr'});
        await DailyChecklist.write(prefs, day(), 'asr', false, 4);
        await streak.settled;
        expect(streak.day(day()).active, isTrue);
        await prefs.remove('journal.${day()}');
        await streak.settled;
        expect(streak.day(day()).active, isFalse);
        expect(streak.summary.current, 0);
      },
    );

    test(
      'undoing one of several keeps the day, the only one reopens it',
      () async {
        await begin();
        await KhatmahStore(prefs).mark(1);
        await streak.settled;
        await streak.complete(StreakActivity.tafsir, '2:255');
        await KhatmahStore(prefs).mark(1, undo: true);
        await streak.settled;
        expect(activities(), {StreakActivity.tafsir});
        expect(streak.summary.current, 1);
        await streak.undo(StreakActivity.tafsir, '2:255');
        expect(streak.summary.complete, isFalse);
        expect(streak.summary.on(day()), StreakState.pending);
        streak.moment.value = null;
        await streak.complete(StreakActivity.tafsir, '2:255');
        expect(streak.moment.value, isNull, reason: 'Celebrate once a day');
        expect(streak.summary.complete, isTrue);
      },
    );

    test('a completed session can be undone', () async {
      await begin();
      await prefs.setString('adhkar.done.0', day());
      await streak.settled;
      expect(activities(), {StreakActivity.morning});
      await prefs.setString('adhkar.done.0', '');
      await streak.settled;
      expect(activities(), isEmpty);
    });

    test("the next day's Adhkar does not erase earlier credit", () async {
      await begin();
      await prefs.setString('adhkar.done.0', day());
      await streak.settled;
      nextDay();
      await streak.refresh();
      await prefs.setString('adhkar.done.0', day());
      await streak.settled;
      await streak.refresh();
      expect(activities(), {StreakActivity.morning});
      expect(activities(-1), {StreakActivity.morning});
      expect(streak.summary.current, 2);
      // Travelling west can return the phone to the earlier local date.
      nextDay(-1);
      await streak.refresh();
      expect(activities(), {StreakActivity.morning});
      expect(streak.summary.current, 1);
    });

    test('correcting an earlier date returns the freeze it used', () async {
      await begin();
      for (int i = 0; i < 7; i++) {
        await streak.complete(StreakActivity.hadith, '0:${i + 1}');
        nextDay();
      }
      nextDay();
      await streak.refresh();
      final records = prefs.getKeys();
      expect(streak.summary.on(day(-1)), StreakState.protected);
      expect(streak.summary.balance, 0);
      // Reopening repeatedly spends nothing more and adds no other record.
      await streak.refresh();
      await streak.refresh();
      expect(streak.summary.balance, 0);
      expect(streak.summary.used, [day(-1)]);
      expect(prefs.getKeys(), records);
      expect(streak.day(day(-1)).isEmpty, isTrue);
      expect(prefs.containsKey('checklist.v1.${day(-1)}'), isFalse);

      await prefs.setStringList('journal.${day(-1)}', ['fajr']);
      await streak.settled;
      expect(streak.summary.on(day(-1)), StreakState.active);
      expect(streak.summary.balance, 1);
      expect(streak.summary.current, 8);
    });

    test('several days away close each date in order', () async {
      await begin();
      await streak.complete(StreakActivity.hadith, '0:1');
      nextDay(5);
      await streak.refresh();
      final s = streak.summary;
      expect(s.current, 0);
      expect(s.previous, 1);
      expect(s.on(day(-5)), StreakState.active);
      for (int i = 1; i < 5; i++) {
        expect(s.on(day(-i)), StreakState.missed);
      }
      expect(s.on(day()), StreakState.pending);
    });

    test('editing a plan keeps reading credit already earned', () async {
      await begin();
      final plan = KhatmahStore(prefs);
      await plan.mark(1);
      await streak.settled;
      await plan.configure(plan.plan.edit(first: 5, pages: {}));
      await streak.settled;
      await streak.refresh();
      expect(activities(), {StreakActivity.quran});
      // The plan's own streak and history stay as the plan recorded them.
      expect(plan.plan.log, isEmpty);
    });

    test('hiding keeps counting quietly and disabling stops records', () async {
      await begin();
      await streak.setHidden(true);
      await streak.complete(StreakActivity.hadith, '0:1');
      expect(streak.moment.value, isNull);
      expect(streak.summary.current, 1);
      nextDay();
      await streak.setTracking(false);
      await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
      await streak.complete(StreakActivity.hadith, '0:2');
      await streak.settled;
      expect(activities(), isEmpty);
      expect(activities(-1), {StreakActivity.hadith});
      expect(DailyChecklist.checked(prefs, day(), 'fajr'), isTrue);
      expect(streak.summary.total, 1);
      // Turning it back on the same day picks up what was already saved.
      await streak.setTracking(true);
      expect(activities(), {StreakActivity.salah});
      expect(streak.summary.current, 2);
    });

    test('milestones are celebrated once', () async {
      await begin();
      for (int i = 0; i < 3; i++) {
        streak.moment.value = null;
        await streak.complete(StreakActivity.hadith, '0:${i + 1}');
        expect(streak.moment.value!.badge, i == 2 ? 3 : null);
        nextDay();
      }
      // A second run to three days shows the day's message without a badge.
      nextDay(4);
      for (int i = 0; i < 3; i++) {
        streak.moment.value = null;
        await streak.complete(StreakActivity.hadith, '1:${i + 1}');
        expect(streak.moment.value!.badge, isNull);
        nextDay();
      }
    });

    test('an unreadable month is kept and never blocks other saves', () async {
      final key = StreakMonth.keyFor(day());
      prefs = await storage({key: 'damaged'});
      streak = StreakStore(prefs)..start();
      await expectLater(streak.refresh(), throwsFormatException);
      await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
      await prefs.setInt('listen.day.${day()}', 400);
      await streak.settled;
      expect(DailyChecklist.checked(prefs, day(), 'fajr'), isTrue);
      expect(prefs.getString(key), 'damaged');
      expect(streak.readable, isNull);
      expect(streak.failed, isTrue);
    });

    bool Function(String) records() =>
        (key) => key.startsWith(StreakMonth.prefix);

    test('a completion that was not saved never looks complete', () async {
      await begin();
      refuses = records();
      await expectLater(
        streak.complete(StreakActivity.hadith, '0:1'),
        throwsA(anything),
      );
      expect(streak.finished(StreakActivity.hadith, '0:1'), isFalse);
      expect(streak.summary.current, 0);
      expect(streak.moment.value, isNull);
      expect(streak.failed, isTrue);
      // Still failing: the retry says so and keeps the completion.
      await expectLater(streak.refresh(), throwsA(anything));
      expect(streak.failed, isTrue);
      // It is saved later on the date it happened.
      nextDay();
      refuses = (_) => false;
      await streak.refresh();
      expect(streak.failed, isFalse);
      expect(activities(-1), {StreakActivity.hadith});
      expect(activities(), isEmpty);
      final disk = await SharedPreferencesStorePlatform.instance.getAll();
      expect(disk['flutter.${StreakMonth.keyFor(day(-1))}'], contains('0:1'));
    });

    test('a save that fails for another feature is picked up later', () async {
      await begin();
      refuses = records();
      await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
      await streak.settled;
      expect(DailyChecklist.checked(prefs, day(), 'fajr'), isTrue);
      expect(streak.failed, isTrue);
      expect(activities(), isEmpty);
      refuses = (_) => false;
      // The next completion also saves the one that was waiting.
      await prefs.setString('adhkar.done.0', day());
      await streak.settled;
      expect(streak.failed, isFalse);
      expect(activities(), {StreakActivity.morning, StreakActivity.salah});
      // A correction that was refused is applied too.
      refuses = records();
      await DailyChecklist.write(prefs, day(), 'fajr', false, 4);
      await prefs.setString('adhkar.done.0', '');
      await streak.settled;
      expect(activities(), {StreakActivity.morning, StreakActivity.salah});
      refuses = (_) => false;
      await streak.refresh();
      expect(activities(), isEmpty);
    });

    test('refused settings stay as they were', () async {
      await begin();
      refuses = (key) => key.startsWith('streak.');
      await expectLater(streak.setTracking(false), throwsA(anything));
      await expectLater(streak.setProtection(false), throwsA(anything));
      expect(streak.tracking, isTrue);
      expect(streak.protection, isTrue);
    });

    test('an Indo-Pak page counts before the plan page is complete', () async {
      await begin();
      final plan = KhatmahStore(prefs);
      final folio = [
        for (int i = 1; i <= 610; i++) i,
      ].firstWhere((f) => plan.plan.finishFolio(f, now).pages.isEmpty);
      Future<bool> read(int f) => plan.creditVisit(
        plan.plan.idFor(1),
        plan.generation,
        plan.minimumSeconds,
        folio: f,
      );
      expect(await read(folio), isTrue);
      await streak.settled;
      expect(plan.plan.pages, isEmpty);
      expect(streak.day(day()).refs(StreakActivity.quran), {'folio:$folio'});
      // The plan's own page follows. The day still counts once.
      for (final f in foliosFor(pagesForFolio(folio).first)) {
        await read(f);
      }
      await streak.settled;
      expect(plan.plan.pages, isNotEmpty);
      expect(
        streak.day(day()).refs(StreakActivity.quran),
        containsAll(['plan', 'folio:$folio']),
      );
      expect(streak.summary.current, 1);
      // Removing that page from the plan removes both.
      await plan.mark(plan.plan.pages.keys.single, undo: true);
      await streak.settled;
      expect(activities(), isEmpty);
    });

    test('deleting the private journal keeps days, not prayer names', () async {
      await begin();
      await prefs.setStringList('journal.${day()}', ['fajr', 'asr']);
      nextDay();
      await DailyChecklist.write(prefs, day(), 'isha', true, 4);
      await prefs.setStringList('journal.${day()}', ['isha', 'fajr']);
      await streak.settled;
      await streak.clearingDetails(() async {
        for (final key in prefs.getKeys().toList()) {
          if (key.startsWith('journal.')) await prefs.remove(key);
        }
      });
      await streak.settled;
      expect(streak.summary.current, 2);
      Set<String> prayers([int offset = 0]) =>
          streak.day(day(offset)).refs(StreakActivity.salah);
      expect(prayers(-1), {'prayer:1', 'prayer:2'});
      expect(prayers(), {'isha', 'prayer:1'});
      await streak.refresh();
      expect(prayers(), {'isha', 'prayer:1'});
      // Marking the prayer again does not count it twice.
      await prefs.setStringList('journal.${day()}', ['fajr']);
      await streak.settled;
      expect(prayers(), {'isha', 'fajr'});
      // Afterwards an ordinary correction still corrects.
      await prefs.remove('journal.${day()}');
      await DailyChecklist.write(prefs, day(), 'isha', false, 4);
      await streak.settled;
      expect(activities(), isEmpty);
    });

    test('a Seerah chapter marked unread again loses today only', () async {
      await begin();
      final seerah = SeerahProgress(prefs, clock: () => now);
      await seerah.finish(3);
      await streak.settled;
      expect(activities(), {StreakActivity.seerah});
      nextDay();
      await seerah.finish(4);
      await streak.settled;
      await prefs.setStringList('seerah.read', ['3']);
      await streak.settled;
      expect(activities(), isEmpty);
      expect(activities(-1), {StreakActivity.seerah});
    });

    test('a clock that was briefly wrong leaves no missed days', () async {
      await begin();
      await streak.complete(StreakActivity.hadith, '0:1');
      final real = now;
      now = DateTime(now.year, now.month - 5, 3, 9);
      await streak.refresh();
      now = real;
      await streak.refresh();
      final s = streak.summary;
      expect(s.first, day());
      expect(s.current, 1);
      expect(s.states.values, isNot(contains(StreakState.missed)));
    });

    test('tracking off across midnight does not end the streak', () async {
      await begin();
      await streak.complete(StreakActivity.hadith, '0:1');
      await streak.setTracking(false);
      nextDay();
      await streak.setTracking(true);
      await streak.complete(StreakActivity.hadith, '0:2');
      expect(streak.summary.current, 2);
      // A whole day without tracking does.
      await streak.setTracking(false);
      nextDay(2);
      await streak.setTracking(true);
      await streak.complete(StreakActivity.hadith, '0:3');
      expect(streak.summary.current, 1);
      expect(streak.summary.total, 3);
    });

    test('damaged milestone or older records never hide a save', () async {
      final old = DateTime(now.year, now.month - 2, 1);
      prefs = await storage({
        StreakCelebrated.key: 'damaged',
        StreakMonth.keyFor(dayId(old)): 'damaged',
        StreakSettings.key: StreakSettings(since: dayId(old)).encode(),
        StreakStore.remindersKey: ['morning'],
      });
      streak = StreakStore(prefs)..start();
      await streak.refresh();
      var changes = 0;
      streak.addListener(() => changes++);
      await streak.complete(StreakActivity.hadith, '0:1');
      expect(changes, greaterThan(0));
      expect(streak.failed, isFalse);
      expect(activities(), {StreakActivity.hadith});
      expect(streak.readable, isNull);
      // Reminders can always be turned off.
      await streak.clearReminders();
      expect(streak.reminders, isEmpty);
    });

    test('quick steps back and forward keep a Tasbih target', () async {
      await begin();
      final target = StreakTarget(streak);
      Future<Set<String>> refs([int offset = 0]) async {
        // Let queued steps reach the store.
        for (int i = 0; i < 5; i++) {
          await Future<void>.delayed(Duration.zero);
          await streak.settled;
        }
        return streak.day(day(offset)).refs(StreakActivity.tasbih);
      }

      target
        ..reached('after')
        ..steppedBack('after')
        ..reached('after');
      expect(await refs(), {'after'});
      // Two targets in one visit can each be corrected.
      target
        ..reached('night')
        ..steppedBack('after');
      expect(await refs(), {'night'});
      target.steppedBack('night');
      expect(await refs(), isEmpty);
      // A correction after midnight belongs to the date it was counted.
      target.reached('after');
      expect(await refs(), {'after'});
      nextDay();
      target.steppedBack('after');
      expect(await refs(-1), isEmpty);
      target.reached('after');
      expect(await refs(), {'after'});
      // A target finished yesterday is not finished again by one more tap.
      nextDay();
      StreakTarget(streak)
        ..steppedBack('after')
        ..reached('after');
      expect(await refs(), isEmpty);
      expect(await refs(-1), {'after'});
      StreakTarget(streak)
        ..steppedBack('after')
        ..restarted('after')
        ..reached('after');
      expect(await refs(), {'after'});
    });

    test(
      'a backup restores history once without repeating a message',
      () async {
        await begin();
        for (int i = 0; i < 8; i++) {
          await streak.complete(StreakActivity.hadith, '0:${i + 1}');
          if (i < 7) nextDay();
        }
        await streak.setProtection(false);
        await prefs.setStringList(StreakStore.remindersKey, ['morning']);
        final text = ReadingArchive.encode(ReadingArchive.snapshot(prefs));
        expect(text, isNot(contains(StreakStore.remindersKey)));
        final expected = streak.summary;
        streak.stop();

        for (final replace in [false, true]) {
          prefs = await storage();
          streak = StreakStore(prefs)..start();
          await streak.refresh();
          final incoming = ReadingArchive.parse(text, {}, {});
          for (int again = 0; again < 2; again++) {
            await ReadingArchive.merge(prefs, incoming, replace: replace);
            await streak.reloadAfterRestore();
            await streak.settled;
            final restored = streak.summary;
            expect(restored.current, expected.current);
            expect(restored.total, expected.total);
            expect(restored.balance, expected.balance);
            expect(restored.earned, expected.earned);
            expect(restored.milestones, expected.milestones);
            expect(streak.protection, isFalse);
          }
          await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
          await streak.settled;
          expect(streak.moment.value, isNull);
          expect(streak.reminders, isEmpty);
          streak.stop();
        }
      },
    );

    test('restoring keeps activity recorded only on this device', () async {
      await begin();
      await streak.complete(StreakActivity.hadith, '0:1');
      final yesterday = day(-1);
      final other = StreakMonth({
        yesterday: const StreakDay(
          done: {
            StreakActivity.tafsir: {'1:1'},
          },
        ),
      }).encode();
      for (final replace in [true, false]) {
        await ReadingArchive.merge(prefs, {
          StreakMonth.keyFor(yesterday): other,
          StreakSettings.key: StreakSettings(since: yesterday).encode(),
        }, replace: replace);
        await streak.reloadAfterRestore();
        expect(activities(), {StreakActivity.hadith});
        expect(activities(-1), {StreakActivity.tafsir});
        expect(streak.summary.current, 2);
      }
    });

    test('replacing keeps what was completed after the backup', () async {
      await begin();
      await streak.complete(StreakActivity.hadith, '0:1');
      final text = ReadingArchive.encode(ReadingArchive.snapshot(prefs));
      await streak.complete(StreakActivity.tafsir, '1:1');
      await prefs.setString('adhkar.done.0', day());
      await streak.settled;
      await ReadingArchive.merge(
        prefs,
        ReadingArchive.parse(text, {}, {}),
        replace: true,
      );
      await streak.reloadAfterRestore();
      expect(
        activities(),
        containsAll([
          StreakActivity.hadith,
          StreakActivity.tafsir,
          StreakActivity.morning,
        ]),
      );
    });

    test('a backup with an invalid streak record is refused', () async {
      await begin();
      for (final records in <Map<String, Object>>[
        {'streak.v1.2026-01': '{"version":1,"days":{"2026-03-01":{}}}'},
        {'streak.v1.2026-13': '{"version":1,"days":{}}'},
        {
          'streak.settings.v1': jsonEncode({'version': 1}),
        },
        {'streak.celebrated.v1': '{"version":1,"badges":[4]}'},
        {
          'streak.reminders': ['morning'],
        },
      ]) {
        expect(
          () => ReadingArchive.parse(
            jsonEncode({'format': 'baraka30-reading-2', 'records': records}),
            {},
            {},
          ),
          throwsFormatException,
          reason: '$records',
        );
      }
    });

    test('streak records are encrypted on the device', () {
      for (final key in [
        StreakSettings.key,
        StreakCelebrated.key,
        StreakStore.remindersKey,
        'streak.v1.2026-01',
      ]) {
        expect(PrivateStore.protects('flutter.$key'), isTrue);
      }
      streak = StreakStore(prefs);
    });
  });

  group('reminders', () {
    final now = DateTime(2026, 6, 10, 12);
    List<StreakAlert> plan({
      Set<StreakSlot> enabled = const {
        StreakSlot.morning,
        StreakSlot.maghrib,
        StreakSlot.night,
      },
      bool complete = false,
      DateTime? Function(DateTime)? maghrib,
    }) => StreakAlerts.plan(
      now: now,
      enabled: enabled,
      time: (s) => s.initial,
      complete: complete,
      maghrib: maghrib ?? (d) => DateTime(d.year, d.month, d.day, 18, 40),
    );

    test('every open date is planned for the phone to check', () {
      final all = plan();
      expect(
        all.where((a) => a.date == '2026-06-10').map((a) => a.slot),
        StreakSlot.values,
      );
      expect(
        all.firstWhere((a) => a.slot == StreakSlot.maghrib).at,
        DateTime(2026, 6, 10, 19),
      );
      expect(all.map((a) => a.key).toSet(), hasLength(all.length));
      expect(all, hasLength(StreakAlerts.days * 3));
    });

    test('completion removes the rest of today and keeps tomorrow', () {
      final left = plan(complete: true);
      expect(left.any((a) => dayId(a.at) == '2026-06-10'), isFalse);
      expect(left.any((a) => dayId(a.at) == '2026-06-11'), isTrue);
    });

    test('disabled reminders and an unknown Maghrib stay silent', () {
      expect(plan(enabled: {}), isEmpty);
      expect(
        plan(enabled: {StreakSlot.maghrib}, maghrib: (_) => null),
        isEmpty,
      );
      // A very late Maghrib must not move the reminder to the next date.
      expect(
        plan(
          enabled: {StreakSlot.maghrib},
          maghrib: (d) => DateTime(d.year, d.month, d.day, 23, 50),
        ),
        isEmpty,
      );
    });

    test('reminder wording avoids loss and guilt', () {
      for (final alert in plan().take(5)) {
        expect(
          alert.body.toLowerCase(),
          isNot(matches(r'lose|losing|miss|fail|break|reward|must')),
        );
      }
    });
  });
}
