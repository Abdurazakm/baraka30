import 'dart:convert';

import 'package:baraka30/appearance.dart';
import 'package:baraka30/features/khatmah/dwell.dart';
import 'package:baraka30/features/khatmah/plan.dart';
import 'package:baraka30/features/khatmah/store.dart';
import 'package:baraka30/features/streak/alerts.dart';
import 'package:baraka30/features/streak/choose.dart';
import 'package:baraka30/features/streak/records.dart';
import 'package:baraka30/features/streak/screen.dart';
import 'package:baraka30/features/streak/store.dart';
import 'package:baraka30/features/streak/summary.dart';
import 'package:baraka30/features/streak/widgets.dart';
import 'package:baraka30/main.dart';
import 'package:baraka30/screens/dhikr_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/daily_checklist.dart';
import 'package:baraka30/services/interface_locale.dart';
import 'package:baraka30/services/notification_service.dart';
import 'package:baraka30/services/reading_privacy.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  late StreakStore streak;
  late DateTime now;

  String day([int offset = 0]) =>
      dayId(DateTime(now.year, now.month, now.day + offset));

  Future<void> begin([Map<String, Object> values = const {}]) async {
    SharedPreferences.setMockInitialValues(values);
    SharedPreferencesStorePlatform.instance = PrivateStore(
      SharedPreferencesStorePlatform.instance,
      encrypt: false,
    );
    prefs = await SharedPreferences.getInstance();
    streak = StreakStore(prefs)..start();
    await streak.refresh();
  }

  /// Seven active days, one protected day, then today.
  Future<void> history() async {
    final today = now;
    now = DateTime(today.year, today.month, today.day - 8, 9);
    await begin();
    for (int i = 0; i < 7; i++) {
      await streak.complete(StreakActivity.hadith, '0:${i + 1}');
      now = DateTime(now.year, now.month, now.day + 1, 9);
    }
    now = today;
    await streak.refresh();
  }

  setUp(() {
    now = DateTime.now();
    StreakStore.clock = () => now;
    StreakStore.deliver = (_) async => true;
  });
  tearDown(() {
    streak.stop();
    StreakStore.clock = DateTime.now;
    StreakStore.deliver = StreakAlerts.sync;
  });

  Widget app(
    Widget child, {
    double scale = 1,
    bool still = true,
    TextDirection direction = TextDirection.ltr,
    AppLanguageController? language,
  }) => AppLanguageScope(
    controller: language ?? AppLanguageController(),
    child: MaterialApp(
      theme: barakaTheme(),
      localizationsDelegates: interfaceDelegates,
      supportedLocales: [for (final l in AppLanguage.values) Locale(l.code)],
      builder: (context, page) => Directionality(
        textDirection: direction,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: still,
          ),
          child: page!,
        ),
      ),
      routes: {'/dhikr': (_) => const DhikrScreen()},
      home: child,
    ),
  );

  Widget card() =>
      app(Scaffold(body: SingleChildScrollView(child: StreakCard(prefs))));

  testWidgets('the Home card follows today and can be hidden', (tester) async {
    await begin();
    await tester.pumpWidget(card());
    expect(find.text('Daily Baraka Streak'), findsOneWidget);
    expect(find.text('Complete any one activity to begin.'), findsOneWidget);
    expect(find.byType(StreakMark), findsNWidgets(7));
    await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
    await streak.settled;
    await tester.pumpAndSettle();
    expect(find.text('Current streak: 1 day'), findsOneWidget);
    expect(find.text("Today's activity is complete."), findsOneWidget);
    await streak.setHidden(true);
    await tester.pumpAndSettle();
    expect(find.text('Daily Baraka Streak'), findsNothing);
    await streak.setHidden(false);
    await streak.setTracking(false);
    await tester.pumpAndSettle();
    expect(find.text('Daily Baraka Streak'), findsNothing);
  });

  testWidgets('the week opens the history and is read on its own', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await begin();
    await tester.pumpWidget(card());
    final summary = tester.getSemantics(find.text('Daily Baraka Streak'));
    expect(summary.flagsCollection.isButton, isTrue);
    expect(summary.label, contains('Complete any one activity to begin.'));
    expect(summary.label, isNot(contains('Still open')));
    final week = tester.getSemantics(find.byType(StreakWeek));
    expect(week.label, contains('Still open'));
    expect(week.flagsCollection.isButton, isFalse);
    await tester.tap(find.byType(StreakWeek));
    await tester.pumpAndSettle();
    expect(find.byType(StreakScreen), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a new beginning names the previous streak without blame', (
    tester,
  ) async {
    await (() async {
      final today = now;
      now = DateTime(today.year, today.month, today.day - 6, 9);
      await begin();
      for (int i = 0; i < 2; i++) {
        await streak.complete(StreakActivity.hadith, '0:${i + 1}');
        now = DateTime(now.year, now.month, now.day + 1, 9);
      }
      now = today;
      await streak.refresh();
    })();
    await tester.pumpWidget(card());
    expect(
      find.text(
        "Every day is a new beginning. Your previous streak was 2 days. Let's begin again today.",
      ),
      findsOneWidget,
    );
  });

  testWidgets('available activities are offered and a prayer can be marked', (
    tester,
  ) async {
    await begin();
    tester.view.physicalSize = const Size(412, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(card());
    await tester.tap(find.text('Choose an activity'));
    await tester.pumpAndSettle();
    // The library activities wait until something has been published.
    const waiting = {
      StreakActivity.essentials,
      StreakActivity.sahaba,
      StreakActivity.prophets,
    };
    for (final activity in StreakActivity.values) {
      expect(
        find.byKey(ValueKey('streak-${activity.name}')),
        waiting.contains(activity) ? findsNothing : findsOneWidget,
      );
    }
    await tester.tap(find.byKey(const ValueKey('streak-salah')));
    await tester.pumpAndSettle();
    expect(find.byType(CheckboxListTile), findsNWidgets(5));
    // A tap starts its saves on the test clock, so pump rather than wait.
    await tester.tap(find.byType(CheckboxListTile).at(1));
    await tester.pumpAndSettle();
    expect(DailyChecklist.checked(prefs, day(), 'dhuhr'), isTrue);
    expect(streak.day(day()).refs(StreakActivity.salah), {'dhuhr'});
  });

  for (final (name, size, scale, direction) in [
    ('phone', const Size(360, 780), 1.0, TextDirection.ltr),
    ('large text', const Size(360, 780), 2.0, TextDirection.ltr),
    ('right to left tablet', const Size(1000, 1200), 1.3, TextDirection.rtl),
  ]) {
    testWidgets('history, milestones and settings fit · $name', (tester) async {
      await history();
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(const StreakScreen(), scale: scale, direction: direction),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(streak.summary.on(day(-1)), StreakState.protected);
      expect(find.text('Current streak: 7 days'), findsOneWidget);
      // Four states are named, not only colored.
      for (final state in StreakState.values.where(
        (s) => s != StreakState.none,
      )) {
        expect(find.text(state.label), findsWidgets);
      }
      for (final badge in streakMilestones.values) {
        expect(find.text(badge), findsOneWidget);
      }
      expect(find.text('0 of 2'), findsOneWidget);
      expect(find.text('Freeze history'), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNWidgets(6));
    });
  }

  testWidgets('settings are saved from the screen', (tester) async {
    await history();
    tester.view.physicalSize = const Size(500, 5000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const StreakScreen()));
    await tester.pumpAndSettle();
    Future<void> flip(String title) async {
      await tester.tap(find.widgetWithText(SwitchListTile, title));
      await tester.pumpAndSettle();
    }

    await flip('Streak Freeze');
    expect(streak.protection, isFalse);
    // Yesterday stays protected: the setting applies from today.
    expect(streak.summary.on(day(-1)), StreakState.protected);
    await flip('Show the streak on Home');
    expect(streak.hidden, isTrue);
    await flip('Track daily activity');
    expect(streak.tracking, isFalse);
    expect(streak.summary.total, 7);
    expect(find.text('Daily activity tracking is off.'), findsOneWidget);
    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Morning invitation'),
          )
          .onChanged,
      isNull,
    );
  });

  group('reminder delivery', () {
    const plugin = MethodChannel('dexterous.com/flutter/local_notifications');
    late List<Map> plans;
    var allowed = true, switchedOff = false;

    void mock(MethodChannel channel, Future<Object?> Function(MethodCall)? f) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, f);

    setUp(() {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      StreakStore.deliver = StreakAlerts.sync;
      plans = [];
      allowed = true;
      switchedOff = false;
      mock(
        const MethodChannel('flutter_timezone'),
        (_) async => 'Africa/Addis_Ababa',
      );
      mock(
        plugin,
        (call) async => switch (call.method) {
          'initialize' => true,
          'requestNotificationsPermission' => allowed,
          _ => null,
        },
      );
      mock(StreakAlerts.channel, (call) async {
        if (call.method == 'allowed') return !switchedOff;
        if (call.method != 'sync') return null;
        plans.add(jsonDecode(call.arguments as String) as Map);
        return true;
      });
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      mock(const MethodChannel('flutter_timezone'), null);
      mock(plugin, null);
      mock(StreakAlerts.channel, null);
    });

    List<Map> rows() => (plans.last['rows'] as List).cast();

    test('the phone receives open dates only', () async {
      await begin();
      expect(rows(), isEmpty, reason: 'Reminders start off');
      await streak.setReminder(StreakSlot.night, true);
      await streak.setTime(StreakSlot.night, 22 * 60);
      expect(rows(), hasLength(StreakAlerts.days));
      expect(rows().first, {
        'key': '${day()}/night',
        'date': day(),
        'minute': 22 * 60,
        'body':
            'There is still time for a few minutes of Quran reading or Dhikr today.',
      });
      expect(plans.last['quran'], 'Read Quran');
      expect(plans.last['adhkar'], 'Open Adhkar');
      // Completing anything takes today away, undoing it brings today back.
      await DailyChecklist.write(prefs, day(), 'fajr', true, 4);
      await streak.settled;
      await streak.syncAlerts();
      expect(rows().map((r) => r['date']), isNot(contains(day())));
      expect(rows().first['date'], day(1));
      await DailyChecklist.write(prefs, day(), 'fajr', false, 4);
      await streak.settled;
      await streak.syncAlerts();
      expect(rows().first['date'], day());
      // Stopping the record stops its reminders. The choice is kept.
      await streak.setTracking(false);
      expect(rows(), isEmpty);
      expect(streak.reminders, {StreakSlot.night});
      await streak.setTracking(true);
      expect(rows(), isNotEmpty);
      await streak.clearReminders();
      expect(rows(), isEmpty);
      expect(streak.reminders, isEmpty);
    });

    test('an unreadable record plans nothing', () async {
      await begin();
      await streak.setReminder(StreakSlot.morning, true);
      expect(rows(), isNotEmpty);
      await prefs.setString(StreakMonth.keyFor(day()), 'damaged');
      await streak.syncAlerts();
      expect(rows(), isEmpty);
    });

    test('a denied permission leaves the reminder off', () async {
      await begin();
      allowed = false;
      await expectLater(
        streak.setReminder(StreakSlot.morning, true),
        throwsStateError,
      );
      expect(streak.reminders, isEmpty);
      // Allowed for the app, but these reminders are off in phone settings.
      allowed = true;
      switchedOff = true;
      await expectLater(
        streak.setReminder(StreakSlot.morning, true),
        throwsStateError,
      );
      expect(streak.reminders, isEmpty);
      expect(rows(), isEmpty);
    });

    test('a tap is read once, whether Baraka was open or closed', () async {
      Object? launch = 'quran';
      mock(StreakAlerts.channel, (call) async {
        if (call.method != 'launch') return true;
        final value = launch;
        launch = null;
        return value;
      });
      await begin();
      final tap = NotificationService.instance.tap;
      await StreakAlerts.connect();
      expect((tap.value?.payload, tap.value?.action), ('streak', 'quran'));
      tap.value = null;
      await StreakAlerts.connect();
      expect(tap.value, isNull);
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage(
            StreakAlerts.channel.name,
            StreakAlerts.channel.codec.encodeMethodCall(
              const MethodCall('open', 'adhkar'),
            ),
            (_) {},
          );
      expect(tap.value?.action, 'adhkar');
      tap.value = null;
      StreakAlerts.disconnect();
    });
  });

  testWidgets('every reminder can be turned off together', (tester) async {
    await begin({
      StreakStore.remindersKey: ['morning', 'night'],
    });
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const StreakScreen()));
    await tester.pumpAndSettle();
    final off = find.text('Turn off all streak reminders');
    await tester.ensureVisible(off);
    await tester.pumpAndSettle();
    await tester.tap(off);
    await tester.pumpAndSettle();
    expect(streak.reminders, isEmpty);
    expect(off, findsNothing);
    // Still possible while the history cannot be read.
    await prefs.setStringList(StreakStore.remindersKey, ['night']);
    await prefs.setString(StreakMonth.keyFor(day()), 'damaged');
    await tester.pumpWidget(app(const SizedBox()));
    await tester.pumpWidget(app(const StreakScreen()));
    await tester.pumpAndSettle();
    await tester.tap(off);
    await tester.pumpAndSettle();
    expect(streak.reminders, isEmpty);
  });

  testWidgets('a page outside the plan earns credit without changing it', (
    tester,
  ) async {
    await begin({'plan.paused': true});
    final plan = KhatmahStore(prefs);
    final before = prefs.getString(KhatmahStore.key);
    Widget page(int id) => app(
      Scaffold(
        body: ReadingDwell(
          store: plan,
          id: id,
          active: true,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpWidget(page(5));
    await tester.pump(const Duration(seconds: 29));
    await tester.pumpWidget(page(6));
    await tester.pump(const Duration(seconds: 29));
    await tester.pump();
    expect(streak.day(day()).active, isFalse, reason: 'Skimmed pages');
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(streak.day(day()).refs(StreakActivity.quran), {'page:6'});
    expect(plan.plan.pages, isEmpty);
    expect(plan.plan.log, isEmpty);
    expect(prefs.getString(KhatmahStore.key), before);
    // One page is enough. Later pages add no further streak records.
    await tester.pumpWidget(page(7));
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(streak.day(day()).refs(StreakActivity.quran), {'page:6'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('confirming pages is respected outside the plan', (tester) async {
    await begin({'plan.paused': true, 'reading.confirm': true});
    await tester.pumpWidget(
      app(
        Scaffold(
          body: ReadingDwell(
            store: KhatmahStore(prefs),
            id: 9,
            active: true,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 31));
    await tester.pump();
    expect(streak.day(day()).active, isFalse);
    await tester.tap(find.text('Count this page'));
    await tester.pump();
    await tester.pump();
    expect(streak.day(day()).refs(StreakActivity.quran), {'page:9'});
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Finish reading saves one reference and can be undone', (
    tester,
  ) async {
    await begin();
    await tester.pumpWidget(
      app(
        Scaffold(
          body: FinishReading(
            prefs: prefs,
            activity: StreakActivity.hadith,
            reference: '0:1',
          ),
        ),
      ),
    );
    expect(streak.day(day()).active, isFalse, reason: 'Opening is not enough');
    await tester.tap(find.text('Finish reading'));
    await tester.pumpAndSettle();
    expect(streak.finished(StreakActivity.hadith, '0:1'), isTrue);
    expect(find.text('Finished today'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(streak.day(day()).active, isFalse);
    expect(find.text('Finish reading'), findsOneWidget);
  });

  testWidgets('a completed counting target qualifies, partial counts do not', (
    tester,
  ) async {
    await begin({
      'tasbih.set': 'custom',
      'tasbih.list': '{"glory":2}',
      'dhikr_vibration_enabled': false,
    });
    tester.view.physicalSize = const Size(500, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const DhikrScreen()));
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(DhikrScreen)) as dynamic;
    state.change(1);
    await tester.pumpAndSettle();
    expect(streak.day(day()).active, isFalse);
    state.change(2);
    await tester.pumpAndSettle();
    expect(streak.day(day()).activities, [StreakActivity.tasbih]);
    state.change(1);
    await tester.pumpAndSettle();
    expect(streak.day(day()).active, isFalse, reason: 'Stepping back corrects');
    state.change(2);
    await tester.pumpAndSettle();
    state.change(0);
    await tester.pumpAndSettle();
    expect(
      streak.day(day()).active,
      isTrue,
      reason: 'Starting another round keeps the first',
    );
  });

  group('notification destinations', () {
    Future<void> open(WidgetTester tester, NotificationTap tap) async {
      await begin();
      NotificationService.instance.tap.value = tap;
      await tester.pumpWidget(
        app(AppShell(roundsGoalNotifier: ValueNotifier(1))),
      );
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(NotificationService.instance.tap.value, isNull);
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    }

    int tab(WidgetTester tester) =>
        tester.widget<IndexedStack>(find.byType(IndexedStack).first).index!;

    for (final (action, index) in [('quran', 1), ('adhkar', 3)]) {
      testWidgets('$action opens its own tab from a closed app', (
        tester,
      ) async {
        await open(tester, NotificationTap('streak', action));
        expect(tab(tester), index);
        expect(find.byType(StreakScreen), findsNothing);
        await close(tester);
      });
    }

    testWidgets('the reminder itself opens the streak', (tester) async {
      await open(tester, const NotificationTap('streak', null));
      expect(find.byType(StreakScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('another notification changes nothing here', (tester) async {
      await open(tester, const NotificationTap('something-else', 'quran'));
      expect(tab(tester), 0);
      expect(find.byType(StreakScreen), findsNothing);
      await close(tester);
    });
  });

  testWidgets('the first completion shows one message', (tester) async {
    await begin();
    await tester.pumpWidget(
      app(AppShell(roundsGoalNotifier: ValueNotifier(1))),
    );
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    ScaffoldMessenger.of(
      tester.element(find.byType(AppShell)),
    ).clearSnackBars();
    await tester.pump(const Duration(seconds: 1));
    final message = find.text(
      "MashaAllah! Today's activity is complete. May Allah accept your good deeds.",
    );
    await streak.complete(StreakActivity.hadith, '0:1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(message, findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
    await streak.complete(StreakActivity.tafsir, '1:1');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(message, findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  });

  test('guidance names every activity', () {
    for (final activity in StreakActivity.values) {
      expect(streakGuidance(activity), isNotEmpty);
    }
  });
}
