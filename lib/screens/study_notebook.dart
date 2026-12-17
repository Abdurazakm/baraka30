import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quran_finder.dart';
import '../services/practice_schedule.dart';
import '../tafsir/navigation.dart';
import 'passage_screen.dart';
import 'azkar_screen.dart' show words;
import 'recall.dart';
import 'quran_search.dart';

/// The notebook is separate from the chapter reader and keeps the original
/// bookmarks, notes, highlights and practice dates.
class StudyNotebook extends StatefulWidget {
  const StudyNotebook({
    super.key,
    required this.prefs,
    required this.text,
    required this.practice,
  });
  final SharedPreferences prefs;
  final StudyText text;
  final bool practice;
  @override
  State<StudyNotebook> createState() => _StudyNotebookState();
}

class _StudyNotebookState extends State<StudyNotebook> {
  final revealed = <String>{};
  String t(String en, String am) => words(context, en, am);
  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final review = PracticeSchedule(p);
    final practice = widget.practice;
    final now = DateTime.now();
    final refs = practice
        ? review.ordered(
            (p.getStringList('review.queue') ?? [])
                .where((e) => studyReference(e) != null)
                .toSet(),
            now,
          )
        : <String>{
            ...?p.getStringList('study.saved'),
            ...?p.getStringList('quran_highlighted_verses'),
            for (final k in p.getKeys())
              if (k.startsWith('note.')) k.substring(5),
            for (final k in p.getKeys())
              if (k.startsWith(SectionMarks.prefix))
                k.substring(SectionMarks.prefix.length),
          }.where((k) => studyReference(k) != null).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          practice
              ? t('Practice', 'ልምምድ')
              : t('Saved & notes', 'የተቀመጡ እና ማስታወሻዎች'),
        ),
      ),
      body: SafeArea(
        child: refs.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Text(
                    practice
                        ? t(
                            'Tap an ayah to add it for practice.',
                            'ለልምምድ ለመጨመር አንቀጹን ይጫኑ።',
                          )
                        : t(
                            'Tap an ayah to save it or write a note.',
                            'ለማስቀመጥ ወይም ማስታወሻ ለመጻፍ አንቀጹን ይጫኑ።',
                          ),
                  ),
                ),
              )
            : ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: refs.length,
                separatorBuilder: (_, i) => const Divider(height: 32),
                itemBuilder: (ctx, i) {
                  final key = refs[i], v = studyReference(key)!;
                  final marks = SectionMarks(p, key);
                  final hidden = practice && !revealed.contains(key);
                  final due = review.due(key);
                  return Column(
                    key: ValueKey(key),
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${surahTitle(context, Quran.getSurah(v.$1))} · $key',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(context, v),
                      ),
                      if (hidden)
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => RecallScreen(
                                reference: key,
                                arabic: arabicVerse(v),
                              ),
                            ),
                          ),
                          child: Text(t('Practice from memory', 'በቃል ይለማመዱ')),
                        ),
                      if (!hidden) ...[
                        if (!practice && marks.marks.isNotEmpty)
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final section in StudySection.values)
                                if (marks.has(section) ||
                                    marks.has(section, highlight: true))
                                  ActionChip(
                                    avatar: Icon(
                                      marks.has(section)
                                          ? Icons.bookmark
                                          : Icons.border_color,
                                      size: 18,
                                    ),
                                    backgroundColor:
                                        marks.has(section, highlight: true)
                                        ? Theme.of(
                                            context,
                                          ).colorScheme.tertiaryContainer
                                        : null,
                                    label: Text(section.title(context)),
                                    onPressed: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => PassageScreen(
                                            surah: v.$1,
                                            ayah: v.$2,
                                            prefs: p,
                                            tafsir: true,
                                            language: widget.text.language,
                                            studyText: widget.text,
                                            initialSection: section,
                                          ),
                                        ),
                                      );
                                      if (mounted) setState(() {});
                                    },
                                  ),
                            ],
                          ),
                        Text(
                          arabicVerse(v),
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontFamily: 'Uthmanic',
                            fontSize: 25,
                            height: 1.85,
                          ),
                        ),
                        if (widget.text.meaning(v) case final text?)
                          Text(
                            text,
                            style: const TextStyle(height: 1.6, fontSize: 17),
                            textDirection: rtlMeaning(widget.text.language)
                                ? TextDirection.rtl
                                : TextDirection.ltr,
                          ),
                        if (p.getString('note.$key') case final note?)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              note,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                      ],
                      if (practice) ...[
                        if (due != null)
                          Text(
                            due.compareTo(
                                      now.toIso8601String().substring(0, 10),
                                    ) <=
                                    0
                                ? t('Ready for review', 'ለክለሳ ዝግጁ')
                                : t(
                                    interfaceText(context, "Review on {v0}", [
                                      due,
                                    ]),
                                    'በ$due ይከልሱ',
                                  ),
                          ),
                        OutlinedButton(
                          onPressed: () => setState(() {
                            p.setString('reader.practiced', key);
                            if (!revealed.add(key)) revealed.remove(key);
                          }),
                          child: Text(
                            hidden
                                ? t('Reveal verse', 'አሳይ')
                                : t('Hide verse', 'ደብቅ'),
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final d in [
                              if (due != null) 0,
                              if (!hidden) ...[1, 3, 7],
                            ])
                              ActionChip(
                                label: Text(
                                  d == 0
                                      ? t('Clear date', 'ቀን አጥፋ')
                                      : d == 1
                                      ? t('Tomorrow', 'ነገ')
                                      : t(
                                          interfaceText(
                                            context,
                                            "In {v0} days",
                                            [d],
                                          ),
                                          'ከ$d ቀናት በኋላ',
                                        ),
                                ),
                                onPressed: () async {
                                  final ok = await review.schedule(
                                    key,
                                    DateTime.now(),
                                    d,
                                  );
                                  if (mounted && ok) {
                                    setState(() => revealed.remove(key));
                                  }
                                },
                              ),
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),
      ),
    );
  }
}
