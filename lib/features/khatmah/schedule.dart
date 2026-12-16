import 'package:baraka30/services/interface_text.dart';
import '../../services/notification_service.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import '../../services/app_language.dart';
import '../../services/baraka_calendar.dart';
import 'package:flutter/services.dart';
import 'plan.dart';
import 'reminders.dart';
import 'rhythm.dart';
import 'insights.dart';
import 'store.dart';
import '../../services/khatmah.dart';

const _presets = {
  'Everyday': [1, 1, 1, 1, 1],
  'Ramadan': [4, 2, 2, 1, 3],
  'Travel': [3, 1, 1, 1, 4],
  'Study': [4, 1, 1, 2, 2],
};

class ScheduleSettings extends StatefulWidget {
  const ScheduleSettings(this.store, {super.key});
  final KhatmahStore store;
  @override
  State<ScheduleSettings> createState() => _ScheduleSettingsState();
}

class _ScheduleSettingsState extends State<ScheduleSettings> {
  late final p = widget.store.plan;
  late var profile = p.rhythm.profile;
  late String mode = p.rhythm.mode;
  late int mask = p.rhythm.free, factor = p.rhythm.factor;
  late List<int> weekday = [...p.weights], weekend = [...p.rhythm.freeWeights];
  int minutes = 30;
  bool adopt = false, saving = false;
  String? error;
  @override
  Widget build(BuildContext context) {
    final info = Insights(
      p.edit(
        rhythm: p.rhythm.edit(profile: profile),
        times: profile == p.rhythm.profile ? p.times : {},
      ),
      widget.store.archives,
      DateTime.now(),
      minimum: widget.store.minimumSeconds,
    );
    final suggested = min(info.suggested(minutes), profile.suggested);
    final shares = weekend.isEmpty ? weekday : weekend;
    Widget amounts(List<int> list, String title) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          interfaceText(context, title),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        for (int i = 0; i < 5; i++)
          Row(
            children: [
              Expanded(child: Text(interfaceText(context, prayerNames[i]))),
              IconButton(
                tooltip: interfaceText(context, "Reduce {v0}", [
                  interfaceText(context, prayerNames[i]),
                ]),
                onPressed: list[i] == 0
                    ? null
                    : () => setState(() {
                        list[i]--;
                        mode = 'Custom';
                      }),
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Text('${list[i]}'),
              IconButton(
                tooltip: interfaceText(context, "Increase {v0}", [
                  interfaceText(context, prayerNames[i]),
                ]),
                onPressed: list[i] >= 99
                    ? null
                    : () => setState(() {
                        list[i]++;
                        mode = 'Custom';
                      }),
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
      ],
    );
    return Scaffold(
      appBar: AppBar(title: Text(interfaceText(context, "Reading routine"))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              interfaceText(context, "How do you read?"),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final item in ReaderProfile.values)
                  ChoiceChip(
                    label: Text(item.label),
                    selected: item == profile,
                    onSelected: (_) => setState(() => profile = item),
                  ),
              ],
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      interfaceText(context, "{v0} · {v1} per page", [
                        interfaceText(
                          context,
                          info.learned
                              ? "Your recent pace"
                              : "Starting estimate",
                        ),
                        interfaceDuration(context, info.pace),
                      ]),
                    ),
                    Text(
                      interfaceText(context, "Available time · {v0} min/day", [
                        minutes,
                      ]),
                    ),
                    Slider(
                      value: minutes.toDouble(),
                      min: 5,
                      max: 180,
                      divisions: 35,
                      label: '$minutes min',
                      onChanged: (v) => setState(() => minutes = v.round()),
                    ),
                    Text(
                      interfaceText(
                        context,
                        "Suggested pace · {v0} pages a day",
                        [suggested],
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        interfaceText(context, "Adjust deadline to this pace"),
                      ),
                      value: adopt,
                      onChanged: (v) => setState(() => adopt = v),
                    ),
                    Text(switch (profile) {
                      ReaderProfile.printed =>
                        'Use Print log after reading from your copy.',
                      ReaderProfile.memory =>
                        'Log new reading and revision separately in Sessions.',
                      ReaderProfile.tajweed =>
                        'Repeat verses in the audio player. Repeats never add pages.',
                      _ =>
                        'After five timed pages across three days, estimates use your recent median.',
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              interfaceText(context, "Schedule presets"),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 6,
              children: [
                for (final e in _presets.entries)
                  ChoiceChip(
                    label: Text(interfaceText(context, e.key)),
                    selected: mode == e.key,
                    onSelected: (_) => setState(() {
                      weekday = [...e.value];
                      mode = e.key;
                    }),
                  ),
              ],
            ),
            Text(
              interfaceText(
                context,
                "Set relative shares. A weight of 2 gets twice as many pages as 1. Zero skips that prayer.",
              ),
            ),
            amounts(weekday, 'Regular days'),
            const Divider(),
            Text(
              interfaceText(context, "Free days"),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: 6,
              children: [
                for (int i = 0; i < 7; i++)
                  FilterChip(
                    label: Text(AppStrings.of(context).language.weekdays[i]),
                    selected: mask & (1 << i) != 0,
                    onSelected: (_) => setState(() => mask ^= 1 << i),
                  ),
              ],
            ),
            DropdownButton<int>(
              isExpanded: true,
              value: factor,
              items: [
                for (int n = 1; n <= 4; n++)
                  DropdownMenuItem(
                    value: n,
                    child: Text(
                      interfaceText(context, "{v0}× reading on free days", [n]),
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => factor = v!),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                interfaceText(context, "Different prayer shares on free days"),
              ),
              value: weekend.isNotEmpty,
              onChanged: (v) => setState(() => weekend = v ? [...weekday] : []),
            ),
            if (weekend.isNotEmpty) amounts(weekend, 'Free days'),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      if (!weekday.any((w) => w > 0) ||
                          !shares.any((w) => w > 0)) {
                        setState(
                          () => error =
                              'Choose at least one prayer for each type of day.',
                        );
                        return;
                      }
                      setState(() => saving = true);
                      try {
                        var draft = p.edit(
                          weights: weekday,
                          rhythm: p.rhythm.edit(
                            mode: mode,
                            free: mask,
                            factor: factor,
                            profile: profile,
                            freeWeights: weekend,
                            styles: {},
                            windows: {},
                          ),
                        );
                        if (adopt) {
                          final paced = draft.recover(
                            Recovery.custom,
                            DateTime.now(),
                            custom: suggested,
                          );
                          draft = paced.edit(
                            rhythm: paced.rhythm.edit(factor: factor),
                          );
                        }
                        await widget.store.configure(draft);
                        if (context.mounted) Navigator.pop(context);
                      } catch (e) {
                        if (mounted) {
                          setState(() {
                            saving = false;
                            error = e is RangeError
                                ? 'Increase the pace to finish within 604 days.'
                                : 'Unable to save this routine.';
                          });
                        }
                      }
                    },
              child: Text(interfaceText(context, "Save routine")),
            ),
          ],
        ),
      ),
    );
  }
}

