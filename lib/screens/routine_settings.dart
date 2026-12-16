import 'package:baraka30/services/interface_text.dart';
import '../services/daily_checklist.dart';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../features/adhkar/data/library.dart';
import '../features/adhkar/reader.dart';
import '../services/places.dart';
import '../services/prayer_schedule.dart';
import '../services/ethiopian_date.dart';
import '../services/app_language.dart';
import '../services/baraka_calendar.dart';
import '../widgets/dual_calendar.dart';
import '../services/notification_service.dart';
import '../services/azan.dart';
import 'passage_screen.dart';
import 'azkar_screen.dart' show dayKey, words;
import 'setup_screen.dart' show choosePrayerLocation, usePrayerDevice;
import '../services/prayer_location.dart';
import 'journal_screen.dart';

Future<void> readChapter(
  BuildContext context,
  SharedPreferences p,
  int id,
) async {
  final library = await AdhkarRepository.load();
  if (!context.mounted) return;
  final category = library.categories
      .where((item) => item.id == id)
      .firstOrNull;
  if (category == null) return;
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          AdhkarDetailScreen(category: category, store: ReadingStore(p)),
    ),
  );
}

int? fastingDay(SharedPreferences p, DateTime date) {
  final start = DateTime.tryParse(p.getString('fast.start') ?? '');
  if (start == null) return null;
  final n =
      DateTime.utc(
        date.year,
        date.month,
        date.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;
  return n > 0 && n <= (p.getInt('fast.days') ?? 29) ? n : null;
}

({String key, int minutes})? iqamah(
  SharedPreferences p,
  PrayerTimes times,
  DateTime now,
) {
  for (final e in schedule(times).entries.toList().reversed) {
    if (now.isBefore(e.value)) continue;
    final delay = p.getInt('mosque.${e.key.name}') ?? 0;
    final left = e.value.add(Duration(minutes: delay)).difference(now);
    if (left.isNegative || left == Duration.zero) return null;
    return (key: e.key.name, minutes: (left.inMilliseconds / 60000).ceil());
  }
  return null;
}

String moment(PrayerTimes times, DateTime now) {
  if (now.isBefore(times.fajr)) return 'night';
  if (now.isBefore(times.dhuhr)) return 'morning';
  if (now.isBefore(times.asr)) return 'noon';
  if (now.isBefore(times.isha)) return 'evening';
  return 'bed';
}

class TodayTools extends StatelessWidget {
  const TodayTools(
    this.p, {
    required this.now,
    required this.times,
    this.embedded = false,
    super.key,
  });
  final bool embedded;
  final SharedPreferences p;
  final DateTime now;
  final PrayerTimes times;
  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final city = p.getString('prayer.city');
    final date = prayerClock(now, city);
    final day = fastingDay(p, date);
    final at = moment(times, now);
    final pending = iqamah(p, times, now);
    final fri = p.getInt('mosque.friday');
    final friday = date.weekday == DateTime.friday;
    final clock = TimeOfDay(
      hour: (fri ?? 0) ~/ 60,
      minute: (fri ?? 0) % 60,
    ).format(context);
    final latest = schedule(
      times,
    ).entries.where((x) => !now.isBefore(x.value)).lastOrNull;
    final justCalled =
        latest != null && now.difference(latest.value).inMinutes < 20;
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    Widget link(IconData icon, String label, VoidCallback tap) => ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right),
      onTap: tap,
    );
    String time(DateTime instant) =>
        TimeOfDay.fromDateTime(prayerClock(instant, city)).format(context);
    final slot = at == 'morning'
        ? 0
        : at == 'evening'
        ? 1
        : null;
    final finished =
        slot != null && DailyChecklist.sessionDone(p, dayKey(now), slot);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 2),
          child: Row(
            children: [
              Icon(Icons.schedule_rounded, size: 18, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('Right now', 'አሁን'),
                  style: text.labelLarge?.copyWith(color: colors.primary),
                ),
              ),
              if (city != null)
                Flexible(
                  child: Text(
                    city,
                    textAlign: TextAlign.end,
                    style: text.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (pending != null)
          ListTile(
            leading: const Icon(Icons.timer_outlined),
            title: Text(
              t(
                interfaceText(context, "Iqamah in {v0} min", [pending.minutes]),
                'ኢቃማ በ${pending.minutes} ደቂቃ',
              ),
            ),
            subtitle: Text(t('Your mosque interval', 'የእርስዎ መስጂድ ሰዓት')),
          ),
        if (justCalled)
          link(
            Icons.volume_up_outlined,
            t('Dua after Azan', 'ከአዛን በኋላ ዱዓ'),
            () => readChapter(context, p, 15),
          ),
        if (latest != null &&
            now.difference(latest.value).inMinutes >= 10 &&
            now.difference(latest.value).inMinutes < 55)
          link(
            Icons.menu_book_rounded,
            t('After prayer', 'ከሰላት በኋላ'),
            () => readChapter(context, p, 25),
          ),
        if (friday)
          link(
            Icons.mosque_outlined,
            [
              if (fri != null)
                t(interfaceText(context, "Jumuah {v0}", [clock]), 'ጁምዓ $clock'),
              t('Surah Al-Kahf', 'ሱረቱል ከህፍ'),
            ].join(' · '),
            () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PassageScreen(
                  surah: 18,
                  ayah: 1,
                  prefs: p,
                  language: t('en', 'am') == 'am'
                      ? QuranLanguage.amharic
                      : QuranLanguage.english,
                ),
              ),
            ),
          ),
        if (day != null)
          ListTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text(
              t(
                interfaceText(context, "Your Ramadan · Day {v0}", [day]),
                'የእርስዎ ረመዳን · ቀን $day',
              ),
            ),
            subtitle: Text(
              t(
                interfaceText(context, "Fajr {v0} · Maghrib {v1}", [
                  time(times.fajr),
                  time(times.maghrib),
                ]),
                'ፈጅር ${time(times.fajr)} · መግሪብ ${time(times.maghrib)}',
              ),
            ),
            onTap: () => readChapter(context, p, 68),
          ),
        if (finished && !friday && !justCalled && day == null)
          link(
            Icons.auto_stories_outlined,
            t('Explore the daily lesson', 'ዕለታዊ ትምህርት'),
            () => Navigator.pushNamed(context, '/lesson'),
          ),
        if (!finished)
          switch (at) {
            'night' => link(
              Icons.nightlight_outlined,
              t('Night prayer · After Witr', 'የሌሊት ሰላት · ከዊትር በኋላ'),
              () => readChapter(context, p, 33),
            ),
            'morning' => link(
              Icons.wb_sunny_outlined,
              t('Morning Adhkar', 'የጠዋት አዝካር'),
              () => readChapter(context, p, 133),
            ),
            'evening' => link(
              Icons.wb_twilight,
              t('Evening Adhkar', 'የማታ አዝካር'),
              () => readChapter(context, p, 134),
            ),
            'bed' => link(
              Icons.bedtime_outlined,
              t('Before sleep', 'ከመተኛት በፊት'),
              () => readChapter(context, p, 28),
            ),
            _ => link(
              Icons.edit_note,
              t('Review today’s journal', 'የዛሬ ማስታወሻ'),
              () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => JournalScreen(initial: date)),
              ),
            ),
          },
        if (p.getBool('prayer.ethiopian') == true)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              EthiopianDate.fromCivil(date).label(t('en', 'am') == 'am'),
              style: text.labelLarge?.copyWith(color: colors.primary),
            ),
          ),
      ],
    );
    return embedded ? content : Card(child: content);
  }
}

