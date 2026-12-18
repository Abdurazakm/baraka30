import 'package:baraka30/services/content_store.dart';
import 'language_catalog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'prayer_schedule.dart';
import 'places.dart';

enum PrayerTone { device, chime, vibrate, silent }

class AzanSettings {
  AzanSettings(
    this.full, {
    this.voice = 'first',
    this.fajr = 'dawn',
    this.volume = 70,
    this.popup = true,
    this.fade = false,
    this.days = 127,
    this.tone = PrayerTone.device,
  });
  final Set<String> full;
  String voice, fajr;
  int volume, days;
  bool popup;
  bool fade;
  PrayerTone tone;
  factory AzanSettings.from(SharedPreferences p) {
    final enabled = p.getStringList('prayer.alerts') ?? [];
    return AzanSettings(
      (p.getStringList('azan.full') ?? [])
          .where((s) => enabled.contains(s) && prayerKeys.contains(s))
          .toSet(),
      voice: p.getString('azan.voice') ?? 'first',
      fajr: p.getString('azan.fajr') ?? 'dawn',
      volume: (p.getInt('azan.volume') ?? 70).clamp(10, 100),
      // Older reminder plans predate the lock-screen preference.
      popup:
          p.getBool('azan.popup') ??
          (AzanDevice.supported && !p.containsKey('prayer.alerts')),
      fade: p.getBool('azan.fade') ?? false,
      days: p.getInt('azan.days') ?? 127,
      tone:
          PrayerTone.values
              .where((v) => v.name == p.getString('azan.tone'))
              .firstOrNull ??
          PrayerTone.device,
    );
  }
  Future<void> write(SharedPreferences p) async {
    if (!await p.setStringList('azan.full', full.toList()) ||
        !await p.setString('azan.voice', voice) ||
        !await p.setString('azan.fajr', fajr) ||
        !await p.setInt('azan.volume', volume) ||
        !await p.setBool('azan.popup', popup) ||
        !await p.setBool('azan.fade', fade) ||
        !await p.setInt('azan.days', days) ||
        !await p.setString('azan.tone', tone.name)) {
      throw StateError('Azan preferences');
    }
  }

  // The weekday belongs to the prayer in its city, even across midnight.
  List<Map<String, Object>> events(SharedPreferences p, DateTime now) {
    final place = selectedPlace(p);
    if (place == null || full.isEmpty || days == 0) return [];
    final city = p.getString('prayer.city');
    final local = prayerClock(now, city);
    final labels = InterfaceLanguage.fromCode(
      p.getString('app_language_code'),
    ).prayerNames;
    final result = <Map<String, Object>>[];
    for (var d = 0; d <= 30; d++) {
      final date = DateTime.utc(local.year, local.month, local.day + d);
      if ((days & (1 << (date.weekday - 1))) == 0) continue;
      final times = calculate(
        place,
        date,
        p.getBool('prayer.hanafi') ?? false,
        method: prayerMethod(p),
      );
      if (times == null) continue;
      for (final e in schedule(times).entries) {
        final key = e.key.name;
        if (!full.contains(key) ||
            !e.value.isAfter(now) ||
            e.value.isAfter(now.add(const Duration(days: 30)))) {
          continue;
        }
        final wall = prayerClock(e.value, city);
        result.add({
          'at': e.value.millisecondsSinceEpoch,
          'key': key,
          'name': labels[prayerKeys.indexOf(key)],
          'clock':
              "${wall.hour.toString().padLeft(2, '0')}:${wall.minute.toString().padLeft(2, '0')}",
        });
      }
    }
    result.sort((a, b) => (a['at'] as int).compareTo(b['at'] as int));
    return result;
  }

  Map<String, Object> get options => {
    'voice': voice,
    'fajr': fajr,
    'volume': volume,
    'popup': popup,
    'fade': fade,
  };
}

class AzanDevice {
  static const widgetChannel = MethodChannel('baraka30/widget');
  static Future<void> updateWidget(SharedPreferences p) async {
    if (!supported) return;
    try {
      final data = AzanSettings(prayerKeys.toSet()).events(p, DateTime.now());
      final language = InterfaceLanguage.fromCode(
        p.getString('app_language_code'),
      );
      await widgetChannel.invokeMethod<void>('plan', {
        'events': data,
        'labels': {
          for (final label in const [
            'Adhkar',
            'Azan preview',
            'Azan · Tap for prayer screen',
            'Baraka',
            'Before sleep',
            'Camera permission needed',
            'Camera unavailable',
            'Check calibration',
            'Check silent mode, Do Not Disturb, alarm volume and audio file.',
            'Close',
            'Close camera',
            'Compass unavailable',
            'Dhuhr',
            'Evening',
            'Facing the Qibla',
            'Fajr',
            'Finding north…',
            'Hold phone upright',
            'Keep playing in background',
            'Low accuracy · Calibrate',
            'Madinah · Al-Masjid an-Nabawi',
            'Morning',
            'Open prayer times',
            'Prayer time · Audio unavailable or silenced',
            'Quran',
            'Stop Azan',
            'Test alarm',
            'Time for prayer',
            'Turn left',
            'Turn right',
            'Waiting for compass',
            'Your recording',
          ])
            label: language.localize(label == 'Adhkar' ? 'Azkar' : label),
        },
        'am': p.getString('app_language_code') == 'am',
      });
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  static const channel = MethodChannel('baraka30/azan');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<Map<String, bool>> status() async =>
      await channel.invokeMapMethod<String, bool>('status') ?? {};
  static Future<void> settings(String page) => channel.invokeMethod<void>(page);
  static Future<String?> choose() => channel.invokeMethod<String>('choose');
  static Future<void> preview(AzanSettings settings, bool dawn, bool am) async {
    await ContentStore.azan(dawn ? settings.fajr : settings.voice);
    await channel.invokeMethod<void>('preview', {
      ...settings.options,
      'dawn': dawn,
      'reduced':
          (await SharedPreferences.getInstance()).getBool('ui.easyRead') ??
          false,
      'am': am,
    });
  }

  static Future<void> schedule(
    SharedPreferences p,
    AzanSettings settings, {
    bool requireExact = false,
  }) async {
    if (!supported) return;
    final events = settings.events(p, DateTime.now());
    if (requireExact && settings.full.isNotEmpty && events.isEmpty) {
      throw StateError('No valid schedule');
    }
    await channel.invokeMethod<void>('schedule', {
      ...settings.options,
      'reduced': p.getBool('ui.easyRead') ?? false,
      'events': events,
      'am': p.getString('app_language_code') == 'am',
      'requireExact': requireExact && settings.full.isNotEmpty,
      'localZone': (p.getString('prayer.city') ?? '').isEmpty,
    });
  }
}
