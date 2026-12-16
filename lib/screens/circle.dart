import '../services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import 'hadith_library.dart';
import 'circle_exchange.dart';
import 'more_screen.dart' show redistribute;

class CirclePlan extends StatefulWidget {
  final SharedPreferences prefs;
  final int group;
  const CirclePlan(this.prefs, this.group, {super.key});
  @override
  State<CirclePlan> createState() => _CirclePlanState();
}

class _CirclePlanState extends State<CirclePlan> {
  String get key => 'circle.goal.${widget.group}';
  String get progress => 'circle.done.${widget.group}';
  String t(String en, String am) => words(context, en, am);
  String name(int n) =>
      n == 0 ? t('Khatmah', 'ኸትማ') : surahTitle(context, Quran.getSurah(n));
  int length(int n) => n == 0 ? 604 : Quran.getSurah(n).verseCount;
  Future<void> configure(List<String>? old) async {
    int chapter = old == null ? 0 : int.parse(old.first);
    String names = old?.skip(1).join(', ') ?? '';
    final form = GlobalKey<FormState>();
    List<String> people() => names
        .split(RegExp('[,،]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final value = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(t('Assign portions', 'ንባብ ክፈል')),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 260,
                  child: DropdownButton<int>(
                    value: chapter,
                    isExpanded: true,
                    items: [
                      for (int i = 0; i <= 114; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(i == 0 ? name(i) : '$i · ${name(i)}'),
                        ),
                    ],
                    onChanged: (v) => update(() => chapter = v!),
                  ),
                ),
                TextFormField(
                  initialValue: names,
                  decoration: InputDecoration(
                    labelText: t(
                      'Aliases, separated by commas',
                      'በኮማ የተለዩ ቅጽል ስሞች',
                    ),
                  ),
                  onChanged: (s) => names = s,
                  validator: (_) {
                    final a = people();
                    if (a.isEmpty ||
                        a.toSet().length != a.length ||
                        a.length > 30 ||
                        a.length > length(chapter) ||
                        a.any((s) => s.length > 60)) {
                      return 'Use unique aliases, one per portion (up to ${length(chapter).clamp(1, 30)}).';
                    }
                    return null;
                  },
                ),
                if (old != null)
                  Text(
                    t(
                      'Saving starts a new goal and clears the previous milestones.',
                      'አዲስ ግብ የቀድሞውን ምልክቶች ያጠፋል።',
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
                if (form.currentState!.validate()) {
                  Navigator.pop(ctx, ['$chapter', ...people()]);
                }
              },
              child: Text(t('Save', 'አስቀምጥ')),
            ),
          ],
        ),
      ),
    );
    if (value == null || !mounted) return;
    await widget.prefs.remove(progress);
    await widget.prefs.setStringList(key, value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.prefs.getStringList(key);
    final done = (widget.prefs.getStringList(progress) ?? []).toSet();
    final n = goal == null ? 0 : int.parse(goal.first);
    final size = length(n);
    final portions = goal == null
        ? <List<int>>[]
        : redistribute(List.generate(size, (i) => i + 1), goal.length - 1);
    String label(int i) {
      final part = portions[i];
      return '${goal![i + 1]} · ${n == 0 ? t("Pages", "ገጾች") : t("Verses", "አንቀጾች")} ${part.first}–${part.last}';
    }

    int read(int i) => portions[i].where((v) => done.contains('$v')).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.groups),
              label: Text(t('Assign portions', 'ንባብ ክፈል')),
              onPressed: () => configure(goal),
            ),

            for (final send in [if (goal != null) true, false])
              TextButton.icon(
                icon: Icon(send ? Icons.lock_outline : Icons.input),
                label: Text(
                  send
                      ? t('Share encrypted progress', 'የተመሰጠረ ሂደት አጋራ')
                      : t('Receive progress', 'ሂደት ተቀበል'),
                ),
                onPressed: () async {
                  await exchangeCircle(
                    context,
                    widget.prefs,
                    widget.group,
                    length,
                    name,
                    send,
                  );
                  if (mounted) setState(() {});
                },
              ),
          ],
        ),
        if (goal != null) ...[
          Text(
            '${name(n)} · ${done.length} / $size',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          LinearProgressIndicator(value: (done.length / size).clamp(0, 1)),
          Text(
            '${[.25, .50, .75, 1].where((n) => done.length >= size * n).length} / 4 · ${t("Milestones", "ደረጃዎች")}',
          ),
          for (int i = 0; i < portions.length; i++)
            if (portions[i].isNotEmpty)
              CheckboxListTile(
                value: read(i) == portions[i].length,
                title: Text(label(i)),
                subtitle: Text('${read(i)} / ${portions[i].length}'),
                onChanged: (v) async {
                  final ids = portions[i].map((x) => '$x');
                  if (v == true) {
                    done.addAll(ids);
                  } else {
                    done.removeAll(ids);
                  }
                  await widget.prefs.setStringList(progress, done.toList());
                  if (mounted) setState(() {});
                },
              ),
          OutlinedButton.icon(
            icon: const Icon(Icons.share),
            label: Text(t('Share progress', 'ሂደት አጋራ')),
            onPressed: () => shareText(
              context,
              [
                'Baraka · ${name(n)} · ${done.length} / $size',
                for (int i = 0; i < portions.length; i++)
                  if (portions[i].isNotEmpty)
                    '${read(i) == portions[i].length ? "✓" : "○"} ${label(i)}',
              ].join('\n'),
            ),
          ),
        ],
      ],
    );
  }
}
