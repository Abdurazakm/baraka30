import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../data/tasbih.dart';
import '../../services/places.dart';
import '../../services/prayer_schedule.dart';
import 'dhikr_meanings.dart';

enum DhikrDelivery { banner, vibration, silent }

enum DhikrMode { gentle, daily, frequent, friday, personal }

class Remembrance {
  final String id, title, arabic, latin, note;
  const Remembrance(this.id, this.title, this.arabic, this.latin, this.note);

  factory Remembrance.fromTasbih(String id, String note) {
    final p = tasbihPhrases.firstWhere((p) => p.id == id);
    return Remembrance(id, p.title, p.arabic, p.latin, note);
  }

  Map<String, String> get card => {
    'id': id,
    'text': arabic,
    'latin': latin,
    'note': note,
  };
}

const _four = 'One of the four phrases dearest to Allah · Muslim 2137a';
final everydayPhrases = [
  const Remembrance(
    'salawat',
    'Salawat',
    'اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
    'Allahumma salli wa sallim ‘ala nabiyyina Muhammad',
    'Allah blesses tenfold for one blessing on the Prophet ﷺ · Muslim 408',
  ),
  const Remembrance(
    'repent',
    'Istighfar',
    'أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
    'Astaghfirullah wa atubu ilayh',
    'The Prophet ﷺ sought forgiveness over 70 times a day · Bukhari 6307',
  ),
  Remembrance.fromTasbih('glory', _four),
  Remembrance.fromTasbih('praise', _four),
  const Remembrance(
    'tahlil',
    'Tahlil',
    'لَا إِلٰهَ إِلَّا اللَّهُ',
    'La ilaha illallah',
    _four,
  ),
  Remembrance.fromTasbih('greater', _four),
  Remembrance.fromTasbih(
    'thanks',
    'The Prophet ﷺ encouraged this praise morning and evening · Muslim 2692',
  ),
  const Remembrance(
    'hawqalah',
    'Hawqalah',
    'لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
    'La hawla wa la quwwata illa billah',
    'A treasure of Paradise · Bukhari 6384',
  ),
  const Remembrance(
    'pair',
    'Two beloved phrases',
    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
    'SubhanAllahi wa bihamdihi, SubhanAllahil-‘Azim',
    'Two easy phrases that weigh heavily on the scales · Bukhari 6406',
  ),
];

class PerpetualDhikr {
  static const key = 'dhikr.reminders.v1';
  static const minMinutes = 15, maxMinutes = 1440;
  static Set<String> get all => everydayPhrases.map((p) => p.id).toSet();
  final bool enabled, friday;
  final bool prayerQuiet;
  final bool focus, hidePersonal, widgetPersonal;
  final int pauseUntil;
  final int start, end, interval;
  final DhikrDelivery delivery;
  final bool recite;
  final Set<String> ids;
  final Map<String, String> library;
  final Set<String> favorites;
  String get personal => library['personal'] ?? '';
  DhikrMode get mode => friday
      ? DhikrMode.friday
      : switch (interval) {
          180 => DhikrMode.gentle,
          60 => DhikrMode.daily,
          30 => DhikrMode.frequent,
          _ => DhikrMode.personal,
        };

  PerpetualDhikr preset(DhikrMode mode) => switch (mode) {
    DhikrMode.gentle => copyWith(interval: 180, friday: false),
    DhikrMode.daily => copyWith(interval: 60, friday: false),
    DhikrMode.frequent => copyWith(interval: 30, friday: false),
    DhikrMode.friday => copyWith(friday: true, ids: {...ids, 'salawat'}),
    DhikrMode.personal => copyWith(friday: false),
  };

  PerpetualDhikr({
    this.enabled = false,
    this.friday = false,
    this.prayerQuiet = false,
    this.focus = true,
    this.hidePersonal = true,
    this.widgetPersonal = false,
    this.pauseUntil = 0,
    this.start = 420,
    this.end = 1320,
    this.interval = 60,
    this.delivery = DhikrDelivery.banner,
    bool recite = false,
    Set<String>? ids,
    String personal = '',
    Map<String, String>? library,
    Set<String> favorites = const {},
  }) : recite = recite && delivery == DhikrDelivery.banner,
       ids = Set.unmodifiable(ids ?? all),
       favorites = Set.unmodifiable(favorites),
       library = Map.unmodifiable(
         library ?? {if (personal.isNotEmpty) 'personal': personal},
       );