class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen(this.store, {super.key});
  final KhatmahStore store;
  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  late final p = widget.store.plan;
  Recovery option = Recovery.gentle;
  late int free = p.rhythm.free == 0 ? 96 : p.rhythm.free;
  late int? custom = p.usual;
  bool light = false, busy = false;
  int amount = 1;
  String? failure;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final day = p.on(now);
    final gap = p.behind(now);
    final current = day.left;
    final date = CalendarText(
      AppStrings.of(context).language,
      hijriShift(widget.store.prefs),
    ).dual;
    KhatmahPlan? candidate;
    try {
      if (light) {
        candidate = p.light(now, day.done + amount.clamp(0, current));
      } else if (option != Recovery.custom || (custom ?? 0) > 0) {
        candidate = p.recover(option, now, custom: custom, free: free);
      }
    } on RangeError {
      candidate = null;
    }
    final preview = candidate;
    return Scaffold(
      appBar: AppBar(title: Text(interfaceText(context, "Adjust my plan"))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              interfaceText(context, "Continue at your pace"),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              interfaceText(context, "{v0} pages remaining · {v1} left today", [
                p.remaining,
                current,
              ]),
            ),
            if (gap > 0)
              Text(
                interfaceText(
                  context,
                  "{v0} pages above your usual pace over the remaining days. Choose how to fit them in.",
                  [gap],
                ),
              ),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(interfaceText(context, "Recovery")),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(interfaceText(context, "Light day")),
                ),
              ],
              selected: {light},
              onSelectionChanged: (v) => setState(() => light = v.first),
            ),
            if (light) ...[
              const SizedBox(height: 14),
              Text(
                interfaceText(context, "{v0} more pages today", [
                  amount.clamp(0, current),
                ]),
              ),
              if (current > 0)
                Slider(
                  min: 0,
                  max: current.toDouble(),
                  divisions: min(200, current),
                  value: amount.clamp(0, current).toDouble(),
                  onChanged: (v) => setState(() => amount = v.round()),
                ),
              Text(
                interfaceText(
                  context,
                  "Zero makes today a rest day. Unfinished pages move to later days. Your reading history stays intact.",
                ),
              ),
            ] else ...[
              for (final e in const {
                Recovery.gentle: (
                  'Gentle',
                  'Spread the remaining pages evenly.',
                ),
                Recovery.freeDays: (
                  'Free days',
                  'Read twice as much on selected days.',
                ),
                Recovery.quick: (
                  'Quick recovery',
                  'Catch up over the next five days or by the deadline.',
                ),
                Recovery.extend: (
                  'Extend deadline',
                  'Keep your usual daily pace.',
                ),
                Recovery.custom: (
                  'My own pace',
                  'Choose a daily limit and update the end date.',
                ),
              }.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    option == e.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  selected: option == e.key,
                  title: Text(interfaceText(context, e.value.$1)),
                  subtitle: Text(interfaceText(context, e.value.$2)),
                  onTap: () => setState(() => option = e.key),
                ),
              if (option == Recovery.freeDays)
                Wrap(
                  spacing: 6,
                  children: [
                    for (int i = 0; i < 7; i++)
                      FilterChip(
                        label: Text(
                          AppStrings.of(context).language.weekdays[i],
                        ),
                        selected: free & (1 << i) != 0,
                        onSelected: (_) => setState(() => free ^= 1 << i),
                      ),
                  ],
                ),
              if (option == Recovery.custom)
                TextFormField(
                  initialValue: custom?.toString(),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  decoration: InputDecoration(
                    labelText: interfaceText(context, "Pages per day"),
                  ),
                  onChanged: (v) => setState(() => custom = int.tryParse(v)),
                ),
            ],
            if (preview == null || (custom ?? 1) > 18120)
              Text(
                interfaceText(
                  context,
                  "Choose a pace between 1 and 18,120 pages that fits within 604 days.",
                ),
              )
            else ...[
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        interfaceText(context, "Preview · finish {v0}", [
                          date(preview.deadline),
                        ]),
                      ),
                      Text(
                        interfaceText(context, "{v0} more pages today", [
                          preview.on(now).left,
                        ]),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        interfaceText(context, "Prayer shares · {v0}", [
                          preview.on(now).quotas.join(" / "),
                        ]),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        interfaceText(
                          context,
                          "Next seven days if you follow the plan",
                        ),
                      ),
                      Text(_forecast(preview, now)),
                    ],
                  ),
                ),
              ),
              FilledButton(
                onPressed: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        try {
                          await widget.store.configure(preview);
                          if (context.mounted) Navigator.pop(context);
                        } catch (_) {
                          if (mounted) {
                            setState(() {
                              busy = false;
                              failure = 'Could not save changes.';
                            });
                          }
                        }
                      },
                child: Text(interfaceText(context, "Apply changes")),
              ),
            ],
            if (failure != null) Text(failure!),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      await Khatmah(
                        widget.store.prefs,
                      ).pause(!widget.store.paused);
                      if (context.mounted) Navigator.pop(context);
                    },
              child: Text(
                widget.store.paused
                    ? interfaceText(context, "Resume plan")
                    : interfaceText(context, "Pause plan and reminders"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _forecast(KhatmahPlan candidate, DateTime date) {
    int n = candidate.remaining;
    final list = <String>[];
    for (int i = 0; i < min(7, max(1, candidate.on(date).daysLeft)); i++) {
      final d = civil(date).add(Duration(days: i));
      final today = i == 0
          ? candidate.on(date).left
          : candidate.rhythm.target(
              d,
              n,
              max(1, candidate.on(date).daysLeft - i),
            );
      list.add(
        '${AppStrings.of(context).language.weekdays[d.weekday - 1]} $today',
      );
      n -= today;
    }
    return list.join(' · ');
  }
}

class AlertOptions extends StatefulWidget {
  const AlertOptions(this.store, {super.key});
  final KhatmahStore store;
  @override
  State<AlertOptions> createState() => _AlertOptionsState();
}

class _AlertOptionsState extends State<AlertOptions> {
  late final pref = widget.store.preferences;
  late final copy = widget.store.copy;
  late String mode = pref.style;
  late int start = pref.from ?? 1320, end = pref.to ?? 300;
  late bool quiet = pref.from != null,
      followUp = pref.followUp,
      easeBack = pref.easeBack;
  late final routines = {...pref.routines};
  late int? review = pref.review;
  bool busy = false;
  TimeOfDay time(int m) => TimeOfDay(hour: m ~/ 60, minute: m % 60);
  ReminderPreferences get draft => ReminderPreferences(
    style: mode,
    from: quiet ? start : null,
    to: quiet ? end : null,
    routines: routines,
    review: review,
    followUp: followUp,
    easeBack: easeBack,
  );

  Future<void> select(int initial, ValueChanged<int> change) async {
    final value = await showTimePicker(
      context: context,
      initialTime: time(initial),
    );
    if (value != null && mounted) {
      setState(() => change(value.hour * 60 + value.minute));
    }
  }

  Future<void> save() async {
    setState(() => busy = true);
    final settings = draft;
    bool permission =
        settings.hasSchedule && !pref.hasSchedule || followUp && !pref.followUp;
    try {
      if (permission) {
        await NotificationService.instance.requestAlarmNotificationAccess();
      }
      permission = false;
      await widget.store.changeAlerts(settings);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              copy(
                permission
                    ? 'Allow notifications in Android settings'
                    : 'Could not save changes',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget routine(
    String title,
    int? minutes,
    int initial,
    ValueChanged<int?> change,
  ) {
    final warning = minutes != null && draft.quiet(minutes);
    return ListTile(
      leading: Switch(
        value: minutes != null,
        onChanged: (v) {
          if (v) {
            select(initial, change);
          } else {
            setState(() => change(null));
          }
        },
      ),
      title: Text(copy(title)),
      subtitle: minutes == null
          ? null
          : Text(
              [
                time(minutes).format(context),
                if (warning) copy('During quiet hours'),
              ].join(' · '),
              style: warning
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
      trailing: const Icon(Icons.schedule),
      onTap: () => select(minutes ?? initial, change),
    );
  }

  @override
  Widget build(BuildContext context) {
    final evening = widget.store.plan.evening;
    return Scaffold(
      appBar: AppBar(title: Text(copy('Reading reminders'))),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                copy('Daily routines'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (int i = 0; i < ReminderPreferences.labels.length; i++)
                routine(
                  ReminderPreferences.labels[i],
                  routines[i],
                  ReminderPreferences.defaults[i],
                  (m) {
                    if (m == null) {
                      routines.remove(i);
                    } else {
                      routines[i] = m;
                    }
                  },
                ),
              routine('Weekly review', review, 1140, (m) => review = m),
              const Divider(),
              for (final e in const {
                'Gentle': 'Fajr and Isha only',
                'Balanced': 'Each selected prayer',
                'Focused': 'Include pages left today',
              }.entries)
                ListTile(
                  title: Text(copy(e.key)),
                  subtitle: Text(copy(e.value)),
                  leading: Icon(
                    mode == e.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                  ),
                  onTap: () => setState(() => mode = e.key),
                ),
              TextButton(
                onPressed: () async {
                  await Navigator.pushNamed(context, '/reminders');
                  if (mounted) setState(() {});
                },
                child: Text(copy('Prayer selection and delays')),
              ),
              const Divider(),
              if (evening != null && evening + 45 < 1440 || followUp)
                SwitchListTile(
                  title: Text(copy('Check again in 45 minutes')),
                  subtitle: Text(
                    [
                      copy('Only after an unfinished evening check-in'),
                      if (evening != null && evening + 45 < 1440)
                        time(evening + 45).format(context),
                      if (evening != null && draft.quiet(evening + 45))
                        copy('During quiet hours'),
                    ].join(' · '),
                  ),
                  value: followUp,
                  onChanged: (v) => setState(() => followUp = v),
                ),
              SwitchListTile(
                title: Text(
                  copy('After 3 missed days, suggest one page once a day'),
                ),
                value: easeBack,
                onChanged: (v) => setState(() => easeBack = v),
              ),
              SwitchListTile(
                title: Text(copy('Quiet hours')),
                value: quiet,
                onChanged: (v) => setState(() => quiet = v),
              ),
              if (quiet)
                for (final a in [true, false])
                  ListTile(
                    title: Text(copy(a ? 'Start' : 'End')),
                    trailing: Text(time(a ? start : end).format(context)),
                    onTap: () => select(a ? start : end, (m) {
                      if (a) {
                        start = m;
                      } else {
                        end = m;
                      }
                    }),
                  ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: busy || quiet && start == end ? null : save,
            child: Text(copy('Save preferences')),
          ),
        ),
      ),
    );
  }
}
