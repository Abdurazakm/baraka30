import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/app_language.dart';
import '../services/baraka_calendar.dart';
import '../services/ethiopian_date.dart';
import '../widgets/dual_calendar.dart';
import '../widgets/upcoming_holidays.dart';
import 'azkar_screen.dart';
import 'journal_screen.dart';
import 'prayer_screen.dart' show locationChanges;
import 'reminders_screen.dart';
import 'rhythm.dart' show eventName;

export '../services/baraka_calendar.dart' show observances;

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key, this.initial, this.now});
  final DateTime? initial;
  final DateTime Function()? now;
  @override
  State<CalendarScreen> createState() => _CalendarState();
}

class _CalendarState extends State<CalendarScreen>
    with WidgetsBindingObserver, RecoverableLoad {
  final scroll = ScrollController();
  final first = DateTime(2000), last = DateTime(2050, 12, 31);
  late DateTime today = calendarDay(widget.now?.call() ?? DateTime.now());
  late DateTime date = calendarDay(widget.initial ?? today);
  Timer? midnight;
  bool hijri = false, week = false;
  SharedPreferences? prefs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshDay();
    loadPreferences((p) => prefs = p);
  }

  void refreshDay() {
    midnight?.cancel();
    final now = widget.now?.call() ?? DateTime.now();
    final next = calendarDay(now);
    if (!DateUtils.isSameDay(today, next)) {
      setState(() {
        if (DateUtils.isSameDay(date, today)) date = next;
        today = next;
      });
    }
    midnight = Timer(calendarDay(now, 1).difference(now), refreshDay);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refreshDay();
    } else {
      midnight?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    midnight?.cancel();
    scroll.dispose();
    super.dispose();
  }

  void select(DateTime d) => setState(() => date = d);

  void showDate(DateTime d) {
    select(d);
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  bool get showEthiopian =>
      prefs?.getBool('calendar.ethiopian') ??
      prefs?.getBool('prayer.ethiopian') ??
      false;

  Future<void> settings(SharedPreferences p) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          String t(String en, String am) => words(ctx, en, am);
          final calendar = CalendarText(
            AppStrings.of(ctx).language,
            hijriShift(p),
          );
          final firstDay =
              calendarWeekStart(p) ??
              MaterialLocalizations.of(ctx).firstDayOfWeekIndex;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t('Local date adjustment', 'የአካባቢ ቀን ማስተካከያ'),
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Check your local announcement. Adjusting Hijri dates leaves prayer times, reminders and saved records unchanged.',
                      'የአካባቢዎን ማስታወቂያ ያረጋግጡ። ይህ የሂጅራ ቀንን ብቻ ይለውጣል። ሰዓቶችና መዝገቦች አይቀየሩም።',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (int n = -2; n <= 2; n++)
                        ChoiceChip(
                          label: Text(
                            n == 0
                                ? t('No shift', 'ሳይቀየር')
                                : n > 0
                                ? '+$n'
                                : '$n',
                          ),
                          selected: n == hijriShift(p),
                          onSelected: (_) async {
                            await p.setInt('calendar.shift', n);
                            dailyChanges.value++;
                            if (mounted) setState(() {});
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                        ),
                    ],
                  ),
                  const Divider(height: 28),
                  Text(
                    t('First day of week', 'የሳምንቱ መጀመሪያ ቀን'),
                    style: Theme.of(ctx).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final day in [6, 0, 1])
                        ChoiceChip(
                          label: Text(calendar.weekdayNames[day]),
                          selected: firstDay == day,
                          onSelected: (_) async {
                            await p.setInt('calendar.firstWeekday', day);
                            if (mounted) setState(() {});
                            if (ctx.mounted) update(() {});
                          },
                        ),
                    ],
                  ),
                  const Divider(height: 28),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t('Show Ethiopian date', 'የኢትዮጵያ ቀን አሳይ')),
                    value: showEthiopian,
                    onChanged: (value) async {
                      await p.setBool('calendar.ethiopian', value);
                      if (mounted) setState(() {});
                      if (ctx.mounted) update(() {});
                    },
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      t('Also show Ethiopian prayer clock', 'የኢትዮጵያ ሰዓትም አሳይ'),
                    ),
                    value: p.getBool('prayer.ethiopian') ?? false,
                    onChanged: (value) async {
                      await p.setBool('prayer.ethiopian', value);
                      locationChanges.value++;
                      if (ctx.mounted) update(() {});
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final p = prefs;
    final shift = hijriShift(p);
    final h = hijriOn(date, shift);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selectedEvents = observances(h.hMonth, h.hDay);
    DayMark? mark(DateTime day) {
      final lunar = hijriOn(day, shift);
      final events = observances(lunar.hMonth, lunar.hDay);
      if (events.isEmpty) return null;
      final eid = events.any(isEid);
      // Keep Ramadan readable. Only mark the first and special dates.
      final plain =
          events.length == 1 && events.first == 'Ramadan' && lunar.hDay != 1;
      return DayMark(
        events.map((event) => eventName(context, event)).join(', '),
        icon: eid
            ? Icons.star_rounded
            : plain
            ? null
            : Icons.circle,
        background: eid ? colors.tertiaryContainer : null,
        foreground: eid ? colors.onTertiaryContainer : null,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          t('Calendar', 'የቀን መቁጠሪያ'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          TextButton(
            onPressed: () => showDate(today),
            child: Text(t('Today', 'ዛሬ')),
          ),
          IconButton(
            tooltip: week
                ? t('Month view', 'የወር እይታ')
                : t('Week view', 'የሳምንት እይታ'),
            onPressed: () => setState(() => week = !week),
            icon: Icon(
              week ? Icons.calendar_month_outlined : Icons.view_week_outlined,
            ),
          ),
          IconButton(
            tooltip: t('Calendar settings', 'የቀን መቁጠሪያ ቅንብሮች'),
            icon: const Icon(Icons.tune),
            onPressed: p == null ? null : () => settings(p),
          ),
        ],
      ),
      body:
          loadFailure ??
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  children: [
                    Material(
                      color: colors.surfaceContainerLow,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 10, 8, 0),
                            child: DualCalendar(
                              date: date,
                              today: today,
                              firstDate: first,
                              lastDate: last,
                              firstWeekday: calendarWeekStart(p),
                              shift: shift,
                              week: week,
                              hijri: hijri,
                              onHijriChanged: (v) => setState(() => hijri = v),
                              onSelect: select,
                              mark: mark,
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 18,
                              children: [
                                for (final (icon, label) in [
                                  (Icons.star_rounded, t('Eid', 'ዒድ')),
                                  (Icons.circle, t('Observance', 'ልዩ ቀን')),
                                ])
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 16,
                                        child: Icon(
                                          icon,
                                          size: icon == Icons.circle ? 6 : 16,
                                          color: colors.tertiary,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        label,
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                              color: colors.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          ColoredBox(
                            color: colors.primaryContainer.withValues(
                              alpha: .48,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      IconButton(
                                        tooltip: t('Previous day', 'ቀዳሚ ቀን'),
                                        icon: const Icon(Icons.chevron_left),
                                        onPressed: date.isAfter(first)
                                            ? () =>
                                                  select(calendarDay(date, -1))
                                            : null,
                                      ),
                                      Expanded(child: SelectedDay(date, shift)),
                                      IconButton(
                                        tooltip: t('Next day', 'ቀጣይ ቀን'),
                                        icon: const Icon(Icons.chevron_right),
                                        onPressed: date.isBefore(last)
                                            ? () => select(calendarDay(date, 1))
                                            : null,
                                      ),
                                    ],
                                  ),
                                  if (showEthiopian)
                                    Text(
                                      '${t('Ethiopian calendar', 'የኢትዮጵያ ዘመን አቆጣጠር')} · ${EthiopianDate.fromCivil(date).label(t('en', 'am') == 'am')}',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  for (final event in selectedEvents)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        12,
                                        4,
                                        12,
                                        0,
                                      ),
                                      child: Text(
                                        event == 'Ramadan'
                                            ? t(
                                                interfaceText(
                                                  context,
                                                  "Ramadan · day {v0}",
                                                  [h.hDay],
                                                ),
                                                'ረመዳን · ቀን ${h.hDay}',
                                              )
                                            : eventName(context, event),
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                              color: colors.tertiary,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    UpcomingHolidays(
                      today: today,
                      selected: date,
                      shift: shift,
                      select: showDate,
                    ),
                    const SizedBox(height: 6),
                    if (!date.isAfter(today))
                      ListTile(
                        leading: const Icon(Icons.edit_calendar),
                        title: Text(t('Journal for this date', 'የዚህ ቀን ማስታወሻ')),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                JournalScreen(initial: date, hijriFirst: hijri),
                          ),
                        ),
                      ),
                    ListTile(
                      leading: const Icon(Icons.notifications_outlined),
                      title: Text(t('Personal reminders', 'የግል ማሳሰቢያዎች')),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RemindersScreen(),
                        ),
                      ),
                    ),
                    Text(
                      t(
                        'Hijri nights begin at the preceding sunset. Dates are estimates, not fasting instructions.',
                        'የሂጅራ ሌሊት ከቀዳሚው ፀሐይ መጥለቅ ይጀምራል። ቀናቱ ግምት ናቸው።',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}
