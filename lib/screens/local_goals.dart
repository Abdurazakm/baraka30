import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'circle.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';

int? parseGoal(String text, {required bool pages}) {
  final value = text.trim();
  if (!(pages
          ? RegExp(r'^[0-9]{1,6}$')
          : RegExp(r'^[0-9]{1,8}([.,][0-9]{1,2})?$'))
      .hasMatch(value)) {
    return null;
  }
  final parts = value.split(RegExp('[.,]'));
  final result = pages
      ? int.parse(value)
      : int.parse(parts.first) * 100 +
            int.parse((parts.length == 1 ? '' : parts.last).padRight(2, '0'));
  return result > 0 ? result : null;
}

class LocalGoals extends StatefulWidget {
  final bool family;
  const LocalGoals({super.key, this.family = false});
  @override
  State<LocalGoals> createState() => _GoalState();
}

class _GoalState extends State<LocalGoals> with RecoverableLoad {
  SharedPreferences? prefs;
  String currency = 'SAR';
  late DateTime month = DateTime.now();
  bool busy = false;
  int group = 0;
  bool get pages => widget.family;
  String get space => group == 0 ? 'household' : 'circle.$group';
  String get id =>
      'local.v1.${pages ? space : currency}.${dayKey(month).substring(0, 7)}';
  String t(String en, String am) => words(context, en, am);
  String display(int n) => pages
      ? t(interfaceText(context, "{v0} pages", [n]), '$n ገጾች')
      : '${n ~/ 100}.${(n % 100).toString().padLeft(2, '0')} $currency';
  @override
  void initState() {
    super.initState();
    loadPreferences((p) {
      prefs = p;
      currency = p.getString('local.currency') == 'ETB' ? 'ETB' : 'SAR';
    });
  }