  List<Remembrance> get phrases => [
    ...everydayPhrases,
    for (final entry in library.entries)
      Remembrance(entry.key, 'Personal', entry.value, '', ''),
  ];
  List<Remembrance> get pool =>
      phrases.where((p) => ids.contains(p.id)).toList();

  PerpetualDhikr putPhrase(String value, {String? editId}) {
    final text = value.trim();
    final key =
        editId ??
        (library.isEmpty
            ? 'personal'
            : 'personal.${DateTime.now().microsecondsSinceEpoch}');
    if (phrases.any((p) => p.id != key && p.arabic == text)) {
      throw ArgumentError('Duplicate');
    }
    return copyWith(library: {...library, key: text}, ids: {...ids, key});
  }

  PerpetualDhikr removePhrase(String key) => copyWith(
    library: {...library}..remove(key),
    ids: {...ids}..remove(key),
    favorites: {...favorites}..remove(key),
  );

  bool get valid =>
      pool.isNotEmpty &&
      start != end &&
      start >= 0 &&
      start < 1440 &&
      end >= 0 &&
      end < 1440 &&
      interval >= minMinutes &&
      interval <= maxMinutes &&
      library.entries.every(
        (e) =>
            e.key.startsWith('personal') &&
            e.value.isNotEmpty &&
            e.value == e.value.trim() &&
            e.value.runes.length <= 120,
      );

  PerpetualDhikr copyWith({
    bool? enabled,
    bool? friday,
    bool? prayerQuiet,
    bool? focus,
    bool? hidePersonal,
    bool? widgetPersonal,
    int? pauseUntil,
    int? start,
    int? end,
    int? interval,
    DhikrDelivery? delivery,
    bool? recite,
    Set<String>? ids,
    Map<String, String>? library,
    Set<String>? favorites,
  }) => PerpetualDhikr(
    enabled: enabled ?? this.enabled,
    prayerQuiet: prayerQuiet ?? this.prayerQuiet,
    focus: focus ?? this.focus,
    hidePersonal: hidePersonal ?? this.hidePersonal,
    widgetPersonal: widgetPersonal ?? this.widgetPersonal,
    pauseUntil: enabled == false ? 0 : pauseUntil ?? this.pauseUntil,
    friday: (friday ?? this.friday) && (ids ?? this.ids).contains('salawat'),
    start: start ?? this.start,
    end: end ?? this.end,
    interval: interval ?? this.interval,
    delivery:
        delivery ?? (recite == true ? DhikrDelivery.banner : this.delivery),
    recite: recite ?? this.recite,
    ids: ids ?? this.ids,
    library: library ?? this.library,
    favorites: favorites ?? this.favorites,
  );

  static PerpetualDhikr read(SharedPreferences prefs) {
    final raw = prefs.get(key);
    if (raw is! String) return PerpetualDhikr();
    try {
      final m = jsonDecode(raw) as Map;
      final options = PerpetualDhikr(
        enabled: m['enabled'],
        friday: m['friday'],
        prayerQuiet: m['prayerQuiet'] == true,
        focus: m['focus'] != false,
        hidePersonal: m['hidePersonal'] != false,
        widgetPersonal: m['widgetPersonal'] == true,
        pauseUntil: m['pauseUntil'] ?? 0,
        start: m['start'],
        end: m['end'],
        interval: m['interval'],
        delivery: DhikrDelivery.values.byName(m['delivery']),
        recite: m['recite'] == true,
        ids: Set<String>.from(m['ids']),
        personal: m['personal'] ?? '',
        library: m['library'] == null
            ? null
            : Map<String, String>.from(m['library']),
        favorites: Set<String>.from(m['favorites'] ?? []),
      );
      if (options.valid) return options;
    } on Object {
      // A damaged record must never opt the user in.
    }
    return PerpetualDhikr();
  }

