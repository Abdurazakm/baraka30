import 'package:flutter/material.dart';

import '../screens/azkar_screen.dart' show dayKey, words;
import '../services/app_language.dart';
import '../services/baraka_calendar.dart';

class DayMark {
  const DayMark(
    this.label, {
    this.icon = Icons.circle,
    this.background,
    this.foreground,
  });
  final String label;
  final IconData? icon;
  final Color? background, foreground;
}

DateTime _bounded(DateTime d, DateTime first, DateTime last) =>
    d.isBefore(first)
    ? first
    : d.isAfter(last)
    ? last
    : d;

/// Each cell represents one civil day, even while browsing by Hijri month.
class DualCalendar extends StatelessWidget {
  const DualCalendar({
    super.key,
    required this.date,
    required this.shift,
    required this.hijri,
    required this.onHijriChanged,
    required this.onSelect,
    required this.firstDate,
    required this.lastDate,
    this.today,
    this.week = false,
    this.firstWeekday,
    this.mark,
    this.onNavigate,
    this.highlightSelection = true,
  });

  final DateTime date, firstDate, lastDate;
  final DateTime? today;
  final int shift;
  final int? firstWeekday;
  final bool hijri, week, highlightSelection;
  final ValueChanged<bool> onHijriChanged;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<DateTime>? onNavigate;
  final DayMark? Function(DateTime)? mark;

