import 'package:baraka30/appearance.dart';
import 'package:baraka30/widgets/word_follower.dart';
import 'package:baraka30/screens/routine_settings.dart';
import 'package:baraka30/screens/alarm_check.dart';
import 'package:baraka30/screens/journal_gate.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/azan.dart';
import 'package:baraka30/services/prayer_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Word timing skips pauses and rejects mismatched words or durations',
    () {
      final row = WordTimes.checked('سلام عليكم', [100, 450, 500, 1000], 1100)!;
      expect(row.current(99), isNull);
      expect(row.current(100), 0);
      expect(row.current(460), isNull);
      expect(row.current(980), 1);
      expect(row.current(1000), isNull);
      expect(WordTimes.checked('سلام', [100, 450, 500, 1000], 1100), isNull);
      expect(WordTimes.checked('سلام', [100, 450], 5000), isNull);
      expect(WordTimes.checked('سلام عليكم', [0, 500, 400, 900], 1000), isNull);
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences p;
  final calls = <MethodCall>[];
  bool allow = false;
  bool testing = false;
  setUp(() async {
    calls.clear();
    testing = false;
    allow = false;
    SharedPreferences.setMockInitialValues({'prayer.city': 'Riyadh'});
    p = await SharedPreferences.getInstance();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(AzanDevice.channel, (call) async {
      calls.add(call);
      if (call.method == 'authenticate') return allow;
      if (call.method == 'test') testing = true;
      if (call.method == 'cancelTest') testing = false;
      if (call.method == 'health') {
        return {
          'exact': true,
          'notify': true,
          'screen': false,
          'sound': true,
          'battery': true,
          'volume': 2,
          'maxVolume': 5,
          'zone': 'Asia/Riyadh',
          'test': testing ? DateTime.now().millisecondsSinceEpoch + 60000 : 0,
        };
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(AzanDevice.channel, null),
    );
  });
  test(
    'Optional pre-Fajr reminder uses prayer instants and separate lead choices',
    () {
      final now = DateTime.utc(2026, 12, 15, 21);
      final times = calculate(
        selectedPlace(p)!,
        DateTime.utc(2026, 12, 16),
        false,
      )!;
      expect(alertPlan(p, now, {'fajr'}, 90), isEmpty);
      final calls = alertPlan(p, now, {'fajr'}, 90, beforeFajr: true);
      expect(
        calls.first.time,
        times.fajr.subtract(const Duration(minutes: 90)),
      );
      expect(calls.every((row) => row.prayer == 'fajr'), true);
    },
  );
  test(
    'Iqamah is based on user settings and expires at the interval',
    () async {
      final times = calculate(
        selectedPlace(p)!,
        DateTime.utc(2026, 12, 16),
        false,
      )!;
      expect(iqamah(p, times, times.dhuhr), isNull);
      await p.setInt('mosque.dhuhr', 15);
      expect(iqamah(p, times, times.dhuhr)?.minutes, 15);
      expect(
        iqamah(
          p,
          times,
          times.dhuhr.add(const Duration(seconds: 899)),
        )?.minutes,
        1,
      );
      expect(
        iqamah(p, times, times.dhuhr.add(const Duration(minutes: 15))),
        isNull,
      );
      expect(moment(times, times.fajr), 'morning');
      expect(moment(times, times.asr), 'evening');
      expect(moment(times, times.isha), 'bed');
    },
  );
  test('User selected Ramadan length and the end of a year', () async {
    expect(fastingDay(p, DateTime.utc(2027)), isNull);
    await p.setString('fast.start', '2026-12-15');
    expect(fastingDay(p, DateTime.utc(2026, 12, 14)), isNull);
    expect(fastingDay(p, DateTime.utc(2027, 1, 12)), 29);
    expect(fastingDay(p, DateTime.utc(2027, 1, 13)), isNull);
    await p.setInt('fast.days', 30);
    expect(fastingDay(p, DateTime.utc(2027, 1, 13)), 30);
  });
  test(
    'Gentle start is opt-in, persisted and sent with playback options',
    () async {
      final choice = AzanSettings.from(p);
      expect(choice.fade, false);
      choice.fade = true;
      await choice.write(p);
      expect(AzanSettings.from(p).options['fade'], true);
      expect(p.getStringList('prayer.alerts'), isNull);
    },
  );
  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          theme: barakaTheme(palette: Appearance.emerald),
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'One minute test is separate, cancellable and does not change prayer modes',
    (tester) async {
      await show(tester, AlarmCheck(AzanSettings({}, fade: true)));
      expect(find.text('Battery saver is on'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Test in one minute'),
        160,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Test in one minute'));
      await tester.pumpAndSettle();
      expect(
        calls.singleWhere((c) => c.method == 'test').arguments['fade'],
        true,
      );
      await tester.tap(find.textContaining('Cancel test'));
      await tester.pumpAndSettle();
      expect(testing, false);
      expect(calls.where((c) => c.method == 'schedule'), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Journal does not reveal contents before device authentication', (
    tester,
  ) async {
    await p.setBool('private.journal', true);
    await show(
      tester,
      const JournalGate(child: Scaffold(body: Text('private text'))),
    );
    expect(find.text('private text'), findsNothing);
    await tester.tap(find.text('Unlock my journal'));
    await tester.pumpAndSettle();
    expect(find.text('private text'), findsNothing);
    allow = true;
    await tester.tap(find.text('Unlock my journal'));
    await tester.pumpAndSettle();
    expect(find.text('private text'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('private text'), findsNothing);
  });
}