class RoutineSettings extends StatefulWidget {
  const RoutineSettings(this.p, {super.key});
  final SharedPreferences p;
  @override
  State<RoutineSettings> createState() => _RoutineState();
}

class _RoutineState extends State<RoutineSettings> {
  int _pickerVersion = 0;
  bool _changingTravel = false;
  SharedPreferences get p => widget.p;
  String t(String a, String b) => words(context, a, b);
  String? zone;
  @override
  void initState() {
    super.initState();
    PrayerLocation.of(p).addListener(_refreshLocation);
    if (AzanDevice.supported) readZone();
  }

  void _refreshLocation() {
    if (mounted) setState(() {});
  }

  Future<void> _setTravel(bool value) async {
    setState(() => _changingTravel = true);
    try {
      final location = PrayerLocation.of(p);
      if (value &&
          location.status != LocationStatus.ready &&
          !await usePrayerDevice(context, p)) {
        return;
      }
      if (!await location.setTravel(value)) {
        throw StateError('Location updates unavailable');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppStrings.of(context).locationUnableMessage()),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _changingTravel = false);
    }
  }

  @override
  void dispose() {
    PrayerLocation.of(p).removeListener(_refreshLocation);
    super.dispose();
  }

  Future<void> readZone() async {
    try {
      final result = await AzanDevice.channel.invokeMapMethod<String, dynamic>(
        'health',
      );
      if (mounted) setState(() => zone = result?['zone'] as String?);
    } catch (_) {}
  }

  Future<void> change(String key, Object? value) async {
    if (value == null) {
      await p.remove(key);
    }
    if (value is String) {
      await p.setString(key, value);
    }
    if (value is int) {
      await p.setInt(key, value);
    }
    if (value is bool) {
      await p.setBool(key, value);
    }
    if (mounted) setState(() {});
    locationChanges.value++;
  }

  @override
  Widget build(BuildContext context) {
    final now = prayerClock(DateTime.now(), p.getString('prayer.city'));
    final friday = p.getInt('mosque.friday');
    final start = DateTime.tryParse(p.getString('fast.start') ?? '');
    final shift = hijriShift(p);
    final calendar = CalendarText(AppStrings.of(context).language, shift);
    final names = AppStrings.of(context).language.prayerNames;
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 0, 4),
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    );
    return Scaffold(
      appBar: AppBar(title: Text(t('Daily routines', 'ዕለታዊ ተግባራት'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            value: p.getBool('home.guidance') ?? false,
            title: Text(t('Time-based Home suggestions', 'ጊዜን የተከተሉ ጥቆማዎች')),
            subtitle: Text(
              t(
                'Uses the city and prayer times you select. Hidden in Simple Home.',
                'የተመረጠውን ከተማ እና የሰላት ሰዓት ይጠቀማል።',
              ),
            ),
            onChanged: (v) => change('home.guidance', v),
          ),
          heading(t('Tahajjud reminder', 'የተሀጁድ ማስታወሻ')),
          DropdownButtonFormField<int>(
            initialValue: p.getInt('routine.beforeFajr') ?? 0,
            isExpanded: true,
            items: [
              for (final lead in [0, 15, 30, 45, 60, 90])
                DropdownMenuItem(
                  value: lead,
                  child: Text(
                    lead == 0
                        ? t('Off', 'ዝግ')
                        : t(
                            interfaceText(context, "{v0} min before Fajr", [
                              lead,
                            ]),
                            'ከፈጅር $lead ደቂቃ በፊት',
                          ),
                  ),
                ),
            ],
            onChanged: (v) async {
              if (v == null) return;
              try {
                if (v > 0) {
                  if (selectedPlace(p) == null) {
                    throw StateError('Choose a city');
                  }
                  await NotificationService.instance
                      .requestAlarmNotificationAccess();
                }
                await change('routine.beforeFajr', v);
              } catch (_) {
                if (!context.mounted) return;
                setState(() => _pickerVersion++);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      t(
                        'Check city and notification access.',
                        'ከተማ እና የማሳወቂያ ፈቃድ ያረጋግጡ።',
                      ),
                    ),
                  ),
                );
              }
            },
            key: ValueKey(_pickerVersion),
          ),
          Text(
            t(
              'Personal reminder only. Reopen weekly. Android may deliver it late.',
              'የግል ማሳሰቢያ ብቻ። በየሳምንቱ ይክፈቱ።',
            ),
          ),
          heading(t('Travel', 'ጉዞ')),
          ListTile(
            leading: const Icon(Icons.travel_explore),
            title: Text(
              p.getString('prayer.city') ??
                  (selectedPlace(p) == null
                      ? t('Set your location', 'ቦታዎን ይምረጡ')
                      : PrayerLocation.of(p).status == LocationStatus.ready
                      ? t('Current location', 'ያሉበት ቦታ')
                      : t('Last GPS location', 'የመጨረሻ GPS ቦታ')),
            ),
            subtitle: Text(
              [
                if (zone != null)
                  t(
                    interfaceText(context, "Phone · {v0}", [zone]),
                    'ስልክ · $zone',
                  ),
                zoneIds[p.getString('prayer.city')] ??
                    t('Phone time zone', 'የስልክ ሰዓት'),
              ].join('\n'),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              if (await choosePrayerLocation(context, p)) {
                await change('travel.zone', zone);
              }
            },
          ),
          if (PrayerLocation.supportsTravel && PrayerLocation.of(p).automatic)
            SwitchListTile(
              title: Text(
                t(
                  'Update prayer times while locked',
                  'ስልኩ ሲቆለፍም የሰላት ሰዓትን ያዘምኑ',
                ),
              ),
              subtitle: Text(
                t(
                  'Use device location as you travel, even with the screen off. Android shows an ongoing notification.',
                  'በጉዞ ላይ ማያ ገጹ ሲጠፋም ያሉበትን ቦታ ይጠቀማል። Android ቋሚ ማሳወቂያ ያሳያል።',
                ),
              ),
              value: PrayerLocation.of(p).travel,
              onChanged: _changingTravel ? null : _setTravel,
            ),
          SwitchListTile(
            title: Text(t('Check for time zone changes', 'የሰዓት ለውጥ ያረጋግጡ')),
            subtitle: Text(
              t(
                'Show a reminder on Home. Never change the prayer city automatically.',
                'ከተማዎ በራስ ሰር አይቀየርም።',
              ),
            ),
            value: p.getBool('travel.watch') ?? false,
            onChanged: zone == null
                ? null
                : (v) async {
                    await change('travel.zone', zone);
                    await change('travel.watch', v);
                  },
          ),
          heading(t('Your mosque · Iqamah', 'የመስጂድ ኢቃማ')),
          Text(
            t(
              'Use intervals from your mosque. These only change your countdown.',
              'የመስጂዱን ሰዓት ይጠቀሙ።',
            ),
          ),
          for (final (i, k) in prayerKeys.indexed)
            ListTile(
              title: Text(names[i]),
              trailing: DropdownButton<int>(
                value: p.getInt('mosque.$k') ?? 0,
                items: [
                  for (final n in [0, 5, 10, 15, 20, 25, 30, 40, 45, 60])
                    DropdownMenuItem(
                      value: n,
                      child: Text(
                        n == 0
                            ? t('Off', 'ዝግ')
                            : t(
                                interfaceText(context, "{v0} min", [n]),
                                '$n ደቂቃ',
                              ),
                      ),
                    ),
                ],
                onChanged: (v) => change('mosque.$k', v),
              ),
            ),
          ListTile(
            title: Text(t('Friday congregation', 'የጁምዓ ሰላት')),
            subtitle: Text(
              friday == null
                  ? t('Set your mosque time', 'የመስጂድ ሰዓት ያስገቡ')
                  : TimeOfDay(
                      hour: friday ~/ 60,
                      minute: friday % 60,
                    ).format(context),
            ),
            trailing: friday == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => change('mosque.friday', null),
                  ),
            onTap: () async {
              final v = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: friday == null ? 12 : friday ~/ 60,
                  minute: friday == null ? 0 : friday % 60,
                ),
              );
              if (v != null) {
                await change('mosque.friday', v.hour * 60 + v.minute);
              }
            },
          ),
          if (friday != null)
            SwitchListTile(
              title: Text(t('Friday reminder', 'የጁምዓ ማስታወሻ')),
              subtitle: Text(
                t('15 min before · reopen weekly', 'ከ15 ደቂቃ በፊት · በየሳምንቱ ይክፈቱ'),
              ),
              value: p.getBool('mosque.reminder') ?? false,
              onChanged: (v) async {
                try {
                  if (v) {
                    await NotificationService.instance
                        .requestAlarmNotificationAccess();
                  }
                  await change('mosque.reminder', v);
                } catch (_) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          t('Check notification access', 'ፈቃድ ያረጋግጡ'),
                        ),
                      ),
                    );
                  }
                }
              },
            ),
          heading(t('Ramadan', 'ረመዳን')),
          ListTile(
            title: Text(t('First fasting day', 'የመጀመሪያ የጾም ቀን')),
            subtitle: Text(
              start == null
                  ? t('Choose after local confirmation', 'በአካባቢዎ ሲረጋገጥ ይምረጡ')
                  : calendar.dual(start),
            ),
            trailing: start == null
                ? null
                : IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => change('fast.start', null),
                  ),
            onTap: () async {
              final d = await showBarakaDatePicker(
                firstWeekday: calendarWeekStart(p),
                shift: shift,
                today: now,
                hijriFirst: true,
                context: context,
                firstDate: DateTime(now.year - 1),
                lastDate: DateTime(now.year + 2),
                initialDate: start ?? now,
              );
              if (d != null) {
                await change(
                  'fast.start',
                  d.toIso8601String().substring(0, 10),
                );
              }
            },
          ),
          if (start != null)
            SwitchListTile(
              title: Text(
                t('Include day 30 if confirmed', 'ከተረጋገጠ 30ኛውን ቀን አካትት'),
              ),
              value: p.getInt('fast.days') == 30,
              onChanged: (v) => change('fast.days', v ? 30 : 29),
            ),
        ],
      ),
    );
  }
}

class TravelNotice extends StatefulWidget {
  const TravelNotice(this.p, {super.key});
  final SharedPreferences p;
  @override
  State<TravelNotice> createState() => _TravelNoticeState();
}

class _TravelNoticeState extends State<TravelNotice>
    with WidgetsBindingObserver {
  String? zone;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    try {
      final result = await AzanDevice.channel.invokeMapMethod<String, dynamic>(
        'health',
      );
      if (mounted) setState(() => zone = result?['zone'] as String?);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (zone == null || zone == widget.p.getString('travel.zone')) {
      return const SizedBox.shrink();
    }
    return Card(
      child: ListTile(
        leading: const Icon(Icons.travel_explore),
        title: Text(
          words(
            context,
            'Time zone changed · Check prayer city',
            'ሰዓት ተቀይሯል · ከተማ ያረጋግጡ',
          ),
        ),
        subtitle: Text(zone!),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RoutineSettings(widget.p)),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          tooltip: words(context, 'Keep this city', 'ከተማውን አቆይ'),
          onPressed: () async {
            await widget.p.setString('travel.zone', zone!);
            if (mounted) setState(() {});
          },
        ),
      ),
    );
  }
}