  @override
  Widget build(BuildContext context) {
    final local = MaterialLocalizations.of(context);
    final text = CalendarText(AppStrings.of(context).language, shift);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final selected = calendarDay(date);
    final now = today ?? DateTime.now();
    final start = calendarDay(firstDate), end = calendarDay(lastDate);
    final month = CalendarMonth(date, hijri: hijri, shift: shift);
    final firstWeekday = this.firstWeekday ?? local.firstDayOfWeekIndex;
    int column(DateTime d) => (d.weekday - firstWeekday) % 7;
    final first = week ? calendarDay(selected, -column(selected)) : month.first;
    final length = week ? 7 : month.length;
    final last = calendarDay(first, length - 1);
    final leading = column(first);
    final title = week
        ? text.monthSpan(first, last, hijri)
        : text.title(selected, hijri);
    final secondaryMonths = text.monthSpan(first, last, !hijri);
    final canBack = first.isAfter(start), canForward = last.isBefore(end);
    void navigate(DateTime d) =>
        (onNavigate ?? onSelect)(_bounded(d, start, end));
    void move(int by) {
      if (by < 0 ? !canBack : !canForward) return;
      navigate(week ? calendarDay(selected, by * 7) : month.move(by));
    }

    Future<void> jump() async {
      final target = await _chooseMonth(context, month, text, start, end);
      if (context.mounted && target != null) navigate(target);
    }

    Widget cell(int index) {
      if (index < 0 || index >= length) return const SizedBox.shrink();
      final day = calendarDay(first, index);
      final enabled = !day.isBefore(start) && !day.isAfter(end);
      final active = highlightSelection && DateUtils.isSameDay(selected, day);
      final current = DateUtils.isSameDay(now, day);
      final h = hijriOn(day, shift);
      final marker = enabled ? mark?.call(day) : null;
      final primary = active
          ? colors.onPrimary
          : !enabled
          ? colors.outline
          : marker?.foreground ?? colors.onSurface;
      final secondary = active || !enabled
          ? primary
          : marker?.foreground ?? colors.primary;
      final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: current
            ? BorderSide(color: colors.primary, width: 2)
            : BorderSide.none,
      );
      return Semantics(
        key: ValueKey('calendar-${dayKey(day)}'),
        selected: active,
        enabled: enabled,
        button: true,
        label: [
          if (current) words(context, 'Today', 'ዛሬ'),
          text.full.format(day),
          text.lunarLabel(h),
          if (marker != null) marker.label,
        ].join(', '),
        child: Padding(
          padding: const EdgeInsets.all(1),
          child: Material(
            shape: shape,
            color: active
                ? colors.primary
                : marker?.background ?? Colors.transparent,
            child: InkWell(
              customBorder: shape,
              onTap: enabled ? () => onSelect(day) : null,
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 52),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${hijri ? h.hDay : day.day}',
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.25,
                            color: primary,
                            fontWeight: active || current
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${hijri ? day.day : h.hDay}',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.25,
                            color: secondary,
                          ),
                        ),
                      ),
                      if (mark != null)
                        SizedBox(
                          height: 12,
                          child: marker == null || marker.icon == null
                              ? null
                              : Icon(
                                  marker.icon,
                                  size: marker.icon == Icons.circle ? 5 : 12,
                                  color: active
                                      ? colors.onPrimary
                                      : marker.foreground ?? colors.tertiary,
                                ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final rtl = Directionality.of(context) == TextDirection.rtl;
    var dragged = 0.0;
    return Column(
      children: [
        _CalendarSwitch(hijri: hijri, change: onHijriChanged),
        const SizedBox(height: 4),
        Row(
          children: [
            IconButton(
              tooltip: week
                  ? words(context, 'Previous week', 'ያለፈው ሳምንት')
                  : local.previousMonthTooltip,
              onPressed: canBack ? () => move(-1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: jump,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, size: 20),
                      ],
                    ),
                    Text(
                      secondaryMonths,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.primary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: week
                  ? words(context, 'Next week', 'የሚቀጥለው ሳምንት')
                  : local.nextMonthTooltip,
              onPressed: canForward ? () => move(1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) => dragged = 0,
          onHorizontalDragUpdate: (details) => dragged += details.delta.dx,
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (dragged.abs() < 48 && velocity.abs() < 150) return;
            final dx = dragged.abs() >= 48 ? dragged : velocity;
            move((dx < 0) != rtl ? 1 : -1);
          },
          child: Table(
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                children: [
                  for (int i = firstWeekday; i < firstWeekday + 7; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 7,
                        horizontal: 1,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          text.weekdays[i % 7],
                          semanticsLabel: text.weekdayNames[i % 7],
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              for (int i = -leading; i < length; i += 7)
                TableRow(children: [for (int j = 0; j < 7; j++) cell(i + j)]),
            ],
          ),
        ),
      ],
    );
  }
}

class _CalendarSwitch extends StatelessWidget {
  const _CalendarSwitch({required this.hijri, required this.change});
  final bool hijri;
  final ValueChanged<bool> change;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Material(
        borderRadius: BorderRadius.circular(16),
        color: colors.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: LayoutBuilder(
            builder: (context, box) {
              final large =
                  MediaQuery.textScalerOf(context).scale(14) * 15 >
                  box.maxWidth;
              Widget option(bool mode) {
                final selected = mode == hijri;
                final ink = selected
                    ? colors.onPrimary
                    : colors.onSurfaceVariant;
                final radius = BorderRadius.circular(12);
                return Semantics(
                  selected: selected,
                  button: true,
                  child: Material(
                    color: selected ? colors.primary : Colors.transparent,
                    borderRadius: radius,
                    child: InkWell(
                      borderRadius: radius,
                      onTap: () => change(mode),
                      child: Container(
                        alignment: Alignment.center,
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              mode
                                  ? Icons.nightlight_round
                                  : Icons.calendar_month_outlined,
                              size: 18,
                              color: ink,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                mode
                                    ? words(context, 'Hijri', 'ሂጅራ')
                                    : words(context, 'Gregorian', 'ጎርጎርዮሳዊ'),
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: ink,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }

              return large
                  ? Column(children: [option(false), option(true)])
                  : Row(
                      children: [
                        Expanded(child: option(false)),
                        Expanded(child: option(true)),
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }
}

Future<DateTime?> _chooseMonth(
  BuildContext context,
  CalendarMonth current,
  CalendarText text,
  DateTime start,
  DateTime end,
) {
  CalendarMonth at(DateTime d) =>
      CalendarMonth(d, hijri: current.hijri, shift: current.shift);
  final min = at(start), max = at(end);
  var year = current.year;
  return showDialog<DateTime>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SimpleDialog(
        title: DropdownButton<int>(
          isExpanded: true,
          value: year,
          items: [
            for (int y = min.year; y <= max.year; y++)
              DropdownMenuItem(
                value: y,
                child: Text(current.hijri ? '$y ${text.era}' : '$y'),
              ),
          ],
          onChanged: (y) {
            if (y != null) set(() => year = y);
          },
        ),
        children: [
          for (int m = 1; m <= 12; m++)
            if ((year != min.year || m >= min.month) &&
                (year != max.year || m <= max.month))
              ListTile(
                selected: year == current.year && m == current.month,
                title: Text(text.monthName(m, current.hijri)),
                onTap: () => Navigator.pop(ctx, current.jump(year, m)),
              ),
        ],
      ),
    ),
  );
}

class SelectedDay extends StatelessWidget {
  const SelectedDay(this.date, this.shift, {super.key});
  final DateTime date;
  final int shift;

  @override
  Widget build(BuildContext context) {
    final text = CalendarText(AppStrings.of(context).language, shift);
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            text.full.format(date),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          Text(
            '${words(context, 'Estimated Hijri', 'የሂጅራ ግምት')} · ${text.lunar(date)}',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

Future<DateTime?> showBarakaDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  required int shift,
  DateTime? today,
  bool hijriFirst = false,
  int? firstWeekday,
}) {
  final start = calendarDay(firstDate), end = calendarDay(lastDate);
  final now = calendarDay(today ?? DateTime.now());
  var selected = _bounded(calendarDay(initialDate), start, end);
  var hijri = hijriFirst;
  final strings = AppStrings.of(context);
  return showModalBottomSheet<DateTime>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    DualCalendar(
                      date: selected,
                      shift: shift,
                      today: now,
                      firstWeekday: firstWeekday,
                      hijri: hijri,
                      firstDate: start,
                      lastDate: end,
                      onSelect: (d) => set(() => selected = d),
                      onHijriChanged: (v) => set(() => hijri = v),
                    ),
                    const Divider(),
                    SelectedDay(selected, shift),
                  ],
                ),
              ),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.spaceEvenly,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(strings.cancel()),
                ),
                if (!now.isBefore(start) && !now.isAfter(end))
                  TextButton(
                    onPressed: () => set(() => selected = now),
                    child: Text(words(ctx, 'Today', 'ዛሬ')),
                  ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, selected),
                  child: Text(strings.ok()),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
