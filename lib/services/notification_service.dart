import 'language_catalog.dart';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import '../features/adhkar/perpetual.dart';
import '../features/khatmah/store.dart';
import 'khatmah.dart';
import 'reading_targets.dart';
import 'azan.dart';
import 'places.dart';
import 'prayer_schedule.dart';
import 'daily_checklist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class AlarmAccessDenied implements Exception {}

/// Where a tapped reminder leads. The app shell opens it after startup.
class NotificationTap {
  const NotificationTap(this.payload, this.action);
  final String payload;
  final String? action;
}

// Android fixes sound and vibration when a channel is first created.
// Keep the original channel for users who customized it in system settings.
NotificationDetails prayerNotificationDetails(PrayerTone tone) {
  final (id, label) = switch (tone) {
    PrayerTone.device => ('prayer_reminders', 'Prayer reminders'),
    PrayerTone.chime => ('prayer_chime', 'Prayer reminders · Chime'),
    PrayerTone.vibrate => ('prayer_vibrate', 'Prayer reminders · Vibrate'),
    PrayerTone.silent => ('prayer_silent', 'Prayer reminders · Silent'),
  };
  return NotificationDetails(
    android: AndroidNotificationDetails(
      id,
      label,
      importance: tone == PrayerTone.silent ? Importance.low : Importance.high,
      visibility: NotificationVisibility.secret,
      playSound: tone == PrayerTone.device || tone == PrayerTone.chime,
      sound: tone == PrayerTone.chime
          ? const RawResourceAndroidNotificationSound('prayer_chime')
          : null,
      enableVibration: tone != PrayerTone.silent,
    ),
    iOS: DarwinNotificationDetails(presentSound: tone != PrayerTone.silent),
  );
}

class NotificationService {
  NotificationService._();

  AppLanguage _language(SharedPreferences prefs) =>
      InterfaceLanguage.fromCode(prefs.getString('app_language_code'));

