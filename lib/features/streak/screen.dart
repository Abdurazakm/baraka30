import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_errors.dart';
import '../../services/app_language.dart';
import '../../services/baraka_calendar.dart';
import '../../services/interface_text.dart';
import '../../services/prayer_schedule.dart' show selectedPlace;
import '../../widgets/dual_calendar.dart';
import '../../widgets/recovery.dart';
import '../khatmah/plan.dart' show dayId;
import 'alerts.dart';
import 'choose.dart';
import 'records.dart';
import 'store.dart';
import 'summary.dart';
import 'widgets.dart';

/// Private history, milestones and settings. Every number comes from the
/// saved daily records.
class StreakScreen extends StatefulWidget {
  const StreakScreen({super.key, this.openTab});
  final ValueChanged<int>? openTab;

  @override
  State<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends State<StreakScreen> with RecoverableLoad {
  SharedPreferences? prefs;
  late DateTime selected = DateTime.parse(StreakStore.today);
  bool hijri = false, busy = false;

  String t(String text, [List<Object?> values = const []]) =>
      interfaceText(context, text, values);

  @override
  void initState() {
    super.initState();
    loadPreferences((p) => prefs = p);
  }

  Future<void> change(
    Future<void> Function() work, {
    AppProblem problem = AppProblem.storage,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (error) {
      if (mounted) {
        showProblem(context, AppProblem.from(error, fallback: problem));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Semantics(
      header: true,
      child: Text(
        t(text),
        style: Theme.of(
          context,
        ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    ),
  );

  Widget figure(String label, String value) => Semantics(
    label: '$label: $value',
    excludeSemantics: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ],
      ),
    ),
  );

  Widget consistency(String label, (int, int) days) {
    final (active, total) = days;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          figure(
            label,
            total == 0
                ? t('No completed days yet')
                : '${t('{v0} of {v1} days', [active, total])} · ${(active * 100 / total).round()}%',
          ),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : active / total,
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ],
      ),
    );
  }