  String get channel => 'baraka_dhikr_${delivery.name}';

  // A single committed snapshot lets the receiver run offline without
  // starting a Flutter engine or storing a queue of individual notifications.
  String encode(SharedPreferences p, DateTime now) {
    if (!valid) throw ArgumentError('Invalid dhikr settings');
    return jsonEncode({
      'enabled': enabled,
      'friday': friday,
      'prayerQuiet': prayerQuiet,
      'focus': focus,
      'hidePersonal': hidePersonal,
      'widgetPersonal': widgetPersonal,
      'pauseUntil': pauseUntil,
      'prayers': enabled && prayerQuiet ? prayerInstants(p, now) : [],
      'start': start,
      'end': end,
      'interval': interval,
      'delivery': delivery.name,
      'recite': recite,
      'ids': ids.toList(),
      'library': library,
      'favorites': favorites.toList(),
      'channel': channel,
      'cards': [
        for (final phrase in pool)
          {
            ...phrase.card,
            'meaning': dhikrMeaning(
              phrase.id,
              p.getString('app_language_code'),
            ),
          },
      ],
      'action': switch (p.getString('app_language_code')) {
        'ar' => 'ذكرت +١',
        'am' => 'አነበብኩ +1',
        'om' => 'Dubbise +1',
        'ti' => 'ኣንቢበ +1',
        'so' => 'Waan akhriyey +1',
        _ => 'Recited +1',
      },
      'windows': enabled && friday && ids.contains('salawat')
          ? fridayWindows(p, now)
          : [],
    });
  }
}

// Reuse a year's prayer instants while the user edits their settings.
// These absolute times work even when the device and prayer city differ.
Object? _prayerKey;
List<int> _prayerCache = const [];
List<int> prayerInstants(SharedPreferences p, DateTime now) {
  final place = selectedPlace(p);
  if (place == null) return [];
  final today = prayerClock(now, p.getString('prayer.city'));
  final day = DateTime.utc(today.year, today.month, today.day);
  final method = prayerMethod(p);
  final hanafi = p.getBool('prayer.hanafi') ?? false;
  final key = (day, place.latitude, place.longitude, method, hanafi);
  if (_prayerKey != key) {
    final instants = <int>[];
    for (var i = -1; i <= 370; i++) {
      final times = calculate(
        place,
        day.add(Duration(days: i)),
        hanafi,
        method: method,
      );
      if (times != null) {
        instants.addAll(
          schedule(times).values.map((v) => v.millisecondsSinceEpoch),
        );
      }
    }
    _prayerKey = key;
    _prayerCache = List.unmodifiable(instants..sort());
  }
  return _prayerCache;
}

DateTime? nextDhikrMaghrib(SharedPreferences p, DateTime now) {
  final plan = alertPlan(p, now, {'maghrib'}, 0);
  return plan.isEmpty ? null : plan.first.time;
}

// Project the actual prayer timetable, including calculation-method offsets.
// Renewed at app startup, on schedule refresh and on prayer location changes.
// No fixed sunset fallback when the location or the calculation is unavailable.
List<List<int>> fridayWindows(SharedPreferences p, DateTime now) {
  final place = selectedPlace(p);
  if (place == null) return [];
  final zone = zoneIds[p.getString('prayer.city')];
  final today = zone == null
      ? now.toLocal()
      : tz.TZDateTime.from(now, tz.getLocation(zone));
  final first = DateTime.utc(
    today.year,
    today.month,
    today.day - (today.weekday - DateTime.thursday) % 7,
  );
  final method = prayerMethod(p);
  final hanafi = p.getBool('prayer.hanafi') ?? false;
  DateTime? maghrib(DateTime date) =>
      calculate(place, date, hanafi, method: method)?.maghrib;
  final windows = <List<int>>[];
  for (int i = 0; i < 54; i++) {
    final thursday = first.add(Duration(days: 7 * i));
    final start = maghrib(thursday);
    final end = maghrib(thursday.add(const Duration(days: 1)));
    if (start != null &&
        end != null &&
        end.isAfter(start) &&
        end.isAfter(now)) {
      windows.add([start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    }
  }
  return windows;
}
