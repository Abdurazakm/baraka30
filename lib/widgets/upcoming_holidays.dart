import 'package:flutter/material.dart';

import '../screens/azkar_screen.dart' show words;
import '../screens/rhythm.dart' show eventName;
import '../services/app_language.dart';
import '../services/baraka_calendar.dart';

class UpcomingHolidays extends StatefulWidget {
  const UpcomingHolidays({
    super.key,
    required this.today,
    required this.selected,
    required this.shift,
    required this.select,
  });

  final DateTime today, selected;
  final int shift;
  final ValueChanged<DateTime> select;

  @override
  State<UpcomingHolidays> createState() => _UpcomingHolidaysState();
}

class _UpcomingHolidaysState extends State<UpcomingHolidays> {
  bool all = false;

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final calendar = CalendarText(
      AppStrings.of(context).language,
      widget.shift,
    );
    final events = upcomingDates(widget.today, widget.shift);
    final holidays = events.where((e) => isEid(e.$2)).toList();
    final expanded = all || holidays.isEmpty;
    final shown = expanded ? events : holidays;
    final header = Text(
      expanded
          ? t('Upcoming dates', 'የሚቀጥሉ ቀናት')
          : t('Upcoming holidays', 'የሚቀጥሉ በዓላት'),
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.bold,
      ),
    );
    final toggle = TextButton.icon(
      iconAlignment: IconAlignment.end,
      onPressed: () => setState(() => all = !all),
      icon: Icon(expanded ? Icons.expand_less : Icons.expand_more, size: 20),
      label: Text(
        expanded ? t('Eids only', 'ዒዶች ብቻ') : t('All dates', 'ሁሉም ቀናት'),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              header,
              if (holidays.isNotEmpty && holidays.length < events.length)
                toggle,
            ],
          ),
        ),
        if (shown.isEmpty)
          Text(
            t(
              'No upcoming dates in this calendar range',
              'በዚህ የቀን ክልል ውስጥ የሚቀጥሉ ቀናት የሉም።',
            ),
          )
        else ...[
          Material(
            color: colors.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colors.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (final (date, name) in shown) ...[
                  if (date != shown.first.$1)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: colors.outlineVariant,
                    ),
                  _OccasionRow(
                    key: ValueKey('occasion-$name'),
                    date: date,
                    name: name,
                    calendar: calendar,
                    days: daysBetween(widget.today, date),
                    selected: DateUtils.isSameDay(widget.selected, date),
                    onTap: () => widget.select(date),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 8, 6, 4),
            child: Text(
              t('Estimated dates · confirm locally', 'የግምት ቀናት · በአካባቢዎ ያረጋግጡ'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _OccasionRow extends StatelessWidget {
  const _OccasionRow({
    super.key,
    required this.date,
    required this.name,
    required this.calendar,
    required this.days,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final String name;
  final CalendarText calendar;
  final int days;
  final bool selected;
  final VoidCallback onTap;

  String countdown(BuildContext context) {
    if (days == 0) return words(context, 'Today', 'ዛሬ');
    if (days == 1) return words(context, 'Tomorrow', 'ነገ');
    return switch (calendar.language) {
      AppLanguage.amharic => 'በ$days ቀናት',
      AppLanguage.arabic =>
        days == 2
            ? 'بعد يومين'
            : 'بعد $days ${days % 100 >= 3 && days % 100 <= 10 ? 'أيام' : 'يومًا'}',
      _ => 'In $days days',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final eid = isEid(name);
    final icon = eid
        ? Icons.star_rounded
        : name == 'Ramadan'
        ? Icons.nightlight_round
        : Icons.circle;
    final title = name == 'Ramadan'
        ? words(context, 'Ramadan begins', 'የረመዳን መጀመሪያ')
        : eventName(context, name);
    final compact =
        MediaQuery.textScalerOf(context).scale(14) > 19 ||
        MediaQuery.sizeOf(context).width < 355;
    return Semantics(
      selected: selected,
      button: true,
      child: Ink(
        color: selected ? colors.primaryContainer : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                if (!compact) ...[
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: eid
                        ? colors.tertiaryContainer
                        : colors.primaryContainer,
                    child: Icon(
                      icon,
                      size: icon == Icons.circle ? 10 : 23,
                      color: eid
                          ? colors.onTertiaryContainer
                          : colors.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              child: Text(
                                countdown(context),
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: colors.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        calendar.short.format(date),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          height: 1.25,
                        ),
                      ),
                      Text(
                        calendar.lunar(date),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.primary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  color: colors.onSurfaceVariant,
                  size: 19,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