  Future<void> save(Future<bool> Function() change) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!await change()) throw StateError('Write failed');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t('Could not save. Try again.', 'ማስቀመጥ አልተቻለም። እንደገና ይሞክሩ።'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit(bool target) async {
    final key = id;
    final form = GlobalKey<FormState>();
    String text = '';
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          target
              ? t('Monthly goal', 'ወርሃዊ ግብ')
              : pages
              ? t('Pages read together', 'በጋራ የተነበቡ ገጾች')
              : t('Record a gift', 'ስጦታ መዝግብ'),
        ),
        content: Form(
          key: form,
          child: TextFormField(
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(decimal: !pages),
            decoration: InputDecoration(
              labelText: pages ? t('Pages', 'ገጾች') : currency,
            ),
            onChanged: (v) => text = v,
            validator: (v) => parseGoal(v ?? '', pages: pages) == null
                ? t('Enter a positive amount', 'ከዜሮ በላይ ያስገቡ')
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, parseGoal(text, pages: pages));
              }
            },
            child: Text(t('Save', 'አስቀምጥ')),
          ),
        ],
      ),
    );
    if (amount == null || !mounted) return;
    if (target) {
      await save(() => prefs!.setInt('$key.goal', amount));
      return;
    }
    final today = dayKey(DateTime.now());
    if (!key.endsWith(today.substring(0, 7))) {
      setState(() => month = DateTime.now());
      return;
    }
    await save(
      () => prefs!.setStringList(key, [
        ...prefs!.getStringList(key) ?? [],
        '$today|$amount',
      ]),
    );
  }

  Future<void> deed() async {
    var type = 'Sadaqah', amount = '', note = '';
    final form = GlobalKey<FormState>();
    final key = id;
    final row = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          scrollable: true,
          title: Text(t('Charitable deed', 'የበጎ አድራጎት ተግባር')),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final v in ['Sadaqah', 'Zakat', 'Service'])
                      ChoiceChip(
                        label: Text(v),
                        selected: type == v,
                        onSelected: (_) => refresh(() => type = v),
                      ),
                  ],
                ),
                if (type != 'Service')
                  TextFormField(
                    key: const ValueKey('amount'),
                    initialValue: amount,
                    decoration: InputDecoration(labelText: currency),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (v) => amount = v,
                    validator: (v) => parseGoal(v ?? '', pages: false) == null
                        ? t('Enter a positive amount', 'ከዜሮ በላይ ያስገቡ')
                        : null,
                  ),
                TextFormField(
                  key: const ValueKey('note'),
                  maxLength: 160,
                  decoration: InputDecoration(
                    labelText: t('Description', 'መግለጫ'),
                  ),
                  onChanged: (v) => note = v.trim().replaceAll('|', ' '),
                  validator: (_) => type == 'Service' && note.isEmpty
                      ? t('Describe the deed', 'ተግባሩን ይግለጹ')
                      : null,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'ሰርዝ')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(
                    ctx,
                    '${dayKey(DateTime.now())}|$type|$note|${type == "Service" ? 0 : parseGoal(amount, pages: false)}',
                  );
                }
              },
              child: Text(t('Save', 'አስቀምጥ')),
            ),
          ],
        ),
      ),
    );
    if (row != null && mounted) {
      await save(
        () => prefs!.setStringList(key, [
          ...prefs!.getStringList(key) ?? [],
          row,
        ]),
      );
    }
  }

  Future<void> remove(int index) async {
    final key = id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          index < 0
              ? t('Clear this month and goal?', 'ይህን ወር እና ግብ ላጥፋ?')
              : t('Remove this entry?', 'ይህን ግቤት ላጥፋ?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Remove', 'አጥፋ')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await save(() async {
      if (index < 0) {
        return await prefs!.remove(key) && await prefs!.remove('$key.goal');
      }
      final list = prefs!.getStringList(key)!..removeAt(index);
      return prefs!.setStringList(key, list);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    final rows = p?.getStringList(id) ?? [];
    final goal = p?.getInt('$id.goal') ?? 0;
    int value(String row) => int.tryParse(row.split('|').last) ?? 0;
    final total = rows.fold<int>(0, (n, row) => n + value(row));
    final today = DateTime.now();
    final current = month.month == today.month && month.year == today.year;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          if (p != null && !pages)
            IconButton(
              icon: const Icon(Icons.bar_chart_rounded),
              tooltip: t('Annual summary', 'ዓመታዊ ማጠቃለያ'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (ctx) {
                  final totals = List.generate(
                    12,
                    (index) => givingTotals(p, currency, month.year, index + 1),
                  );
                  final high = totals.fold<int>(
                    1,
                    (n, m) => n > m.money ? n : m.money,
                  );
                  int sum(int Function(Giving) field) =>
                      totals.fold(0, (n, m) => n + field(m));
                  return FractionallySizedBox(
                    heightFactor: .85,
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(
                          '${month.year} · ${display(sum((m) => m.money))}',
                          style: theme.textTheme.headlineSmall,
                        ),
                        Text(
                          '${t("Sadaqah", "ሰደቃ")} · ${display(sum((m) => m.sadaqah))}\n${t("Zakat", "ዘካ")} · ${display(sum((m) => m.zakat))}\n${t("Service", "አገልግሎት")} · ${sum((m) => m.service)}',
                        ),
                        for (final (i, m) in totals.indexed)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${i + 1} · ${display(m.money)} · ${t("Service", "አገልግሎት")} ${m.service}',
                            ),
                            subtitle: LinearProgressIndicator(
                              value: m.money / high,
                            ),
                            onTap:
                                DateTime(
                                  month.year,
                                  i + 1,
                                ).isAfter(DateTime.now())
                                ? null
                                : () {
                                    setState(
                                      () => month = DateTime(month.year, i + 1),
                                    );
                                    Navigator.pop(ctx);
                                  },
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
        title: Text(
          pages
              ? t('Family reading', 'የቤተሰብ ንባብ')
              : t('Charity journal', 'የሰደቃ መዝገብ'),
        ),
      ),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: rows.length + 1,
                itemBuilder: (ctx, i) {
                  if (i > 0) {
                    final index = rows.length - i, row = rows[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        row.contains('|Service|')
                            ? t('Service', 'አገልግሎት')
                            : display(value(row)),
                      ),
                      subtitle: Text(
                        row.split('|').length == 4
                            ? row.split('|').take(3).join(' · ')
                            : '${row.split("|").first}${pages ? "" : " · Sadaqah"}',
                      ),
                      trailing: IconButton(
                        tooltip: t('Remove entry', 'ግቤት አጥፋ'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: busy ? null : () => remove(index),
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        pages
                            ? t(
                                'Use agreed aliases. Mark portions on this device and share updates with your group.',
                                'በዚህ መሣሪያ ላይ የጋራ የገጽ ድምር። የግል ንባብ መዝገብ አይቀየርም።',
                              )
                            : t(
                                'Personal record only. No transfers or Zakat calculations. Saved locally without extra encryption.',
                                'የግል መዝገብ ብቻ። የገንዘብ ዝውውር ወይም የዘካ ስሌት የለም። ያለ ተጨማሪ ምስጠራ ይቀመጣል።',
                              ),
                      ),
                      if (pages) ...[
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final g in [0, 1, 2, 3])
                              ChoiceChip(
                                label: Text(
                                  g == 0
                                      ? t('Household', 'ቤተሰብ')
                                      : t(
                                          interfaceText(context, "Group {v0}", [
                                            g,
                                          ]),
                                          'ቡድን $g',
                                        ),
                                ),
                                selected: group == g,
                                onSelected: busy
                                    ? null
                                    : (_) => setState(() => group = g),
                              ),
                          ],
                        ),
                        Text(
                          t(
                            'These are separate shared totals. Anyone using this device can see them.',
                            'እያንዳንዱ ቡድን የራሱ ድምር አለው። በስልኩ ላይ ለሁሉም ይታያሉ።',
                          ),
                        ),
                      ],
                      if (!pages)
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final c in ['SAR', 'ETB'])
                              ChoiceChip(
                                label: Text(c),
                                selected: currency == c,
                                onSelected: busy
                                    ? null
                                    : (_) {
                                        setState(() => currency = c);
                                        p.setString('local.currency', c);
                                      },
                              ),
                          ],
                        ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: t('Previous month', 'ያለፈው ወር'),
                            icon: const Icon(Icons.chevron_left),
                            onPressed: busy
                                ? null
                                : () => setState(
                                    () => month = DateTime(
                                      month.year,
                                      month.month - 1,
                                    ),
                                  ),
                          ),
                          Flexible(
                            child: Text(
                              dayKey(month).substring(0, 7),
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: t('Next month', 'ቀጣዩ ወር'),
                            icon: const Icon(Icons.chevron_right),
                            onPressed: current || busy
                                ? null
                                : () => setState(
                                    () => month = DateTime(
                                      month.year,
                                      month.month + 1,
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      Card(
                        color: theme.colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t('Recorded', 'የተመዘገበ')),
                              Text(
                                display(total),
                                style: theme.textTheme.headlineMedium,
                              ),
                              if (goal > 0) ...[
                                const SizedBox(height: 10),
                                LinearProgressIndicator(
                                  value: (total / goal).clamp(0, 1),
                                  minHeight: 8,
                                ),
                                const SizedBox(height: 8),
                                Text('${t("Goal", "ግብ")} · ${display(goal)}'),
                              ],
                              if (current)
                                TextButton.icon(
                                  icon: const Icon(Icons.flag_outlined),
                                  label: Text(t('Monthly goal', 'ወርሃዊ ግብ')),
                                  onPressed: busy ? null : () => edit(true),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (current)
                        FilledButton.icon(
                          icon: const Icon(Icons.add),
                          label: Text(
                            pages
                                ? t('Add pages', 'ገጾች ጨምር')
                                : t('Record a gift', 'ስጦታ መዝግብ'),
                          ),
                          onPressed: busy ? null : () => edit(false),
                        ),
                      if (current && !pages)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.volunteer_activism_outlined),
                          label: Text(
                            t(
                              'Sadaqah, Zakat or service',
                              'ሰደቃ፣ ዘካ ወይም አገልግሎት',
                            ),
                          ),
                          onPressed: busy ? null : deed,
                        ),
                      if (pages && current)
                        CirclePlan(p, group, key: ValueKey(group)),
                      if (rows.isNotEmpty || goal > 0)
                        TextButton(
                          onPressed: busy ? null : () => remove(-1),
                          child: Text(t('Clear this month', 'ይህን ወር አጽዳ')),
                        ),
                      const Divider(),
                    ],
                  );
                },
              ),
            ),
    );
  }
}

class Giving {
  int sadaqah = 0, zakat = 0, service = 0;
  int get money => sadaqah + zakat;
}

Giving givingTotals(SharedPreferences p, String currency, int year, int month) {
  final sum = Giving();
  for (final row
      in p.getStringList(
            'local.v1.$currency.$year-${month.toString().padLeft(2, "0")}',
          ) ??
          <String>[]) {
    final parts = row.split('|');
    final cents = int.tryParse(parts.last) ?? 0;
    if (parts.length == 4 && parts[1] == 'Service') {
      sum.service++;
    } else if (parts.length == 4 && parts[1] == 'Zakat') {
      sum.zakat += cents;
    } else {
      sum.sadaqah += cents;
    }
  }
  return sum;
}
