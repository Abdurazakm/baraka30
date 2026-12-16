import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import '../features/adhkar/reading_type.dart';

class PersonalItem {
  final String text;
  final int goal;
  final String date;
  final int tally;
  const PersonalItem(this.text, this.goal, this.date, this.tally);
  int count(String day) => day == date ? tally : 0;
  String encode() => jsonEncode([text, goal, date, tally]);
  factory PersonalItem.decode(String raw) {
    final row = jsonDecode(raw) as List;
    return PersonalItem(
      row[0] as String,
      row[1] as int,
      row[2] as String,
      row[3] as int,
    );
  }
}

class PersonalAzkar extends StatefulWidget {
  final String label;
  final int session;
  final SharedPreferences prefs;
  const PersonalAzkar({
    super.key,
    required this.label,
    required this.session,
    required this.prefs,
  });
  @override
  State<PersonalAzkar> createState() => _PersonalAzkarState();
}

class _PersonalAzkarState extends State<PersonalAzkar> {
  String get key => 'personal.azkar.${widget.session}';
  String get today => dayKey(DateTime.now());
  late Timer rollover;
  @override
  void dispose() {
    rollover.cancel();
    super.dispose();
  }

  late List<PersonalItem> items;
  int? focus;
  bool saving = false;
  bool autoAdvance = true;
  bool large = false;
  String t(String en, String am) => words(context, en, am);
  @override
  void initState() {
    super.initState();
    var lastDay = today;
    rollover = Timer.periodic(const Duration(seconds: 10), (_) {
      if (lastDay != today) {
        lastDay = today;
        setState(() => focus = null);
      }
    });
    items = (widget.prefs.getStringList(key) ?? [])
        .map(PersonalItem.decode)
        .toList();
    autoAdvance = widget.prefs.getBool('personal.advance') ?? true;
    large = widget.prefs.getBool('personal.large') ?? false;
  }

