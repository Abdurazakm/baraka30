import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/language_catalog.dart';
import '../../services/notification_service.dart';
import '../khatmah/plan.dart' show dayId;
import '../khatmah/reminders.dart' show PrayerCalendar;
import 'records.dart';
import 'store.dart';

/// One reminder on an open date.
class StreakAlert {
  const StreakAlert(this.slot, this.date, this.at);
  final StreakSlot slot;
  final String date;
  final DateTime at;

  String get key => '$date/${slot.name}';

  /// Invitations only. Never mention what a reader might lose.
  String get body => switch (slot) {
    StreakSlot.morning =>
      'Begin your day with a few minutes of Quran reading or Dhikr.',
    StreakSlot.maghrib =>
      "A few minutes of Quran reading or Dhikr can complete today's goal.",
    StreakSlot.night =>
      'There is still time for a few minutes of Quran reading or Dhikr today.',
  };
}

/// Plans optional reminders. Android checks this plan again at each delivery,
/// so it never sends one for a completed or finished day. They stay separate
/// from Khatmah, Adhkar and prayer alerts.
class StreakAlerts {
  static const channel = MethodChannel('baraka30/streak');
  static const payload = 'streak';
  static const days = 14;

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static List<StreakAlert> plan({
    required DateTime now,
    required Set<StreakSlot> enabled,
    required int Function(StreakSlot) time,
    required bool complete,
    required DateTime? Function(DateTime date) maghrib,
  }) {
    final result = <StreakAlert>[];
    for (int offset = complete ? 1 : 0; offset < days; offset++) {
      final date = DateTime(now.year, now.month, now.day + offset);
      for (final slot in StreakSlot.values) {
        if (!enabled.contains(slot)) continue;
        final minutes = time(slot);
        final at = slot == StreakSlot.maghrib
            ? maghrib(date)?.toLocal().add(Duration(minutes: minutes))
            : DateTime(
                date.year,
                date.month,
                date.day,
                minutes ~/ 60,
                minutes % 60,
              );
        // A reminder belongs to its own date, never to the next one.
        if (at == null || dayId(at) != dayId(date)) continue;
        result.add(StreakAlert(slot, dayId(date), at));
      }
    }
    return result;
  }

  static List<StreakAlert> _current(StreakStore store) {
    final enabled = store.reminders;
    if (enabled.isEmpty) return const [];
    try {
      if (!store.tracking) return const [];
      final calendar = PrayerCalendar(store.prefs);
      return plan(
        now: StreakStore.clock(),
        enabled: enabled,
        time: store.settings.time,
        complete: store.day(StreakStore.today).active,
        maghrib: (date) => calendar.times(date).elementAtOrNull(3),
      );
    } on Exception {
      // An unreadable record cannot show whether today is open. Stay silent.
      return const [];
    }
  }

  static String _encode(StreakStore store, List<StreakAlert> alerts) {
    final language = InterfaceLanguage.fromCode(
      store.prefs.getString('app_language_code'),
    );
    return jsonEncode({
      'channel': language.localize('Daily Baraka Streak'),
      'quran': language.localize('Read Quran'),
      'adhkar': language.localize('Open Adhkar'),
      'rows': [
        for (final alert in alerts)
          {
            'key': alert.key,
            'date': alert.date,
            // A chosen clock time follows the phone to another time zone.
            // Maghrib is an exact moment in the chosen city.
            if (alert.slot == StreakSlot.maghrib)
              'at': alert.at.millisecondsSinceEpoch
            else
              'minute': store.settings.time(alert.slot),
            'body': language.localize(alert.body),
          },
      ],
    });
  }

  /// Ask for permission, then make sure these reminders are not switched off
  /// in the phone's settings.
  static Future<void> allow(SharedPreferences prefs) async {
    await NotificationService.instance.requestAlarmNotificationAccess();
    final label = InterfaceLanguage.fromCode(
      prefs.getString('app_language_code'),
    ).localize('Daily Baraka Streak');
    if (await channel.invokeMethod<bool>('allowed', label) != true) {
      throw StateError('Permission unavailable');
    }
  }

  static Future<bool> sync(StreakStore store) async {
    if (!supported) return store.reminders.isEmpty;
    try {
      final plan = _encode(store, _current(store));
      return await channel.invokeMethod<bool>('sync', plan) ?? false;
    } catch (_) {
      debugPrint('Streak reminder update failed');
      return false;
    }
  }

  /// Receive taps while the app is open, and the one that opened it.
  static Future<void> connect() async {
    if (!supported) return;
    channel.setMethodCallHandler((call) async {
      if (call.method == 'open') _open(call.arguments);
    });
    _open(await channel.invokeMethod<Object>('launch'));
  }

  static void disconnect() => channel.setMethodCallHandler(null);

  static void _open(Object? destination) {
    if (destination is! String) return;
    NotificationService.instance.tap.value = NotificationTap(
      payload,
      destination,
    );
  }
}
