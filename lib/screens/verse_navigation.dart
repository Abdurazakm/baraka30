import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';

typedef VerseTarget = ({int page, String? reference});

VerseTarget? exactVerse(String input) {
  final pair = input.trim().split(':');
  if (pair.length != 2) return null;
  final chapter = int.tryParse(pair.first.trim()),
      verse = int.tryParse(pair.last.trim());
  if (chapter == null ||
      verse == null ||
      chapter < 1 ||
      chapter > 114 ||
      verse < 1 ||
      verse > Quran.getSurah(chapter).verseCount) {
    return null;
  }
  return (
    page: Quran.getPageNumber(surahNumber: chapter, verseNumber: verse),
    reference: '$chapter:$verse',
  );
}

class VerseNavigation extends StatefulWidget {
  final int current;
  final SharedPreferences prefs;
  const VerseNavigation({
    super.key,
    required this.current,
    required this.prefs,
  });
  @override
  State<VerseNavigation> createState() => _NavigationState();
}

class _NavigationState extends State<VerseNavigation> {
  int mode = 0;
  String input = '';
  bool invalid = false;
  late final Future<List> divisions = rootBundle
      .loadString('assets/madani/divisions.json')
      .then((raw) => jsonDecode(raw) as List);
  void submit() {
    final page = int.tryParse(input.trim());
    final VerseTarget? target = mode == 1
        ? exactVerse(input)
        : page != null && page >= 1 && page <= 604
        ? (page: page, reference: null)
        : null;
    if (target == null) {
      setState(() => invalid = true);
      return;
    }
    Navigator.pop(context, target);
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final labels = [
      t('Page', 'ገጽ'),
      t('Verse', 'አንቀጽ'),
      t('Juz', 'ጁዝ'),
      t('Hizb', 'ሒዝብ'),
      t('Quarter', 'ሩብዕ'),
    ];
    final history = {
      'reader.listened': t('Last listened', 'መጨረሻ የተደመጠ'),
      'reader.studied': t('Last studied', 'መጨረሻ የተጠና'),
      'reader.practiced': t('Last practiced', 'መጨረሻ የተለማመዱት'),
    };
    return Scaffold(
      appBar: AppBar(title: Text(t('Go to', 'ወደ ገጽ ይሂዱ'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 6,
                children: [
                  for (var i = 0; i < labels.length; i++)
                    ChoiceChip(
                      label: Text(labels[i]),
                      selected: mode == i,
                      onSelected: (_) => setState(() {
                        mode = i;
                        invalid = false;
                        input = '';
                      }),
                    ),
                ],
              ),
            ),
            Expanded(
              child: mode < 2
                  ? ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        TextField(
                          key: ValueKey(mode),
                          keyboardType: mode == 0
                              ? TextInputType.number
                              : TextInputType.text,
                          onChanged: (value) => input = value,
                          onSubmitted: (_) => submit(),
                          textInputAction: TextInputAction.go,
                          decoration: InputDecoration(
                            labelText: mode == 0
                                ? t('Page 1–604', 'ገጽ 1–604')
                                : t('Surah:Ayah', 'ሱራ:አንቀጽ'),
                            hintText: mode == 0 ? '${widget.current}' : '2:255',
                            errorText: invalid
                                ? t(
                                    'Check the reference and try again',
                                    'ቁጥሩን ያረጋግጡ',
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: submit,
                          child: Text(t('Open', 'ክፈት')),
                        ),
                        const SizedBox(height: 16),
                        for (final entry in history.entries)
                          if (exactVerse(
                                widget.prefs.getString(entry.key) ?? '',
                              )
                              case final target?)
                            ListTile(
                              title: Text(entry.value),
                              subtitle: Text(target.reference!),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.pop(context, target),
                            ),
                      ],
                    )
                  : FutureBuilder<List>(
                      future: divisions,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return Center(
                            child: Text(t('Index unavailable', 'ማውጫ አይገኝም')),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final stride = mode == 2
                            ? 8
                            : mode == 3
                            ? 4
                            : 1;
                        return ListView.builder(
                          key: ValueKey(mode),
                          itemCount: 240 ~/ stride,
                          itemBuilder: (ctx, i) {
                            final row = snapshot.requireData[i * stride];
                            final target = exactVerse('${row[0]}:${row[1]}');
                            if (target == null || target.page != row[2]) {
                              return ListTile(
                                title: Text(t('Index mismatch', 'ማውጫው አይዛመድም')),
                              );
                            }
                            return ListTile(
                              title: Text('${labels[mode]} ${i + 1}'),
                              subtitle: Text(
                                '${Quran.getSurahName(row[0])} · ${target.reference}',
                              ),
                              trailing: Text('${labels[0]} ${target.page}'),
                              onTap: () => Navigator.pop(ctx, target),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