  int firstPending() => items.indexWhere((e) => e.count(today) < e.goal);
  Future<bool> persist(List<PersonalItem> next) async {
    if (saving) return false;
    setState(() => saving = true);
    try {
      final ok = await widget.prefs.setStringList(
        key,
        next.map((e) => e.encode()).toList(),
      );
      if (!ok) throw StateError('Write failed');
      if (!mounted) return false;
      setState(() => items = next);
      return true;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('Could not save. Try again.', 'ማስቀመጥ አልተቻለም።')),
          ),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> edit([int? index]) async {
    final item = index == null ? null : items[index];
    final form = GlobalKey<FormState>();
    String text = item?.text ?? '';
    int? goal = item?.goal ?? 1;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(t('Personal entry', 'የግል ጽሑፍ')),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StatefulBuilder(
                builder: (context, refresh) {
                  final rtl = AdhkarType.isArabic(text);
                  return TextFormField(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: rtl
                        ? AdhkarType(widget.prefs).arabic(context, fontSize: 24)
                        : null,
                    initialValue: text,
                    autofocus: true,
                    minLines: 2,
                    maxLines: 6,
                    maxLength: 3000,
                    decoration: InputDecoration(
                      labelText: t('Your text', 'የእርስዎ ጽሑፍ'),
                    ),
                    onChanged: (v) {
                      text = v.trim();
                      if (rtl != AdhkarType.isArabic(text)) refresh(() {});
                    },
                    validator: (_) =>
                        text.isEmpty ? t('Enter text', 'ጽሑፍ ያስገቡ') : null,
                  );
                },
              ),
              TextFormField(
                initialValue: goal.toString(),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: t('Personal target', 'የግል ግብ'),
                ),
                onChanged: (v) => goal = int.tryParse(v),
                validator: (_) => goal == null || goal! < 1 || goal! > 9999
                    ? t('Choose 1 to 9999', 'ከ1 እስከ 9999 ይምረጡ')
                    : null,
              ),
              if (item != null)
                Text(
                  t(
                    'Changing the text restarts this entry.',
                    'ጽሑፉን መቀየር ቆጠራውን ያስጀምራል።',
                  ),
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
              if (form.currentState!.validate()) Navigator.pop(ctx, true);
            },
            child: Text(t('Save', 'አስቀምጥ')),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;
    final entry = PersonalItem(
      text,
      goal!,
      today,
      item != null && item.text == text ? item.count(today).clamp(0, goal!) : 0,
    );
    final next = [...items];
    if (index == null) {
      next.add(entry);
    } else {
      next[index] = entry;
    }
    await persist(next);
  }

  Future<void> count(int i, int delta) async {
    final entry = items[i];
    final date = today;
    final n = (entry.count(date) + delta).clamp(0, entry.goal);
    final next = [...items]
      ..[i] = PersonalItem(entry.text, entry.goal, date, n);
    if (!await persist(next) || !mounted) return;
    if (delta > 0 && n == entry.goal) {
      if (widget.prefs.getBool('dhikr_vibration_enabled') ?? true) {
        HapticFeedback.lightImpact();
      }
      if (autoAdvance && focus == i) {
        final pending = firstPending();
        if (pending >= 0) {
          setState(() => focus = pending);
          ScaffoldMessenger.of(context)
            ..clearSnackBars()
            ..showSnackBar(
              SnackBar(
                content: Text(t('Entry complete', 'ተጠናቋል')),
                action: SnackBarAction(
                  label: t('Undo', 'መልስ'),
                  onPressed: () {
                    if (mounted &&
                        today == date &&
                        i < items.length &&
                        identical(items[i], next[i])) {
                      setState(() => focus = i);
                      count(i, -1);
                    }
                  },
                ),
              ),
            );
        }
      }
    }
  }

  Future<void> remove(int i) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Delete this entry?', 'ጽሑፉ ይጥፋ?')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Delete', 'አጥፋ')),
          ),
        ],
      ),
    );
    if (mounted &&
        confirmed == true &&
        await persist([...items]..removeAt(i)) &&
        mounted) {
      setState(() => focus = null);
    }
  }

  Widget entryCard(int i) {
    final e = items[i];
    final n = e.count(today);
    final done = n == e.goal;
    final rtl = AdhkarType.isArabic(e.text);
    final type = AdhkarType(widget.prefs);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('${i + 1} / ${items.length}')),
                IconButton(
                  tooltip: t('Edit', 'አስተካክል'),
                  onPressed: saving ? null : () => edit(i),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: t('Delete', 'አጥፋ'),
                  onPressed: saving ? null : () => remove(i),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            SelectableText(
              e.text,
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              style: rtl
                  ? type.arabic(context, fontSize: type.size + (large ? 6 : 0))
                  : type
                        .body(context)
                        .copyWith(fontSize: type.bodySize + (large ? 12 : 4)),
            ),
            const SizedBox(height: 18),
            LinearProgressIndicator(value: n / e.goal),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: Size(0, focus == null ? 52 : 84),
                    ),
                    onPressed: done || saving ? null : () => count(i, 1),
                    icon: Icon(done ? Icons.check : Icons.add),
                    label: Text('$n / ${e.goal}'),
                  ),
                ),
                IconButton(
                  tooltip: t('Undo', 'መልስ'),
                  onPressed: saving || n == 0 ? null : () => count(i, -1),
                  icon: const Icon(Icons.undo),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = focus;
    final complete = items.where((e) => e.count(today) >= e.goal).length;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.label),
        actions: [
          IconButton(
            tooltip: t('Text size', 'የጽሑፍ መጠን'),
            icon: const Icon(Icons.text_fields),
            onPressed: () {
              setState(() => large = !large);
              widget.prefs.setBool('personal.large', large);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t('My entries • Personal use only', 'የግል ጽሑፎቼ'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              t(
                'Stored on this device without extra encryption. These entries are not scholar-reviewed.',
                'ያለ ተጨማሪ ምስጠራ ይቀመጣል። ጽሑፎቹ በዓሊም አልተገመገሙም።',
              ),
            ),
            const SizedBox(height: 16),
            if (items.isNotEmpty) ...[
              Text(
                '$complete / ${items.length}  ${t("completed today", "ዛሬ ተጠናቋል")}',
              ),
              LinearProgressIndicator(value: complete / items.length),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(
                      () => focus = current == null
                          ? firstPending().clamp(0, items.length - 1)
                          : null,
                    ),
                    icon: Icon(
                      current == null ? Icons.filter_center_focus : Icons.list,
                    ),
                    label: Text(
                      current == null
                          ? t('Focus mode', 'በተናጠል')
                          : t('List mode', 'ዝርዝር'),
                    ),
                  ),
                  if (current == null)
                    TextButton.icon(
                      onPressed: saving ? null : () => edit(),
                      icon: const Icon(Icons.add),
                      label: Text(t('Add entry', 'ጨምር')),
                    ),
                ],
              ),
              if (current == null)
                for (int i = 0; i < items.length; i++) entryCard(i)
              else ...[
                SwitchListTile(
                  title: Text(t('Auto advance', 'በራስ ወደ ቀጣዩ')),
                  value: autoAdvance,
                  onChanged: (v) {
                    setState(() => autoAdvance = v);
                    widget.prefs.setBool('personal.advance', v);
                  },
                ),
                entryCard(current),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      tooltip: t('Previous', 'ቀዳሚ'),
                      icon: const Icon(Icons.arrow_back),
                      onPressed: current == 0
                          ? null
                          : () => setState(() => focus = current - 1),
                    ),
                    IconButton(
                      tooltip: t('Next', 'ቀጣይ'),
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: current == items.length - 1
                          ? null
                          : () => setState(() => focus = current + 1),
                    ),
                  ],
                ),
              ],
              if (complete == items.length)
                FilledButton(
                  onPressed: () {
                    if (firstPending() < 0) {
                      Navigator.pop(context, today);
                    }
                  },
                  child: Text(t('Mark session complete', 'ክፍለ ጊዜው ተጠናቋል')),
                ),
            ] else
              FilledButton.icon(
                onPressed: () => edit(),
                icon: const Icon(Icons.add),
                label: Text(t('Add entry', 'ጨምር')),
              ),
          ],
        ),
      ),
    );
  }
}
