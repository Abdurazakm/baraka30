import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'routine_settings.dart';
import '../services/baraka_calendar.dart';
import '../widgets/dual_calendar.dart';
import '../widgets/prayer_header.dart';
import '../services/prayer_schedule.dart';
export '../services/prayer_schedule.dart';
import 'prayer_alerts.dart';
import '../services/places.dart';
export '../services/places.dart';
import '../services/ethiopian_date.dart';
import 'setup_screen.dart' show choosePrayerLocation, usePrayerDevice;
import '../services/prayer_location.dart';
export '../services/prayer_location.dart' show locationChanges;
import 'qibla_screen.dart';
import '../services/qibla.dart';
import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import 'azkar_screen.dart';

class PrayerScreen extends StatefulWidget {
  const PrayerScreen({super.key, this.active = true, this.now});
  final bool active;
  final DateTime Function()? now;
  @override
  State<PrayerScreen> createState() => _PrayerState();
}

class _PrayerState extends State<PrayerScreen>
    with WidgetsBindingObserver, RecoverableLoad {
  SharedPreferences? prefs;
  PrayerLocation? location;
  Timer? timer;
  DateTime? chosen;
  @override
  void initState() {
    super.initState();
    loadPreferences((value) {
      prefs = value;
      location = PrayerLocation.of(value)..addListener(refresh);
      if (widget.active) location!.refresh();
    });
    WidgetsBinding.instance.addObserver(this);
    _scheduleTick();
    locationChanges.addListener(refresh);
    dailyChanges.addListener(refresh);
  }

  void _scheduleTick() {
    timer?.cancel();
    if (!widget.active || widget.now != null) return;
    final now = DateTime.now();
    timer = Timer(
      Duration(milliseconds: 60000 - now.second * 1000 - now.millisecond),
      () {
        refresh();
        _scheduleTick();
      },
    );
  }

  @override
  void didUpdateWidget(PrayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active || widget.now != oldWidget.now) {
      _scheduleTick();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (widget.active) location?.refresh();
      refresh();
      _scheduleTick();
    } else {
      timer?.cancel();
    }
  }

  void refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    locationChanges.removeListener(refresh);
    location?.removeListener(refresh);
    dailyChanges.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    if (p == null) {
      return loadFailure ?? const Center(child: CircularProgressIndicator());
    }
    String t(String a, String b) => words(context, a, b);
    final strings = AppStrings.of(context);
    final name = p.getString('prayer.city');
    final selected = places.containsKey(name) ? name : null;
    final method = prayerMethod(p);
    final place = selectedPlace(p);
    final target = place == null ? null : QiblaTarget(place);
    final hanafi = p.getBool('prayer.hanafi') ?? false;
    final now = widget.now?.call() ?? DateTime.now();
    final local = prayerClock(now, selected);
    final offset = chosen == null ? 0 : daysBetween(local, chosen!);
    final date = DateTime.utc(local.year, local.month, local.day + offset);
    final shift = hijriShift(p);
    final calendar = CalendarText(strings.language, shift);
    final first = DateTime(2000), last = DateTime(2050, 12, 31);
    void select(DateTime d) => setState(() {
      chosen = DateUtils.isSameDay(d, local) ? null : calendarDay(d);
    });
    Future<void> chooseDate() async {
      final picked = await showBarakaDatePicker(
        firstWeekday: calendarWeekStart(p),
        context: context,
        initialDate: date,
        firstDate: first,
        lastDate: last,
        today: local,
        shift: shift,
      );
      if (mounted && picked != null) select(picked);
    }

    final times = place == null
        ? null
        : calculate(place, date, hanafi, method: method);
    final names = {
      Prayer.fajr: strings.prayerFajr(),
      Prayer.sunrise: t('Sunrise', 'ፀሐይ መውጫ'),
      Prayer.dhuhr: strings.prayerDhuhr(),
      Prayer.asr: strings.prayerAsr(),
      Prayer.maghrib: strings.prayerMaghrib(),
      Prayer.isha: strings.prayerIsha(),
    };
    final next = times == null || offset != 0
        ? null
        : upcoming(times, now, place!, hanafi, city: selected, method: method);
    final nextToday =
        next != null &&
        dayKey(prayerClock(next.value, selected)) == dayKey(date);
    String clock(DateTime time) => [
      TimeOfDay.fromDateTime(prayerClock(time, selected)).format(context),
      if (p.getBool('prayer.ethiopian') == true)
        EthiopianDate.clock(
          prayerClock(time, selected),
          am: t('en', 'am') == 'am',
        ),
    ].join('\n');
    String localTime(DateTime instant) =>
        TimeOfDay.fromDateTime(prayerClock(instant, selected)).format(context);
    Future<void> pick() async {
      await choosePrayerLocation(context, p);
    }

    void compass() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => QiblaScreen(place: place, city: selected),
        ),
      );
    }

    final when = calendar.short.format(date);
    final daylight = times == null ? null : Daylight.from(times, method);
    final city =
        selected ??
        (place == null
            ? t('Choose a city', 'ከተማ ይምረጡ')
            : location?.status == LocationStatus.ready
            ? t('Current location', 'ያሉበት ቦታ')
            : t('Last GPS location', 'የመጨረሻው የጂፒኤስ ቦታ'));
    final minutes = next == null
        ? 0
        : (next.value.difference(now).inMilliseconds / 60000).ceil();
    final hours = minutes ~/ 60;
    final left = minutes % 60;
    final remaining = [
      if (hours > 0) interfaceText(context, '{v0}h', [hours]),
      if (left > 0 || hours == 0) interfaceText(context, '{v0}m', [left]),
    ].join(' ');
    final colors = Theme.of(context).colorScheme;
    final icons = {
      Prayer.fajr: Icons.nights_stay_outlined,
      Prayer.sunrise: Icons.wb_twilight,
      Prayer.dhuhr: Icons.wb_sunny_outlined,
      Prayer.asr: Icons.wb_cloudy_outlined,
      Prayer.maghrib: Icons.brightness_4_outlined,
      Prayer.isha: Icons.dark_mode_outlined,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t('Prayer times', 'የሰላት ሰዓት'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: t('Qibla', 'ቂብላ'),
            onPressed: compass,
            icon: const Icon(Icons.explore_outlined),
          ),
          IconButton(
            tooltip: t('Prayer alerts', 'የሰላት ማሳወቂያዎች'),
            icon: Icon(
              (p.getStringList('prayer.alerts') ?? []).isEmpty
                  ? Icons.notifications_none
                  : Icons.notifications_active,
            ),
            onPressed: () async {
              if (selectedPlace(p) == null) await pick();
              if (!mounted || selectedPlace(p) == null) return;
              await Navigator.push(
                this.context,
                MaterialPageRoute(builder: (_) => PrayerAlerts(p)),
              );
              refresh();
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
          children: [
            PrayerHeader(
              city: city,
              pick: pick,
              daylight: daylight,
              now: now,
              active: widget.active,
              clock: localTime,
              today: offset == 0,
              title: place == null
                  ? t('Set your location', 'ቦታዎን ይምረጡ')
                  : times == null
                  ? t('Schedule unavailable', 'የጊዜ ሰሌዳ አይገኝም')
                  : next == null
                  ? when
                  : '${names[next.key]} · ${clock(next.value)}',
              subtitle: next == null
                  ? t('Prayer times', 'የሰላት ሰዓት')
                  : nextToday
                  ? t('Next prayer', 'ቀጣይ ሰላት')
                  : t('Next prayer · Tomorrow', 'ቀጣይ ሰላት · ነገ'),
              countdown: next == null
                  ? null
                  : t(
                      interfaceText(context, "In {v0}", [remaining]),
                      'ከ$remaining በኋላ',
                    ),
              status: place == null
                  ? t(
                      'Use your location or choose a city for prayer times.',
                      'የሰላት ሰዓትን ለማየት ያሉበትን ቦታ ይጠቀሙ ወይም ከተማ ይምረጡ።',
                    )
                  : t(
                      'Check your location, date and calculation settings.',
                      'ቦታዎን፣ ቀኑን እና የስሌት ቅንብሮችን ያረጋግጡ።',
                    ),
            ),
            if (place == null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: location?.status == LocationStatus.checking
                          ? null
                          : () => usePrayerDevice(context, p),
                      icon: const Icon(Icons.my_location),
                      label: Text(
                        location?.status == LocationStatus.checking
                            ? strings.t('checking')
                            : t('Use my location', 'ያለሁበትን ቦታ ተጠቀም'),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: pick,
                      icon: const Icon(Icons.location_city),
                      label: Text(t('Select city', 'ከተማ ይምረጡ')),
                    ),
                  ],
                ),
              ),
            if (place != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  IconButton(
                    tooltip: t('Previous day', 'ትናንት'),
                    onPressed: calendarDay(date).isAfter(first)
                        ? () => select(calendarDay(date, -1))
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        TextButton.icon(
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            size: 18,
                          ),
                          onPressed: chooseDate,
                          label: Text(
                            "${offset == 0 ? "${t('Today', 'ዛሬ')} · " : ""}$when\n≈ ${calendar.lunar(date)}",
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (offset != 0)
                          TextButton(
                            onPressed: () => setState(() => chosen = null),
                            child: Text(t('Back to today', 'ወደ ዛሬ ተመለስ')),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: t('Next day', 'ነገ'),
                    onPressed: calendarDay(date).isBefore(last)
                        ? () => select(calendarDay(date, 1))
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              if (times != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Column(
                      children: [
                        for (final entry in names.entries)
                          _PrayerRow(
                            icon: icons[entry.key]!,
                            name:
                                entry.key == Prayer.sunrise &&
                                    daylight != null &&
                                    daylight.sunrise != times.sunrise
                                ? t('Sunrise (adjusted)', 'ፀሐይ መውጫ (የተስተካከለ)')
                                : entry.value,
                            value: clock(times.timeForPrayer(entry.key)!),
                            highlighted: nextToday && entry.key == next.key,
                            sunrise: entry.key == Prayer.sunrise,
                          ),
                      ],
                    ),
                  ),
                ),
              Card(
                child: ListTile(
                  onTap: compass,
                  leading: const Icon(Icons.explore_outlined),
                  title: Text(t('Qibla bearing', 'የቂብላ አቅጣጫ')),
                  subtitle: Text(
                    target!.needsLocalGuidance(city: selected)
                        ? t(
                            'Follow local mosque guidance',
                            'የአካባቢውን መስጊድ አቅጣጫ ይከተሉ።',
                          )
                        : "${target.degrees} · ${t('True north', 'ከሰሜን በሰዓት አቅጣጫ')}",
                  ),
                  trailing: const Icon(Icons.chevron_right),
                ),
              ),
            ],
            if (offset == 0 && times != null && iqamah(p, times, now) != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.timer_outlined),
                  title: Text(
                    t(
                      interfaceText(context, "Iqamah in {v0} min", [
                        iqamah(p, times, now)!.minutes,
                      ]),
                      'ኢቃማ በ${iqamah(p, times, now)!.minutes} ደቂቃ',
                    ),
                  ),
                  subtitle: Text(t('Your mosque interval', 'የእርስዎ መስጂድ ሰዓት')),
                ),
              ),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.mosque_outlined),
                    title: Text(t('Daily routines', 'ዕለታዊ ተግባራት')),
                    subtitle: Text(
                      t(
                        'Iqamah, Friday, Ramadan & travel',
                        'ኢቃማ፣ ጁምዓ፣ ረመዳን እና ጉዞ',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => RoutineSettings(p)),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.volume_up_outlined),
                    title: Text(t('Dua after Azan', 'ከአዛን በኋላ ዱዓ')),
                    subtitle: Text(
                      interfaceText(context, "Hisn al-Muslim · 15"),
                    ),
                    onTap: () => readChapter(context, p, 15),
                  ),
                ],
              ),
            ),
            Card(
              child: ExpansionTile(
                shape: const Border(),
                collapsedShape: const Border(),
                leading: const Icon(Icons.tune),
                title: Text(t('Calculation settings', 'የስሌት ቅንብሮች')),
                subtitle: Text(
                  interfaceText(context, methods[method]!),
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(zoneIds[selected] ?? t('Phone time zone', 'የስልክ ሰዓት')),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Saved GPS uses your phone’s time zone. Compare with your local mosque.',
                      'ጂፒኤስ የስልክዎን ሰዓት ይጠቀማል። ከመስጂድዎ ጋር ያረጋግጡ።',
                    ),
                  ),
                  DropdownButtonFormField<CalculationMethod>(
                    initialValue: method,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: t('Calculation method', 'የስሌት ዘዴ'),
                    ),
                    items: [
                      for (final m in methods.entries)
                        DropdownMenuItem(
                          value: m.key,
                          child: Text(
                            interfaceText(context, m.value),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) async {
                      if (value == null) return;
                      await p.setString('prayer.method', value.name);
                      locationChanges.value++;
                    },
                  ),
                  Text(
                    interfaceText(
                      context,
                      "City coordinates adapted from GeoNames · CC BY 4.0 · geonames.org",
                    ),
                    style: TextStyle(fontSize: 12),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t('Hanafi Asr calculation', 'የሐነፊ ዐስር ስሌት')),
                    value: hanafi,
                    onChanged: (v) async {
                      await p.setBool('prayer.hanafi', v);
                      locationChanges.value++;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  const _PrayerRow({
    required this.icon,
    required this.name,
    required this.value,
    required this.highlighted,
    required this.sunrise,
  });
  final IconData icon;
  final String name, value;
  final bool highlighted, sunrise;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = highlighted
        ? colors.onPrimaryContainer
        : sunrise
        ? colors.onSurfaceVariant
        : colors.onSurface;
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final label = Text(
      name,
      style: TextStyle(
        fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
        color: foreground,
        fontSize: 16,
      ),
    );
    final time = Text(
      value,
      textAlign: large ? TextAlign.start : TextAlign.end,
      style: TextStyle(
        fontWeight: FontWeight.w700,
        fontSize: 16,
        fontFeatures: const [FontFeature.tabularFigures()],
        color: foreground,
      ),
    );
    return Semantics(
      selected: highlighted,
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: highlighted ? colors.primaryContainer : null,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
          child: Row(
            children: [
              Icon(
                icon,
                size: 22,
                color: sunrise ? colors.tertiary : colors.primary,
              ),
              const SizedBox(width: 12),
              if (large)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [label, time],
                  ),
                )
              else ...[
                Expanded(child: label),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (highlighted)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 17,
                            color: colors.primary,
                          ),
                        ),
                      Flexible(child: time),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
