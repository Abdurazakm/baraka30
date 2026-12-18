import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:baraka30/services/content_store.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import 'hadith_library.dart';
import 'study_screen.dart';

class Reflections extends StatefulWidget {
  final SharedPreferences prefs;
  final String date;
  final String? initialVerse;
  const Reflections(this.prefs, this.date, {super.key, this.initialVerse});
  @override
  State<Reflections> createState() => _ReflectionsState();
}

class _ReflectionsState extends State<Reflections> {
  @override
  void initState() {
    super.initState();
    if (widget.initialVerse != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) edit();
      });
    }
  }

  String q = '';
  String t(String en, String am) => words(context, en, am);
  Future<void> edit([String? id]) async {
    final values = id == null
        ? [widget.date, '', '', widget.initialVerse ?? '', '']
        : widget.prefs.getStringList(id)!;
    final key = id ?? 'reflection.${DateTime.now().microsecondsSinceEpoch}';
    final form = GlobalKey<FormState>();
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          scrollable: true,
          title: Text(values.first),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: values[1],
                  maxLength: 8000,
                  minLines: 4,
                  maxLines: 10,
                  decoration: InputDecoration(
                    labelText: t('Reflection', 'ሀሳብ'),
                  ),
                  onChanged: (v) => values[1] = v.trim(),
                  validator: (v) => v!.trim().isEmpty
                      ? t('Write a reflection', 'ሀሳብ ይጻፉ')
                      : null,
                ),
                TextFormField(
                  initialValue: values[2],
                  maxLength: 160,
                  decoration: InputDecoration(
                    labelText: t('Tags', 'መለያዎች'),
                    hintText: interfaceText(context, "#gratitude #family"),
                  ),
                  onChanged: (v) => values[2] = v.trim(),
                ),
                TextFormField(
                  initialValue: values[3],
                  decoration: InputDecoration(
                    labelText: t('Quran verse', 'የቁርአን አንቀጽ'),
                    hintText: '2:255',
                  ),
                  onChanged: (v) => values[3] = v.trim(),
                  validator: (_) {
                    if (values[3].isEmpty) return null;
                    final parts = values[3].split(':');
                    if (parts.length == 2 &&
                        Quran.getQuranVerses()[int.tryParse(parts.first)]
                                ?.containsKey(int.tryParse(parts.last)) ==
                            true) {
                      values[3] =
                          '${int.parse(parts.first)}:${int.parse(parts.last)}';
                      return null;
                    }
                    return t(
                      'Use a valid verse, e.g. 2:255',
                      'ትክክለኛ አንቀጽ ያስገቡ',
                    );
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    values[4].isEmpty
                        ? t('Link a Hadith', 'ሐዲስ አገናኝ')
                        : hadithName(values[4]),
                  ),
                  trailing: values[4].isEmpty
                      ? const Icon(Icons.link)
                      : IconButton(
                          icon: const Icon(Icons.link_off),
                          onPressed: () => refresh(() => values[4] = ''),
                        ),
                  onTap: () async {
                    final ref = await Navigator.push<String>(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) => const HadithLibrary(select: true),
                      ),
                    );
                    if (ref != null && ctx.mounted) {
                      refresh(() => values[4] = ref);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'ሰርዝ')),
            ),
            SaveButton(
              label: t('Save', 'አስቀምጥ'),
              validate: () => form.currentState!.validate(),
              save: () => widget.prefs.setStringList(key, List.of(values)),
            ),
          ],
        ),
      ),
    );
    if (save == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final items = <String>[];
    var unreadable = false;
    for (final key in p.getKeys().where((k) => k.startsWith('reflection.'))) {
      final row = p.get(key);
      if (row is! List<String> ||
          row.length < 5 ||
          (row[4].isNotEmpty &&
              !RegExp(r'^[0-3]:[1-9]\d{0,3}$').hasMatch(row[4]))) {
        unreadable = true;
        continue;
      }
      if (searchForm(row.join(' ')).contains(searchForm(q))) items.add(key);
    }
    items.sort((a, b) => b.compareTo(a));
    return Scaffold(
      appBar: AppBar(title: Text(t('Reflections', 'ሀሳቦች'))),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      labelText: t(
                        'Search notes, tags or dates',
                        'ማስታወሻ፣ መለያ ወይም ቀን ፈልግ',
                      ),
                    ),
                    onChanged: (v) => setState(() => q = v),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    icon: const Icon(Icons.add),
                    onPressed: () => edit(),
                    label: Text('${t("Write", "ጻፍ")} · ${widget.date}'),
                  ),
                  if (unreadable)
                    Text(
                      t(
                        'Some entries could not be read. The original records have been kept.',
                        'አንዳንድ መዝገቦችን ማንበብ አልተቻለም። ዋናዎቹ መዝገቦች ተጠብቀዋል።',
                      ),
                    ),
                  if (items.isEmpty && !unreadable)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(t('No reflections found', 'ሀሳብ አልተገኘም')),
                    ),
                ],
              );
            }
            final id = items[i - 1], v = p.getStringList(id)!;
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${v[0]} · ${v[2]}',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    SelectableText(v[1]),
                    Wrap(
                      children: [
                        if (v[3].isNotEmpty)
                          TextButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    StudyScreen(initialReference: v[3]),
                              ),
                            ),
                            child: Text(
                              interfaceText(context, "Quran {v0}", [v[3]]),
                            ),
                          ),
                        if (v[4].isNotEmpty)
                          TextButton(
                            onPressed: () async {
                              final ref = v[4].split(':'),
                                  b = int.parse(ref.first);
                              try {
                                final data = jsonDecode(
                                  await ContentStore.text(
                                    'assets/data/${hadithFiles[b]}.json',
                                  ),
                                );
                                final row = data[1][int.parse(ref.last) - 1];
                                if (context.mounted) {
                                  await openHadith(
                                    context,
                                    HadithRecord(
                                      b,
                                      row,
                                      data[0][row[1].toString()],
                                    ),
                                    p,
                                  );
                                }
                              } on Exception {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Connect to download this Hadith, then try again.',
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                            child: Text(hadithName(v[4])),
                          ),
                        IconButton(
                          tooltip: t('Edit', 'አርትዕ'),
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => edit(id),
                        ),
                        IconButton(
                          tooltip: t('Remove', 'አጥፋ'),
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: Text(
                                  t('Delete reflection?', 'ሀሳቡ ይጥፋ?'),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: Text(t('Cancel', 'ሰርዝ')),
                                  ),
                                  SaveButton(
                                    label: t('Remove', 'አጥፋ'),
                                    save: () => p.remove(id),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              if (mounted) setState(() {});
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