  Widget overview(StreakStore store, StreakSummary s) {
    final theme = Theme.of(context);
    final shift = hijriShift(prefs);
    final month = CalendarMonth(selected, hijri: hijri, shift: shift);
    final completed = s.states.keys
        .expand((date) => store.day(date).done.values)
        .fold<int>(0, (sum, refs) => sum + refs.length);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ExcludeSemantics(
                  child: StreakStar(
                    size: 76,
                    filled: s.complete,
                    child: Text('${s.current}'),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t('Current streak: {v0}', [
                          streakDays(context, s.current),
                        ]),
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        store.tracking
                            ? streakStatus(context, s)
                            : t('Daily activity tracking is off.'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StreakWeek(s, prefs!),
            if (store.tracking) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => chooseStreakActivity(
                  context,
                  prefs!,
                  openTab: widget.openTab,
                ),
                icon: const Icon(Icons.add_task_rounded),
                label: Text(t('Choose an activity')),
              ),
            ],
            const Divider(height: 28),
            figure(t('Longest streak'), streakDays(context, s.longest)),
            figure(t('Total active days'), '${s.total}'),
            figure(t('Completed activities'), '$completed'),
            consistency(
              t('Last 7 days'),
              s.consistency(streakDayAfter(s.today, -6), s.today),
            ),
            consistency(
              CalendarText(
                AppStrings.of(context).language,
                shift,
              ).title(selected, hijri),
              s.consistency(dayId(month.first), dayId(month.last)),
            ),
          ],
        ),
      ),
    );
  }

  Widget calendar(StreakStore store, StreakSummary s) {
    final colors = Theme.of(context).colorScheme;
    final shift = hijriShift(prefs);
    final today = DateTime.parse(s.today);
    final first = s.first == null ? today : DateTime.parse(s.first!);
    final record = store.day(dayId(selected));
    final state = s.on(dayId(selected));
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DualCalendar(
              date: selected,
              today: today,
              shift: shift,
              hijri: hijri,
              firstWeekday: calendarWeekStart(prefs),
              onHijriChanged: (v) => setState(() => hijri = v),
              onSelect: (d) => setState(() => selected = d),
              firstDate: first,
              lastDate: today,
              mark: (d) {
                final state = s.on(dayId(d));
                if (state == StreakState.none) return null;
                return DayMark(
                  t(state.label),
                  icon: streakIcon(state),
                  background: switch (state) {
                    StreakState.active => colors.primaryContainer,
                    StreakState.protected => colors.tertiaryContainer,
                    _ => null,
                  },
                  foreground: switch (state) {
                    StreakState.active => colors.onPrimaryContainer,
                    StreakState.protected => colors.onTertiaryContainer,
                    _ => colors.onSurfaceVariant,
                  },
                );
              },
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 14,
              runSpacing: 6,
              children: [
                for (final state in StreakState.values)
                  if (state != StreakState.none)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ExcludeSemantics(child: StreakMark(state, size: 22)),
                        const SizedBox(width: 6),
                        Flexible(child: Text(t(state.label))),
                      ],
                    ),
              ],
            ),
            const Divider(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectedDay(selected, shift),
                  const SizedBox(height: 6),
                  Text(
                    t(state.label),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  for (final activity in record.activities)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(activity.icon),
                      title: Text(t(activity.label)),
                      trailing: switch (activity) {
                        StreakActivity.listening => Text(
                          interfaceDuration(context, record.listened),
                        ),
                        _ when record.refs(activity).length > 1 => Text(
                          '× ${record.refs(activity).length}',
                        ),
                        _ => null,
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

  Widget milestones(StreakSummary s) {
    final text = CalendarText(
      AppStrings.of(context).language,
      hijriShift(prefs),
    );
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final columns = box.maxWidth / scale < 520 ? 1 : 2;
        final width = (box.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final entry in streakMilestones.entries)
              SizedBox(
                width: width,
                child: MergeSemantics(
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          ExcludeSemantics(
                            child: StreakStar(
                              size: 52,
                              filled: s.milestones.containsKey(entry.key),
                              child: Text('${entry.key}'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t(entry.value),
                                  style: theme.textTheme.titleSmall,
                                ),
                                Text(switch (s.milestones[entry.key]) {
                                  null => t('{v0} active days in one streak', [
                                    entry.key,
                                  ]),
                                  final date => t('Reached {v0}', [
                                    text.short.format(DateTime.parse(date)),
                                  ]),
                                }, style: theme.textTheme.bodySmall),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget freezes(StreakStore store, StreakSummary s) {
    final text = CalendarText(
      AppStrings.of(context).language,
      hijriShift(prefs),
    );
    final history = [
      for (final date in s.earned) (date, 'Freeze earned'),
      for (final date in s.used) (date, 'Freeze applied'),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile(
            secondary: const Icon(Icons.shield_outlined),
            title: Text(t('Streak Freeze')),
            subtitle: Text(
              t(
                'A freeze holds your streak for one missed day. It never counts as worship or as an active day.',
              ),
            ),
            value: store.protection,
            onChanged: busy
                ? null
                : (v) => change(() => store.setProtection(v)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                figure(
                  t('Freezes available'),
                  t('{v0} of {v1}', [s.balance, freezeLimit]),
                ),
                if (store.protection)
                  Text(
                    s.balance >= freezeLimit
                        ? t('This is the most you can hold.')
                        : t(
                            '{v0} of {v1} active days in a row toward the next one.',
                            [s.towardFreeze, freezeBlock],
                          ),
                  ),
              ],
            ),
          ),
          if (history.isNotEmpty)
            ExpansionTile(
              title: Text(t('Freeze history')),
              children: [
                for (final (date, label) in history)
                  ListTile(
                    dense: true,
                    title: Text(t(label)),
                    subtitle: Text(text.full.format(DateTime.parse(date))),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String slotLabel(StreakSlot slot) => switch (slot) {
    StreakSlot.morning => t('Morning invitation'),
    StreakSlot.maghrib => t('After Maghrib'),
    StreakSlot.night => t('Before bedtime'),
  };

  Future<void> pickTime(StreakStore store, StreakSlot slot) async {
    final old = store.settings.time(slot);
    if (slot == StreakSlot.maghrib) {
      final value = await showModalBottomSheet<int>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final minutes in const [10, 20, 30, 45, 60])
                  ListTile(
                    title: Text(t('{v0} min after Maghrib', [minutes])),
                    selected: old == minutes,
                    trailing: old == minutes ? const Icon(Icons.check) : null,
                    onTap: () => Navigator.pop(sheet, minutes),
                  ),
              ],
            ),
          ),
        ),
      );
      if (value != null) await change(() => store.setTime(slot, value));
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: old ~/ 60, minute: old % 60),
    );
    if (time == null || !mounted) return;
    final value = time.hour * 60 + time.minute;
    if (!slot.valid(value)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Choose a time between noon and midnight. The day ends at midnight.',
            ),
          ),
        ),
      );
      return;
    }
    await change(() => store.setTime(slot, value));
  }

  /// Available even when a saved record cannot be read.
  Widget silence(StreakStore store) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: 8),
      child: TextButton.icon(
        icon: const Icon(Icons.notifications_off_outlined),
        onPressed: busy ? null : () => change(store.clearReminders),
        label: Text(t('Turn off all streak reminders')),
      ),
    ),
  );

  Widget reminders(StreakStore store) {
    final material = MaterialLocalizations.of(context);
    final located = selectedPlace(prefs!) != null;
    String detail(StreakSlot slot) {
      final value = store.settings.time(slot);
      if (slot == StreakSlot.maghrib) {
        return located
            ? t('{v0} min after Maghrib', [value])
            : t('Choose a prayer location in Quick setup.');
      }
      return material.formatTimeOfDay(
        TimeOfDay(hour: value ~/ 60, minute: value % 60),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final slot in StreakSlot.values) ...[
            SwitchListTile(
              title: Text(slotLabel(slot)),
              subtitle: Text(detail(slot)),
              value: store.reminders.contains(slot),
              onChanged:
                  busy ||
                      !store.tracking ||
                      (slot == StreakSlot.maghrib &&
                          !located &&
                          !store.reminders.contains(slot))
                  ? null
                  : (v) => change(
                      () => store.setReminder(slot, v),
                      problem: v ? AppProblem.permission : AppProblem.storage,
                    ),
            ),
            if (store.reminders.contains(slot))
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(start: 8),
                  child: TextButton.icon(
                    icon: const Icon(Icons.schedule),
                    onPressed: busy ? null : () => pickTime(store, slot),
                    label: Text(t('Change time')),
                  ),
                ),
              ),
          ],
          if (store.reminders.isNotEmpty) silence(store),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Text(
              t(
                'Sent only while the day is still open. Completing an activity cancels the rest of that day. Your other reminders stay the same.',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Widget privacy(StreakStore store) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          title: Text(t('Show the streak on Home')),
          subtitle: Text(t('Hiding it keeps your private history.')),
          value: !store.hidden,
          onChanged: busy ? null : (v) => change(() => store.setHidden(!v)),
        ),
        SwitchListTile(
          title: Text(t('Track daily activity')),
          subtitle: Text(
            t(
              'Turning this off stops new streak records and streak reminders. Your reading, prayer and Adhkar records stay as they are. The current streak ends if tracking stays off for a whole day.',
            ),
          ),
          value: store.tracking,
          onChanged: busy ? null : (v) => change(() => store.setTracking(v)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
          child: Text(
            t(
              'Your streak stays on this device and in backups you create. It is never compared with other people.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    return Scaffold(
      appBar: AppBar(title: Text(t('Daily Baraka Streak'))),
      body: SafeArea(
        child: p == null
            ? loadFailure ?? const Center(child: CircularProgressIndicator())
            : ListenableBuilder(
                listenable: StreakStore(p),
                builder: (context, _) {
                  final store = StreakStore(p);
                  final s = store.readable;
                  if (s == null) {
                    return Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            RetryPanel(AppProblem.load, () {
                              store
                                  .refresh()
                                  .catchError((Object _) {})
                                  .whenComplete(() {
                                    if (mounted) setState(() {});
                                  });
                            }),
                            if (store.reminders.isNotEmpty) silence(store),
                          ],
                        ),
                      ),
                    );
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            overview(store, s),
                            heading('Calendar'),
                            calendar(store, s),
                            heading('Milestones'),
                            milestones(s),
                            heading('Streak protection'),
                            freezes(store, s),
                            if (StreakAlerts.supported) ...[
                              heading('Reminders'),
                              reminders(store),
                            ],
                            heading('Display and privacy'),
                            privacy(store),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