  Future<void> _scheduleListening(SharedPreferences prefs, TimeOfDay time) {
    final l = _language(prefs);
    return _scheduleDaily(
      id: 7312,
      title: l.localize('Time for Quran'),
      body: l.localize('Listen or review a few ayahs.'),
      time: time,
    );
  }

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  final prayerUpdateFailed = ValueNotifier<bool>(false);

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz.initializeTimeZones();
    final timeZoneName = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(timeZoneName));

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _tapped,
    );

    _initialized = true;
  }

  /// Holds one tap until the app shell is ready to open its destination.
  final tap = ValueNotifier<NotificationTap?>(null);

  void _tapped(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;
    tap.value = NotificationTap(payload, response.actionId);
  }

  bool _launchRead = false;

  /// Pick up the tap that opened Baraka from a closed state, only once.
  Future<void> readLaunchTap() async {
    if (_launchRead) return;
    await initialize();
    _launchRead = true;
    final details = await _plugin.getNotificationAppLaunchDetails();
    final response = details?.notificationResponse;
    if (details?.didNotificationLaunchApp != true || response == null) return;
    _tapped(response);
  }

  static const keys = [
    'suhoor_time',
    'iftar_time',
    'azkar.am.time',
    'azkar.pm.time',
  ];
  Future<void> requestAlarmNotificationAccess() => _permission();
  Future<void> _permission() async {
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    final allowed = android != null
        ? await android.requestNotificationsPermission()
        : await ios?.requestPermissions(alert: true, sound: true);
    if (allowed != true) {
      throw StateError('Permission unavailable');
    }
  }

  Future<void> preview(String message) async {
    await _permission();
    await _plugin.show(
      1099,
      'Baraka',
      message,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'preview',
          'Test reminder',
          visibility: NotificationVisibility.secret,
          importance: Importance.high,
        ),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }

  Future<void> listeningReminder(TimeOfDay? time) async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    if (time == null) {
      await _plugin.cancel(7312);
      await prefs.remove('listen.reminder');
      return;
    }
    await _permission();
    await _scheduleListening(prefs, time);
    await prefs.setString(
      'listen.reminder',
      '${time.hour}:${time.minute.toString().padLeft(2, "0")}',
    );
  }

  Future<void>? _dailyUpdates;

  static const dhikrChannel = MethodChannel('baraka30/dhikr');
  static bool get supportsDhikr =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const defaultsKey = 'notifications.defaults.v1';
  static const cityTime = 'prayer-city';

  // Run once, after the setup screen's explicit permission action. Store
  // the opt-out too, since turning off daily reminders removes their keys.
  Future<void> configureDefaults(
    SharedPreferences p, {
    required bool dhikr,
    required bool daily,
    bool reciteDhikr = true,
  }) => _queueDaily(() async {
    if (!supportsDhikr || p.containsKey(defaultsKey)) return;
    if (dhikr || daily) await _permission();
    if (!p.containsKey(PerpetualDhikr.key)) {
      await _writeDhikr(
        p,
        PerpetualDhikr(enabled: dhikr, recite: dhikr && reciteDhikr),
        edited: true,
      );
    }
    if (daily) {
      final city = selectedPlace(p) != null;
      final times = {
        if (city) keys[0]: cityTime,
        if (city) keys[1]: cityTime,
        keys[2]: '07:00',
        keys[3]: '18:00',
        'listen.reminder': '19:00',
        'worship.time.0': '09:00',
        'worship.time.1': '06:00',
        'worship.time.2': '06:00',
      };
      for (final entry in times.entries) {
        if (!p.containsKey(entry.key)) {
          await p.setString(entry.key, entry.value);
        }
      }
      if (city && !p.containsKey('seerah.alerts')) {
        await p.setStringList('seerah.alerts', prayerKeys);
        await p.setInt('seerah.delay', 30);
      }
      if (city && !p.containsKey(KhatmahStore.key)) {
        for (final prayer in prayerKeys) {
          final key = 'worship.$prayer';
          if (!p.containsKey(key)) await p.setInt(key, 15);
        }
        await p.setBool('worship.linked', true);
      }
      await _restoreNow(null);
    }
    if (!await p.setBool(defaultsKey, true)) {
      throw StateError('Reminder settings');
    }
  });

  // Older installs have no defaults marker. Only migrate an unconfigured
  // Dhikr plan when the user already enabled alerts and Android allows them.
  // Absent daily times can be deliberate deletions, so leave those alone.
  Future<void> upgradeDhikr(SharedPreferences p) => _queueDaily(() async {
    if (!supportsDhikr ||
        p.containsKey(defaultsKey) ||
        p.containsKey(PerpetualDhikr.key) ||
        (p.getStringList('prayer.alerts') ?? []).isEmpty) {
      return;
    }
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await android?.areNotificationsEnabled() != true) return;
    await _writeDhikr(p, PerpetualDhikr(enabled: true), edited: true);
    await p.setBool(defaultsKey, true);
  });

  Future<void> changeDhikr(PerpetualDhikr options) => _queueDaily(() async {
    final p = await SharedPreferences.getInstance();
    if (options.enabled && !PerpetualDhikr.read(p).enabled) await _permission();
    await _writeDhikr(p, options, edited: true);
  });

  Future<void> refreshDhikr() => _queueDaily(() async {
    if (!supportsDhikr) return;
    final p = await SharedPreferences.getInstance();
    if (!p.containsKey(PerpetualDhikr.key)) return;
    final options = PerpetualDhikr.read(p);
    if (options.enabled) await _writeDhikr(p, options, edited: false);
  });

  Future<void> testDhikr(PerpetualDhikr options, String id) =>
      _queueDaily(() async {
        await _permission();
        await _createDhikrChannel(options);
        final p = await SharedPreferences.getInstance();
        if (await dhikrChannel.invokeMethod<bool>('test', {
              'plan': options.encode(p, DateTime.now()),
              'id': id,
            }) !=
            true) {
          throw StateError('Test notification unavailable');
        }
      });

  Future<void> _createDhikrChannel(PerpetualDhikr options) async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()!;
    final style = options.delivery;
    await android.createNotificationChannel(
      AndroidNotificationChannel(
        options.channel,
        switch (style) {
          DhikrDelivery.banner => 'Dhikr · Banner',
          DhikrDelivery.vibration => 'Dhikr · Gentle vibration',
          DhikrDelivery.silent => 'Dhikr · Silent',
        },
        importance: switch (style) {
          DhikrDelivery.banner => Importance.high,
          DhikrDelivery.vibration => Importance.defaultImportance,
          DhikrDelivery.silent => Importance.low,
        },
        playSound: style == DhikrDelivery.banner,
        enableVibration: style == DhikrDelivery.vibration,
        vibrationPattern: style == DhikrDelivery.vibration
            ? Int64List.fromList([0, 90])
            : null,
        showBadge: false,
      ),
    );
  }

  Future<void> _writeDhikr(
    SharedPreferences p,
    PerpetualDhikr options, {
    required bool edited,
  }) async {
    final raw = p.get(PerpetualDhikr.key);
    final old = raw is String ? raw : null;
    final next = options.encode(p, DateTime.now());
    if (options.enabled) await _createDhikrChannel(options);
    try {
      if (old != next && !await p.setString(PerpetualDhikr.key, next)) {
        throw StateError('Dhikr preferences unavailable');
      }
      if (await dhikrChannel.invokeMethod<bool>('sync', edited) != true) {
        throw StateError('Dhikr notifications unavailable');
      }
    } catch (_) {
      // Keep a committed opt-out even if Android is temporarily unreachable.
      // Delivery re-reads this preference before posting any outstanding alert.
      if (options.enabled && edited && old != next) {
        if (old == null) {
          await p.remove(PerpetualDhikr.key);
        } else {
          await p.setString(PerpetualDhikr.key, old);
        }
        await dhikrChannel.invokeMethod<bool>('sync', true);
      } else {
        await p.reload();
      }
      rethrow;
    }
  }

  Future<void> _queueDaily(Future<void> Function() operation) {
    final work = (_dailyUpdates ?? Future<void>.value()).then(
      (_) => operation(),
    );
    final tail = _dailyUpdates = work.catchError((Object _) {});
    return work.whenComplete(() {
      if (identical(tail, _dailyUpdates)) _dailyUpdates = null;
    });
  }

  Future<void> change(int index, TimeOfDay? time, String title) =>
      _queueDaily(() => _changeNow(index, time, title));

  Future<void> _changeNow(int index, TimeOfDay? time, String title) async {
    final p = await SharedPreferences.getInstance();
    final automatic = index < 2 && p.getString(keys[index]) == cityTime;
    if (time == null) {
      if (automatic) await _clearFasting(index);
      await _plugin.cancel(1001 + index);
      if (index == 2 || index == 3) await _clearDatedSession(index - 2);
      await p.remove(keys[index]);
      return;
    }
    await _permission();
    await _scheduleDaily(
      id: 1001 + index,
      title: title,
      body: 'Baraka',
      time: time,
    );
    if (automatic) await _clearFasting(index);
    await p.setString(
      keys[index],
      "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}",
    );
  }

  // Allocate eight IDs per city-based reminder. Never repeat a fixed
  // clock time as Fajr or Maghrib on subsequent dates.
  int _fastingBase(int index) => 42000 + index * 8;

  Future<void> _clearFasting(int index) async {
    for (var day = 0; day < 8; day++) {
      await _plugin.cancel(_fastingBase(index) + day);
    }
  }

  Future<void> _refreshFasting(SharedPreferences p) async {
    for (var i = 0; i < 2; i++) {
      if (p.getString(keys[i]) != cityTime) continue;
      final events = alertPlan(
        p,
        DateTime.now(),
        {i == 0 ? 'fajr' : 'maghrib'},
        i == 0 ? 30 : 0,
        beforeFajr: i == 0,
      );
      await _clearFasting(i);
      for (final (day, event) in events.indexed) {
        await _plugin.zonedSchedule(
          _fastingBase(i) + day,
          _language(p).localize(i == 0 ? 'Suhoor' : 'Iftar'),
          'Baraka',
          tz.TZDateTime.from(event.time, tz.local),
          worshipDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }

  Future<void>? _pendingPrayers;

  Future<void> _replace(
    List<PrayerAlert> plan,
    int early,
    AppLanguage language,
    PrayerTone tone,
  ) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final item in pending) {
      if (item.id >= 2300 && item.id < 2340) await _plugin.cancel(item.id);
    }
    final names = language.prayerNames;
    for (final entry in plan) {
      if (!entry.time.isAfter(DateTime.now())) continue;
      final name = names[prayerKeys.indexOf(entry.prayer)];
      await _plugin.zonedSchedule(
        entry.id,
        name,
        early == 0
            ? 'Baraka'
            : language
                  .localize('{minutes} minutes before {prayer}')
                  .replaceAll('{minutes}', '$early')
                  .replaceAll('{prayer}', name),
        tz.TZDateTime.from(entry.time, tz.local),
        prayerNotificationDetails(tone),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> setPrayerAlerts(
    SharedPreferences p,
    List<String> keys,
    int early, {
    AzanSettings? settings,
  }) async {
    if (keys.isNotEmpty) {
      await _permission();
      if (AzanDevice.supported &&
          settings != null &&
          settings.full.isNotEmpty) {
        final access = await AzanDevice.status();
        if (access['notify'] != true) throw StateError('Azan channel blocked');
        final android = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (access['exact'] != true) {
          if (await android?.requestExactAlarmsPermission() != true) {
            throw AlarmAccessDenied();
          }
        }
        if (settings.popup && access['screen'] != true) {
          // Lock-screen access is optional. Keep the audio plan if declined.
          try {
            settings.popup =
                await android?.requestFullScreenIntentPermission() == true;
          } on PlatformException {
            settings.popup = false;
          } on MissingPluginException {
            settings.popup = false;
          }
        }
      }
    } else {
      await initialize();
    }
    final old = p.getStringList('prayer.alerts') ?? [];
    final oldAzan = AzanSettings.from(p);
    final oldEarly = p.getInt('prayer.early') ?? 0;
    try {
      if (!await p.setInt('prayer.early', early) ||
          !await p.setStringList('prayer.alerts', keys)) {
        throw StateError('Preferences');
      }
      if (settings != null) await settings.write(p);
      await renewPrayers(force: true, strict: true);
    } catch (_) {
      await p.setInt('prayer.early', oldEarly);
      await p.setStringList('prayer.alerts', old);
      await oldAzan.write(p);
      await renewPrayers(force: true);
      rethrow;
    }
  }

  Future<void> renewPrayers({bool force = false, bool strict = false}) {
    final job = (_pendingPrayers ?? Future<void>.value()).then((_) async {
      if (!_initialized) return;
      final p = await SharedPreferences.getInstance();
      final enabled = (p.getStringList('prayer.alerts') ?? []).toSet();
      await AzanDevice.updateWidget(p);
      if (force || p.containsKey('mosque.reminder')) {
        await _renewFriday(p);
      }
      if (p.containsKey('routine.beforeFajr')) {
        final lead = p.getInt('routine.beforeFajr') ?? 0;
        final language = _language(p);
        for (int d = 0; d <= 7; d++) {
          await _plugin.cancel(2470 + d);
        }
        if (lead != 0) {
          final calls = alertPlan(
            p,
            DateTime.now(),
            {'fajr'},
            lead,
            beforeFajr: true,
          );
          for (final (i, event) in calls.indexed) {
            await _plugin.zonedSchedule(
              2470 + i,
              language.localize('Tahajjud'),
              language.localize('Your pre-Fajr reminder'),
              tz.TZDateTime.from(event.time, tz.local),
              const NotificationDetails(
                android: AndroidNotificationDetails(
                  'prayer_reminders',
                  'Prayer reminders',
                  importance: Importance.high,
                  visibility: NotificationVisibility.secret,
                ),
                iOS: DarwinNotificationDetails(),
              ),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              uiLocalNotificationDateInterpretation:
                  UILocalNotificationDateInterpretation.absoluteTime,
            );
          }
        }
      }
      await _queueDaily(() => _refreshFasting(p));
      if (p.containsKey('worship.linked')) {
        await _linked(p);
      } else if (defaultTargetPlatform == TargetPlatform.android &&
          p.containsKey(KhatmahStore.key) &&
          KhatmahStore(p).plan.afterPrayer) {
        await KhatmahStore(p).refresh();
      }
      if (p.containsKey('seerah.alerts')) await _refreshSeerah(p);
      if (enabled.isEmpty && !force) return;
      final early = p.getInt('prayer.early') ?? 0;
      final azan = AzanSettings.from(p);
      if (AzanDevice.supported) {
        await AzanDevice.schedule(p, azan, requireExact: strict);
      }
      // A full call always starts at prayer time. Lead time adds a separate reminder.
      final normal = early == 0 && AzanDevice.supported
          ? enabled.difference(azan.full)
          : enabled;
      final reminders = alertPlan(p, DateTime.now(), normal, early);
      final city = p.getString('prayer.city');
      reminders.removeWhere((event) {
        final day = prayerClock(
          event.time.add(Duration(minutes: early)),
          city,
        ).weekday;
        return (azan.days & (1 << (day - 1))) == 0;
      });
      await _replace(reminders, early, _language(p), azan.tone);
    });
    final tail = _pendingPrayers = job.then<void>(
      (_) {
        prayerUpdateFailed.value = false;
      },
      onError: (Object e) {
        prayerUpdateFailed.value = true;
        debugPrint('Prayer reminder update failed');
      },
    );
    return job.whenComplete(() {
      if (identical(_pendingPrayers, tail)) _pendingPrayers = null;
    });
  }

  Future<void> _renewFriday(SharedPreferences p) async {
    await _plugin.cancel(2460);
    if (p.getBool('mosque.reminder') != true) return;
    final minutes = p.getInt('mosque.friday');
    final city = p.getString('prayer.city');
    if (minutes == null || selectedPlace(p) == null) return;
    final zone = zoneIds[city];
    final loc = zone == null ? tz.local : tz.getLocation(zone);
    final local = tz.TZDateTime.now(loc);
    final delta = (DateTime.friday - local.weekday) % 7;
    tz.TZDateTime when(int days) => tz.TZDateTime(
      loc,
      local.year,
      local.month,
      local.day + days,
      minutes ~/ 60,
      minutes % 60,
    ).subtract(const Duration(minutes: 15));
    final first = when(delta);
    final at = first.isAfter(local) ? first : when(delta + 7);
    await _plugin.zonedSchedule(
      2460,
      _language(p).localize('Friday congregation'),
      _language(p).localize('Your mosque reminder'),
      at,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'prayer_reminders',
          'Prayer reminders',
          importance: Importance.high,
          visibility: NotificationVisibility.secret,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> refreshSession(int slot) async {
    if (!_initialized) return;
    final p = await SharedPreferences.getInstance();
    if (!p.containsKey(keys[slot + 2])) return;
    try {
      await restore(only: slot + 2);
    } catch (_) {
      debugPrint('Unable to refresh session reminder');
    }
  }

  Future<void> restore({int? only}) async {
    await Future.wait([
      _queueDaily(() => _restoreNow(only)),
      if (only == null) refreshDhikr(),
    ]);
  }

  Future<void> _restoreNow(int? only) async {
    final prefs = await SharedPreferences.getInstance();
    if (only == null) {
      final listen = parseTime(prefs.getString('listen.reminder'));
      if (listen != null) await _scheduleListening(prefs, listen);
      for (var i = 0; i < 13; i++) {
        final time = parseTime(prefs.getString('worship.time.$i'));
        if (time != null) await _worship(prefs, i, time);
      }
    }
    final labels = [
      'Suhoor',
      'Iftar',
      'Morning Azkar',
      'Evening Azkar',
    ].map(_language(prefs).localize).toList();
    for (int i = 0; i < keys.length; i++) {
      if (only != null && i != only) continue;
      final time = parseTime(prefs.getString(keys[i]));
      if (time != null) {
        await _scheduleDaily(
          id: 1001 + i,
          title: labels[i],
          body: 'Baraka',
          time: time,
        );
      }
    }
  }

  static const weekly = [
    'Friday · Surah Al-Kahf',
    'Monday · Fasting reminder',
    'Thursday · Fasting reminder',
  ];
  static const worshipDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'baraka30_reminders',
      'Daily reminders',
      importance: Importance.high,
      visibility: NotificationVisibility.secret,
    ),
    iOS: DarwinNotificationDetails(),
  );
  Future<void> setWorship(int i, TimeOfDay? time) async {
    final p = await SharedPreferences.getInstance();
    if (time == null) {
      await initialize();
      await _plugin.cancel(3000 + i);
      await p.remove('worship.time.$i');
      return;
    }
    await _permission();
    await _worship(p, i, time);
    await p.setString(
      'worship.time.$i',
      '${time.hour}:${time.minute.toString().padLeft(2, "0")}',
    );
  }

  Future<void> _worship(SharedPreferences p, int i, TimeOfDay time) async {
    final title = i < 3
        ? _language(p).localize(weekly[i])
        : p.getString('worship.name.$i') ?? 'Baraka';
    if (i >= 3) {
      await _scheduleDaily(
        id: 3000 + i,
        title: title,
        body: 'Baraka',
        time: time,
      );
      return;
    }
    final next = _nextInstanceOfTime(time, false);
    final add =
        ([DateTime.friday, DateTime.monday, DateTime.thursday][i] -
            next.weekday) %
        7;
    final at = tz.TZDateTime(
      tz.local,
      next.year,
      next.month,
      next.day + add,
      time.hour,
      time.minute,
    );
    await _plugin.zonedSchedule(
      3000 + i,
      title,
      'Baraka',
      at,
      worshipDetails,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  /// Update the optional library reminders. An area without a time is off.
  Future<void> syncLibrary(
    List<({int id, String payload, String body, TimeOfDay? time})> rows,
  ) => _queueDaily(() async {
    await initialize();
    final language = _language(await SharedPreferences.getInstance());
    for (final row in rows) {
      final time = row.time;
      if (time == null) {
        await _plugin.cancel(row.id);
        continue;
      }
      await _plugin.zonedSchedule(
        row.id,
        'Baraka',
        language.localize(row.body),
        _nextInstanceOfTime(time, false),
        const NotificationDetails(
          iOS: DarwinNotificationDetails(),
          android: AndroidNotificationDetails(
            'baraka30_reminders',
            'Daily reminders',
            channelDescription: 'Personal daily reminders.',
            visibility: NotificationVisibility.secret,
            importance: Importance.high,
          ),
        ),
        payload: row.payload,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  });

  // Keep Seerah independent of Quran quotas, Adhan and their notification IDs.
  Future<void> setSeerahAlerts(Set<String> keys, int delay) async {
    if (!prayerKeys.toSet().containsAll(keys) ||
        ![5, 15, 30, 60].contains(delay)) {
      throw ArgumentError('Invalid Seerah schedule');
    }
    final p = await SharedPreferences.getInstance();
    if (keys.isNotEmpty) {
      if (alertPlan(p, DateTime.now(), keys, 0).isEmpty) {
        throw StateError('Choose a city');
      }
      await _permission();
    } else {
      await initialize();
    }
    final previous = p.getStringList('seerah.alerts') ?? <String>[];
    final oldDelay = p.getInt('seerah.delay') ?? 15;
    await _pendingPrayers;
    await p.setStringList('seerah.alerts', keys.toList());
    await p.setInt('seerah.delay', delay);
    try {
      await _refreshSeerah(p);
    } catch (_) {
      await p.setStringList('seerah.alerts', previous);
      await p.setInt('seerah.delay', oldDelay);
      await _refreshSeerah(p);
      rethrow;
    }
  }

  Future<void> _refreshSeerah(SharedPreferences p) async {
    final keys = (p.getStringList('seerah.alerts') ?? []).toSet();
    final delay = Duration(minutes: p.getInt('seerah.delay') ?? 15);
    final now = DateTime.now();
    for (final item in await _plugin.pendingNotificationRequests()) {
      if (item.id >= 7500 && item.id < 7540) await _plugin.cancel(item.id);
    }
    if (keys.isEmpty) {
      await p.remove('seerah.alerts');
      return;
    }
    final tasks = switch (p.getString('app_language_code')) {
      'ar' => [
        'اقرأ قصة اليوم',
        'تصفح المصادر',
        'استكشف شخصيات السيرة',
        'اكتب تأملك',
        'راجع ما تعلمت',
      ],
      'am' => [
        'የዛሬውን ታሪክ ያንብቡ',
        'ምንጮቹን ይመልከቱ',
        'ሰዎችን ይወቁ',
        'ሐሳብዎን ይጻፉ',
        'የተማሩትን ይከልሱ',
      ],
      _ => [
        'Read today’s story',
        'Explore the sources',
        'Meet the companions',
        'Reflect on today’s reading',
        'Recall what you learned',
      ],
    };
    for (final event in alertPlan(p, now.subtract(delay), keys, 0)) {
      final at = event.time.add(delay);
      if (!at.isAfter(now)) continue;
      await _plugin.zonedSchedule(
        7500 + event.id - 2300,
        'Baraka · ${_language(p).localize('Seerah')}',
        _language(p).localize(tasks[prayerKeys.indexOf(event.prayer)]),
        tz.TZDateTime.from(at, tz.local),
        worshipDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  Future<void> linkReading(String key, int? delay) async {
    final p = await SharedPreferences.getInstance();
    if (delay != null) {
      await _permission();
      if (alertPlan(p, DateTime.now(), {key}, 0).isEmpty) {
        throw StateError('Choose a city');
      }
    } else {
      await initialize();
    }
    final previous = p.getInt('worship.$key');
    Future<void> save(int? v) async {
      if (v == null) {
        await p.remove('worship.$key');
      } else {
        await p.setInt('worship.$key', v);
      }
      await p.setBool('worship.linked', true);
      await renewPrayers();
    }

    try {
      await save(delay);
    } catch (_) {
      await save(previous);
      rethrow;
    }
  }

  Future<void> _linked(SharedPreferences p) async {
    for (int i = 0; i < 40; i++) {
      await _plugin.cancel(3100 + i);
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      await KhatmahStore(p).syncDelays();
      await p.remove('worship.linked');
      return;
    }
    final plan = Khatmah(p);
    if (plan.paused) return;
    final keys = prayerKeys.where((k) => p.containsKey('worship.$k')).toSet();
    final now = DateTime.now();
    for (final event in alertPlan(
      p,
      now.subtract(const Duration(hours: 1)),
      keys,
      0,
    )) {
      final at = event.time.add(
        Duration(minutes: p.getInt('worship.${event.prayer}')!),
      );
      final day = prayerClock(event.time, p.getString('prayer.city'));
      final pages = quota(
        plan.target(day),
        5,
        prayerKeys.indexOf(event.prayer),
      );
      if (!at.isAfter(now) || pages == 0) continue;
      await _plugin.zonedSchedule(
        3100 + event.id - 2300,
        '${_language(p).localize('Quran')} · ${_language(p).prayerNames[prayerKeys.indexOf(event.prayer)]}',
        '$pages ${_language(p).localize('pages')}',
        tz.TZDateTime.from(at, tz.local),
        worshipDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
    if (keys.isEmpty) await p.remove('worship.linked');
  }

  static int sessionBase(int slot) => 41000 + slot * 32;

  // Android re-evaluates repeating time-only requests against today's clock.
  // A completed session needs calendar dates to exclude the rest of today.
  static List<tz.TZDateTime> datedSessionTimes(
    tz.TZDateTime now,
    TimeOfDay time, {
    required bool completed,
  }) {
    if (!completed ||
        time.hour * 60 + time.minute < now.hour * 60 + now.minute) {
      return [];
    }
    return [
      for (int offset = 1; offset <= 30; offset++)
        tz.TZDateTime(
          now.location,
          now.year,
          now.month,
          now.day + offset,
          time.hour,
          time.minute,
        ),
    ];
  }

  Future<void> _clearDatedSession(int slot) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final first = sessionBase(slot);
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (request.id >= first && request.id < first + 30) {
        await _plugin.cancel(request.id);
      }
    }
  }

  Future<void> _scheduleDaily({
    required int id,
    required String title,
    required String body,
    required TimeOfDay time,
  }) async {
    final p = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().split('T').first;
    final skip =
        id >= 1003 &&
        id <= 1004 &&
        DailyChecklist.sessionDone(p, today, id - 1003);
    final scheduled = _nextInstanceOfTime(time, skip);
    const details = NotificationDetails(
      iOS: DarwinNotificationDetails(),
      android: AndroidNotificationDetails(
        'baraka30_reminders',
        'Daily reminders',
        channelDescription: 'Personal daily reminders.',
        visibility: NotificationVisibility.secret,
        importance: Importance.high,
        priority: Priority.high,
      ),
    );

    if (defaultTargetPlatform == TargetPlatform.android &&
        (id == 1003 || id == 1004)) {
      final slot = id - 1003;
      final dates = datedSessionTimes(
        tz.TZDateTime.now(tz.local),
        time,
        completed: skip,
      );
      if (dates.isNotEmpty) {
        await _plugin.cancel(id);
        for (final (i, date) in dates.indexed) {
          await _plugin.zonedSchedule(
            sessionBase(slot) + i,
            title,
            body,
            date,
            details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
        return;
      }
      await _clearDatedSession(slot);
    }
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      scheduled,
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  TimeOfDay? parseTime(String? value) {
    if (value == null || value.isEmpty) {
      return null;
    }
    final parts = value.split(':');
    if (parts.length != 2) {
      return null;
    }
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null ||
        minute == null ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return TimeOfDay(hour: hour, minute: minute);
  }

  tz.TZDateTime _nextInstanceOfTime(TimeOfDay time, bool skip) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (skip || !scheduled.isAfter(now)) {
      scheduled = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        time.hour,
        time.minute,
      );
    }
    return scheduled;
  }
}
