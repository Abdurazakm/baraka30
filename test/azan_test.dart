import 'package:baraka30/appearance.dart';
import 'package:baraka30/features/adhkar/perpetual.dart';
import 'package:baraka30/screens/prayer_alerts.dart';
import 'package:baraka30/services/azan.dart';
import 'package:baraka30/services/notification_service.dart';
import 'package:baraka30/services/prayer_schedule.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences p;
  const notifications = MethodChannel(
    'dexterous.com/flutter/local_notifications',
  );
  const timezone = MethodChannel('flutter_timezone');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final requests = <MethodCall>[];
  bool allowNotifications = true, allowAlarms = false, allowScreen = true;
  setUp(() async {
    requests.clear();
    allowNotifications = true;
    allowAlarms = false;
    allowScreen = true;
    messenger.setMockMethodCallHandler(
      NotificationService.dhikrChannel,
      (call) async => true,
    );
    messenger.setMockMethodCallHandler(timezone, (call) async => 'Asia/Riyadh');
    messenger.setMockMethodCallHandler(notifications, (call) async {
      requests.add(call);
      return switch (call.method) {
        'initialize' => true,
        'requestNotificationsPermission' ||
        'areNotificationsEnabled' => allowNotifications,
        'requestExactAlarmsPermission' => allowAlarms,
        'requestFullScreenIntentPermission' => allowScreen,
        'pendingNotificationRequests' => [],
        _ => null,
      };
    });
    addTearDown(() {
      for (final channel in [
        timezone,
        NotificationService.dhikrChannel,
        notifications,
        AzanDevice.channel,
        AzanDevice.widgetChannel,
      ]) {
        messenger.setMockMethodCallHandler(channel, null);
      }
    });
    SharedPreferences.setMockInitialValues({
      'prayer.city': 'Riyadh',
      'prayer.alerts': <String>['fajr'],
    });
    p = await SharedPreferences.getInstance();
  });
  test(
    'Prayer reminder tones use separate channels and survive renewal',
    () async {
      final channels = <String>{};
      for (final tone in PrayerTone.values) {
        final config = AzanSettings(
          {},
          tone: tone,
          voice: 'madinah',
          fajr: 'malmo',
        );
        await config.write(p);
        final saved = AzanSettings.from(p);
        expect(saved.tone, tone);
        expect(saved.options['voice'], 'madinah');
        expect(saved.options['fajr'], 'malmo');
        final android = prayerNotificationDetails(saved.tone).android!;
        expect(android.enableVibration, tone != PrayerTone.silent);
        expect(
          android.playSound,
          [PrayerTone.device, PrayerTone.chime].contains(tone),
        );
        expect(android.sound != null, tone == PrayerTone.chime);
        channels.add(android.channelId);
      }
      expect(channels, hasLength(4));
      for (final minutes in prayerLeadMinutes) {
        expect(
          alertPlan(p, DateTime.utc(2026, 12, 10), {'dhuhr'}, minutes),
          isNotEmpty,
        );
      }
    },
  );

  test(
    'Upgrade checks existing permission without prompting or undoing opt-outs',
    () async {
      final service = NotificationService.instance;
      await service.initialize();
      allowNotifications = false;
      await service.upgradeDhikr(p);
      expect(p.containsKey(PerpetualDhikr.key), isFalse);
      allowNotifications = true;
      await service.upgradeDhikr(p);
      expect(PerpetualDhikr.read(p).enabled, isTrue);
      expect(
        requests.where((c) => c.method == 'requestNotificationsPermission'),
        isEmpty,
      );
      await service.changeDhikr(PerpetualDhikr(enabled: false));
      await p.remove(NotificationService.defaultsKey);
      await service.upgradeDhikr(p);
      expect(PerpetualDhikr.read(p).enabled, isFalse);
      expect(p.containsKey('listen.reminder'), isFalse);
    },
  );

  test(
    'Declining setup defaults is remembered without asking for permission',
    () async {
      final service = NotificationService.instance;
      await service.initialize();
      await service.configureDefaults(p, dhikr: false, daily: false);
      await service.configureDefaults(p, dhikr: true, daily: true);
      expect(PerpetualDhikr.read(p).enabled, isFalse);
      expect(p.containsKey('listen.reminder'), isFalse);
      expect(
        requests.where((c) => c.method == 'requestNotificationsPermission'),
        isEmpty,
      );
    },
  );

  testWidgets(
    'First setup asks before scheduling, handles denial and saves five full calls without duplicates',
    (tester) async {
      await p.remove('prayer.alerts');
      final plans = <Map>[];
      messenger.setMockMethodCallHandler(AzanDevice.channel, (call) async {
        if (call.method == 'status') {
          return {
            'exact': false,
            'notify': allowNotifications,
            'sound': true,
            'screen': false,
          };
        }
        if (call.method == 'schedule') plans.add(call.arguments as Map);
        return null;
      });
      messenger.setMockMethodCallHandler(
        AzanDevice.widgetChannel,
        (call) async => null,
      );
      allowNotifications = false;
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => PrayerAlerts(
                      p,
                      firstSetup: !p.containsKey('prayer.alerts'),
                    ),
                  ),
                ),
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5 full Azan'), findsOneWidget);
      final lockSwitch = find.widgetWithText(
        SwitchListTile,
        'Full screen when locked',
      );
      expect(tester.widget<SwitchListTile>(lockSwitch).value, isTrue);
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Perpetual Dhikr'),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<SwitchListTile>(
              find.widgetWithText(SwitchListTile, 'Daily and weekly reminders'),
            )
            .value,
        isTrue,
      );
      expect(requests, isEmpty);
      expect(p.containsKey('prayer.alerts'), false);
      Future<void> save() async {
        await tester.tap(find.text('Allow and save'));
        await tester.pumpAndSettle();
      }

      await save();
      expect(requests.last.method, 'requestNotificationsPermission');
      expect(plans, isEmpty);
      expect(p.containsKey('prayer.alerts'), false);
      expect(p.containsKey(PerpetualDhikr.key), isFalse);
      allowNotifications = true;
      await save();
      expect(requests.last.method, 'requestExactAlarmsPermission');
      expect(PerpetualDhikr.read(p).enabled, isTrue);
      expect(PerpetualDhikr.read(p).recite, isTrue);
      expect(p.getString('azkar.am.time'), '07:00');
      expect(p.getString('listen.reminder'), '19:00');
      expect(p.getStringList('seerah.alerts'), prayerKeys);
      expect(p.getString('iftar_time'), NotificationService.cityTime);
      expect(plans, isEmpty);
      expect(p.containsKey('azan.full'), false);
      allowAlarms = true;
      await save();
      expect(
        requests.where((c) => c.method == 'requestFullScreenIntentPermission'),
        hasLength(1),
      );
      expect(plans, hasLength(1));
      expect(plans.single['popup'], isTrue);
      expect(p.getBool('azan.popup'), isTrue);
      expect(find.text('Start'), findsOneWidget);
      expect(AzanSettings.from(p).full, prayerKeys.toSet());
      expect(plans.single['requireExact'], true);
      expect(
        (plans.single['events'] as List).map((e) => e['key']).toSet(),
        prayerKeys.toSet(),
      );
      final ids = requests
          .where((c) => c.method == 'zonedSchedule')
          .map((c) => c.arguments['id'] as int)
          .toSet();
      expect(ids.where((id) => id >= 2300 && id < 2340), isEmpty);
      expect(ids, containsAll([3000, 3001, 3002, 7312, 42000, 42008]));

      // Declining lock-screen access must leave the five audio calls enabled.
      requests.clear();
      plans.clear();
      allowScreen = false;
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save alerts'));
      await tester.pumpAndSettle();
      expect(find.text('Start'), findsOneWidget);
      expect(
        requests.any((c) => c.method == 'requestFullScreenIntentPermission'),
        isTrue,
      );
      expect(plans.single['popup'], isFalse);
      expect(AzanSettings.from(p).popup, isFalse);
      expect(AzanSettings.from(p).full, prayerKeys.toSet());

      // Reopen the saved plan and change every prayer to reminders.
      requests.clear();
      plans.clear();
      allowAlarms = false;
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }

      await tap('All prayers');
      await tap('Notification only');
      expect(find.textContaining('0 full Azan'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Reminder sound'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tap('Device default');
      await tap('Soft chime');
      await tap('Save alerts');
      expect(p.getStringList('prayer.alerts'), prayerKeys);
      expect(AzanSettings.from(p).full, isEmpty);
      expect(AzanSettings.from(p).tone, PrayerTone.chime);
      expect(
        requests.any((call) => call.method == 'requestExactAlarmsPermission'),
        false,
      );
      final reminders = requests.where(
        (call) =>
            call.method == 'zonedSchedule' &&
            call.arguments['id'] >= 2300 &&
            call.arguments['id'] < 2340,
      );
      expect(
        reminders,
        isNotEmpty,
        reason: requests.map((c) => c.method).join(', '),
      );
      expect(
        reminders.first.arguments['platformSpecifics']['channelId'],
        'prayer_chime',
      );
      expect(plans.single['events'], isEmpty);
      expect(
        requests.any((c) => c.method == 'requestFullScreenIntentPermission'),
        isFalse,
      );
    },
  );

  test(
    'Lock-screen defaults apply only when the user has no saved choice or old plan',
    () async {
      await p.remove('prayer.alerts');
      expect(AzanSettings.from(p).popup, isTrue);
      await p.setBool('azan.popup', false);
      expect(AzanSettings.from(p).popup, isFalse);
      await p.setStringList('prayer.alerts', ['fajr']);
      await p.setBool('azan.popup', true);
      expect(AzanSettings.from(p).popup, isTrue);
    },
  );

  test(
    'Legacy reminders never opt into playback or lock-screen alerts',
    () async {
      var config = AzanSettings.from(p);
      expect(config.full, isEmpty);
      expect(config.popup, isFalse);
      config.full.addAll(['fajr', 'isha']);
      config.voice = 'second';
      config.fajr = 'content://local/dawn';
      config.days = 5;
      config.volume = 40;
      await config.write(p);
      final saved = AzanSettings.from(p);
      expect(saved.full, {'fajr'});
      expect(saved.fajr, 'content://local/dawn');
      expect(saved.voice, 'second');
      expect(saved.volume, 40);
      expect(saved.days, 5);
    },
  );
  test(
    '30 days of distinct prayer instants, independent of early reminders',
    () async {
      final now = DateTime.utc(2026, 12, 14, 21);
      await p.setInt('prayer.early', 15);
      final config = AzanSettings(prayerKeys.toSet());
      final events = config.events(p, now);
      expect(events.length, 150);
      final at = events.map((e) => e['at'] as int).toList();
      expect(at.toSet().length, 150);
      expect(at, orderedEquals([...at]..sort()));
      final times = calculate(
        selectedPlace(p)!,
        DateTime.utc(2026, 12, 15),
        false,
      )!;
      expect(at.first, times.fajr.millisecondsSinceEpoch);
      expect(events.first['key'], 'fajr');
      expect(events.last['key'], 'isha');
      expect(config.events(p, times.fajr).first['key'], 'dhuhr');
      await p.remove('prayer.city');
      expect(config.events(p, now), isEmpty);
    },
  );
  test(
    'Weekday mask filters by city date and carries language labels',
    () async {
      await p.setString('app_language_code', 'am');
      final config = AzanSettings({'fajr'}, days: 1 << 1);
      final events = config.events(p, DateTime.utc(2026, 12, 14, 21));
      expect(events.length, 5);
      expect(events.first['name'], 'ፈጅር');
      for (final item in events) {
        final utc = DateTime.fromMillisecondsSinceEpoch(
          item['at'] as int,
          isUtc: true,
        );
        expect(utc.add(const Duration(hours: 3)).weekday, DateTime.tuesday);
      }
    },
  );
  testWidgets(
    'Prayer mode, preview and denied access leave saved preferences unchanged',
    (tester) async {
      final calls = <MethodCall>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(AzanDevice.channel, (call) async {
        calls.add(call);
        if (call.method == 'status') {
          return {
            'exact': false,
            'screen': false,
            'sound': true,
            'notify': true,
          };
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(AzanDevice.channel, null),
      );
      tester.view.physicalSize = const Size(390, 870);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(theme: barakaTheme(), home: PrayerAlerts(p)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Notification only'), findsOneWidget);
      await tester.tap(find.text('Fajr').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Full Azan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save alerts'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('or choose notification only'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byTooltip('Preview Fajr'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Preview Fajr'));
      await tester.pumpAndSettle();
      expect(calls.last.method, 'preview');
      expect(calls.last.arguments['dawn'], true);
      await tester.tap(find.text('Ahmed Khalaf · Fajr'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Preview Besim Azemi · Malmö'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments['fajr'], 'malmo');
      await tester.tap(find.text('Besim Azemi · Malmö'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ahmed Khalaf · 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ahmed Khalaf · 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Madinah · Al-Masjid an-Nabawi'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Preview Other prayers'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Preview Other prayers'));
      await tester.pumpAndSettle();
      expect(calls.last.arguments['voice'], 'madinah');
      expect(calls.last.arguments['fajr'], 'malmo');
      expect(calls.any((x) => x.method == 'schedule'), false);
      expect(p.containsKey('azan.full'), false);
    },
  );
}
