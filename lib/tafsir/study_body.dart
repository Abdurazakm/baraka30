import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../screens/azkar_screen.dart' show words;
import '../screens/word_study.dart' show LessonWords;
import '../services/quran_finder.dart';

import 'controller.dart';
import 'repository.dart';
import 'edition_controls.dart';
import 'learning.dart';
import 'models.dart';
import 'navigation.dart';
import 'reading_widgets.dart';

class StudyBody extends StatefulWidget {
  const StudyBody({
    super.key,
    required this.study,
    required this.section,
    required this.size,
    required this.scroll,
    required this.leading,
    required this.trailing,
    required this.meaning,
    required this.open,
    required this.select,
    required this.tools,
    required this.deep,
    required this.highlighted,
  });
  final StudyController study;
  final StudySection section;
  final double size;
  final ScrollController scroll;
  final List<Widget> leading, trailing;
  final String? Function(Ayah) meaning;
  final ValueChanged<Ayah> open;
  final ValueChanged<StudySection> select;
  final VoidCallback tools;
  final bool highlighted, deep;
  @override
  State<StudyBody> createState() => _StudyBodyState();
}

class _StudyBodyState extends State<StudyBody> {
  StudyController get study => widget.study;
  Ayah get a => study.ayah;
  String get ref => '${a.surah}:${a.verse}';
  double get size => widget.size;
  String t(String en, String am) => words(context, en, am);
  String? comparison;
  String? topic;
  Edition? current;
  Future<Reading?>? pending;
  late Future<LessonWords> glossary = LessonWords.load(ref, DateTime.now());

  Edition? get companion {
    final work = switch (widget.section) {
      StudySection.meaning => 'Al-Mukhtasar',
      StudySection.revelation => 'Al-Wahidi · Asbab al-Nuzul',
      StudySection.scholars =>
        comparison ?? (study.work == 'Al-Qurtubi' ? 'Al-Tabari' : 'Al-Qurtubi'),
      StudySection.lessons => "Tadabbur wa ‘Amal",
      _ => null,
    };
    if (work == null) return null;
    final choices = [
      ...study.catalog.where((e) => e.work == work),
      if (study.catalog.isEmpty && !study.loading)
        ...Edition.core.where((e) => e.work == work),
    ];
    for (final language in {study.preferred, 'english', 'arabic'}) {
      final edition = choices.where((e) => e.language == language).firstOrNull;
      if (edition != null) return edition;
    }
    return choices.firstOrNull;
  }

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
    ),
  );
  Widget note(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.5),
    ),
  );
  Widget retry(VoidCallback action) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: TextButton.icon(
      onPressed: action,
      icon: const Icon(Icons.refresh),
      label: Text(t('Retry', 'እንደገና ሞክር')),
    ),
  );

  Future<Reading?> lookup(Edition edition) => study.catalog.isEmpty
      ? study.repository
            .savedReading(edition, a)
            .timeout(const Duration(seconds: 10))
      : study.entry(edition);

  List<Widget> auxiliary(AsyncSnapshot<Reading?> snapshot) {
    final edition = current;
    if (edition == null) {
      return [
        if (study.loading)
          const LinearProgressIndicator()
        else
          note(
            t(
              'No companion edition available for this section.',
              'ለዚህ ክፍል ተጨማሪ እትም አይገኝም።',
            ),
          ),
        if (study.failed) retry(() => study.load()),
      ];
    }
    if (snapshot.connectionState != ConnectionState.done) {
      return [const LinearProgressIndicator()];
    }
    if (snapshot.hasError) {
      return [
        note('${edition.title} · ${t("Unavailable", "አይገኝም")}'),
        retry(() => setState(() => pending = lookup(edition))),
      ];
    }
    final r = snapshot.data;
    if (r == null) {
      return [
        note(
          '${edition.title} · ${t("No entry for this ayah.", "ለዚህ አንቀጽ ማብራሪያ አይገኝም።")}',
        ),
      ];
    }
    return [
      SourcePill(sourceFor(r, a)),
      note(
        '${r.saved ? t("Saved offline", "ተቀምጧል") : t("Online only", "በበይነመረብ ብቻ")}${TafsirRepository.preview ? " · Preview, review pending" : ""}',
      ),
      if (r.range case (final first, final last) when first != last)
        note('Shared commentary · ${a.surah}:$first–$last'),
      ...readingBlocks(r, size),
    ];
  }

  List<Widget> scholars(AsyncSnapshot<Reading?> snapshot) {
    final choices = ['Al-Qurtubi', 'Al-Tabari', 'Al-Jalalayn'].where(
      (w) =>
          w != study.work &&
          (study.catalog.isEmpty || study.catalog.any((e) => e.work == w)),
    );
    return [
      ...editionControls(context, study),
      SourcePill('${study.work} · ${scholarFocus(context, study.work)}'),
      note(t('Baraka reading guide', 'የንባብ መመሪያ')),
      Prose(studyPrompt(study.work), size),
      if (study.selected case final reading?) ...[
        if (reading.topics.isNotEmpty) ...[
          heading(t('Find passages in this edition', 'በዚህ እትም ውስጥ ያግኙ')),
          SourcePill(sourceFor(reading, a)),
          note(
            t(
              'These passages contain the selected terms. Read the surrounding discussion before drawing a conclusion.',
              'ሙሉውን ማብራሪያ ከአውዱ ጋር ያንብቡ።',
            ),
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final item in reading.topics.entries)
                ChoiceChip(
                  label: Text('${item.key} · ${item.value.length}'),
                  selected: topic == item.key,
                  onSelected: (active) =>
                      setState(() => topic = active ? item.key : null),
                ),
            ],
          ),
          for (final paragraph in reading.topics[topic] ?? const <String>[])
            for (final block in studyParagraphs(paragraph))
              Prose(block, size, rtl: reading.edition.rtl),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => widget.select(StudySection.tafsir),
            icon: const Icon(Icons.menu_book_outlined),
            label: Text(t('Read full commentary', 'ሙሉ ተፍሲር ያንብቡ')),
          ),
        ),
      ],
      heading(t('Vocabulary & Arabic roots', 'ቃላትና ሥራቸው')),
      SourcePill('SadaqaWorks · Word by Word · $ref'),
      FutureBuilder(
        future: glossary,
        builder: (_, s) {
          if (s.hasError) {
            return retry(
              () => setState(
                () => glossary = LessonWords.load(ref, DateTime.now()),
              ),
            );
          }
          if (!s.hasData) return note(t('Opening word meanings…', 'በመክፈት ላይ…'));
          return ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              t('Arabic words & English meanings', 'ቃላትና የእንግሊዝኛ ትርጉም'),
            ),
            children: [
              for (final (arabic, english) in s.requireData.glosses)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    arabic,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'Uthmanic',
                      fontSize: size + 6,
                    ),
                  ),
                  subtitle: Text(english, style: TextStyle(fontSize: size)),
                ),
            ],
          );
        },
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: widget.tools,
        title: Text(t('Roots & grammar', 'ሥርና ሰዋስው')),
        subtitle: const Text('Quran.com · Quranic Arabic Corpus'),
        trailing: const Icon(Icons.chevron_right),
      ),
      heading(t('Classical views on this ayah', 'የሊቃውንት አስተያየት')),
      if (choices.isNotEmpty)
        Wrap(
          spacing: 6,
          children: [
            for (final work in choices)
              ChoiceChip(
                label: Text('$work · ${scholarFocus(context, work)}'),
                selected: current?.work == work,
                onSelected: (_) => setState(() => comparison = work),
              ),
          ],
        ),
      if (current?.work == 'Al-Qurtubi' || study.work == 'Al-Qurtubi')
        note(
          t(
            'For fiqh, look for the opinions cited by Al-Qurtubi and the evidence for each. A passage may contain no legal ruling or analogy (qiyas).',
            'ለፊቅህ የአልቁርጡቢን ማብራሪያ ያንብቡ።',
          ),
        ),
      ...auxiliary(snapshot),
    ];
  }

  Widget verseCard(Ayah target, String source) => Card(
    child: InkWell(
      onTap: () => widget.open(target),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${Quran.getSurah(target.surah).nameEnglish} · ${target.surah}:${target.verse}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            SourcePill(source),
            Text(
              arabicVerse((target.surah, target.verse)),
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Uthmanic',
                fontSize: size + 6,
                height: 1.8,
              ),
            ),
            if (widget.meaning(target) case final meaning?)
              Text(meaning, style: TextStyle(fontSize: size, height: 1.6)),
          ],
        ),
      ),
    ),
  );
  Widget apiReport(Report report, {required bool muslim}) {
    final ar = study.repository.original(report.number, muslim: muslim);
    final source = muslim
        ? 'Sahih Muslim · Book 56'
        : 'Sahih al-Bukhari · Book 65';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SourcePill('$source · Hadith #${report.number}'),
            if (ar != null) ...[
              for (final p in studyParagraphs(ar)) Prose(p, size, rtl: true),
              const Divider(),
            ] else
              note(t('Arabic unavailable in this edition', 'የአረብኛ ቅጂ አይገኝም።')),
            for (final p in studyParagraphs(report.text)) Prose(p, size),
          ],
        ),
      ),
    );
  }

  List<Widget> related() {
    final refs = relatedPassages(a, study.selected);
    return [
      SourcePill('Quran · $ref · ${study.work}'),
      note(
        t(
          'Compare the passages below. Numbered references detected in commentary can include editorial notes.',
          'በተፍሲሩ የተጠቀሱ አንቀጾችን ያነጻጽሩ።',
        ),
      ),
      if (refs.isEmpty && !study.loading)
        note(
          t(
            'No cross-reference indexed for this reading.',
            'የተጠቀሰ አንቀጽ አልተገኘም።',
          ),
        ),
      for (final MapEntry(key: target, value: source) in refs.entries)
        verseCard(target, source),
      TextButton.icon(
        onPressed: () => widget.select(StudySection.hadith),
        icon: const Icon(Icons.format_quote),
        label: Text(t('Arabic & English Hadith', 'ሐዲስ በአረብኛና በእንግሊዝኛ')),
      ),
      ...reports(),
    ];
  }

  List<Widget> reports() => [
    SourcePill('Sahih al-Bukhari & Muslim · $ref'),
    note(
      t(
        'Arabic and English where available. Some reports discuss the entire surah.',
        'የሐዲስ ምንጭ · በአረብኛና በእንግሊዝኛ። አንዳንድ ዘገባዎች ሙሉውን ሱራ ይመለከታሉ።',
      ),
    ),
    for (final report in study.additional) apiReport(report, muslim: true),
    if (study.muslimError) retry(study.loadMuslim),
    if (study.reportError) ...[
      note(t('Hadith collection unavailable', 'የሐዲስ ስብስብ አይገኝም')),
      retry(study.references),
    ] else if (study.matches == null)
      const LinearProgressIndicator()
    else if (study.matches!.isEmpty && study.additional.isEmpty)
      note(t('No indexed report for this verse.', 'ለዚህ አንቀጽ ሐዲስ አልተገኘም።'))
    else
      for (final report in study.matches!) apiReport(report, muslim: false),
  ];

  List<Widget> content(AsyncSnapshot<Reading?> snapshot) {
    switch (widget.section) {
      case StudySection.meaning:
        return [
          heading(t('Concise explanation', 'አጭር ማብራሪያ')),
          ...auxiliary(snapshot),
        ];
      case StudySection.revelation:
        return [
          heading(t('Circumstances of revelation', 'የወረደበት ሁኔታ')),
          heading(t('Classical accounts · Al-Wahidi', 'የአልዋሒዲ ዘገባዎች')),
          note(
            t(
              'This work may discuss a whole passage. Its individual reports have not been independently graded here.',
              'የእያንዳንዱ ዘገባ ተዓማኒነት እዚህ አልተገመገመም።',
            ),
          ),
          ...auxiliary(snapshot),
        ];
      case StudySection.tafsir:
        return [
          ...editionControls(context, study),
          if (study.selected case final r?) ...[
            SourcePill(sourceFor(r, a)),
            ...readingBlocks(r, size),
          ],
        ];
      case StudySection.scholars:
        return scholars(snapshot);
      case StudySection.hadith:
        return reports();
      case StudySection.related:
        return related();
      case StudySection.lessons:
        return [
          SourcePill(
            'Baraka · ${t("Personal reflection", "የግል ማስተንተኛ")} · $ref',
          ),
          Prose(
            reflection(a) ??
                t(
                  'Read $ref together with its surrounding verses. Choose one phrase to return to today. In your note, name one change it could make to your next prayer, conversation or decision.',
                  'አንቀጹን ከአካባቢው ጋር ያንብቡ። ዛሬ በተግባር የሚያውሉትን አንድ ነገር ይጻፉ።',
                ),
            size,
          ),
          heading(t('Reflection & action · Arabic', 'ማስተንተንና ተግባር')),
          note(
            t(
              'Tadabbur wa ‘Amal groups reflections, questions and actions by Quran page. Check the quoted words for the ayah each one addresses.',
              'ይህ ማብራሪያ የገጹን አንቀጾች በጋራ ያቀርባል።',
            ),
          ),
          ...auxiliary(snapshot),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final edition = widget.deep ? companion : null;
    if (current != edition) {
      current = edition;
      pending = edition == null ? null : lookup(edition);
    }
    final next = StudySection.values.elementAtOrNull(widget.section.index + 1);
    return FutureBuilder<Reading?>(
      future: pending,
      builder: (_, snapshot) {
        final body = widget.deep ? content(snapshot) : <Widget>[];
        final blocks = <Widget>[
          ...widget.leading,
          if (widget.highlighted) const Divider(thickness: 3),
          ...body,
          ...widget.trailing,
          if (widget.deep && next != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: OutlinedButton.icon(
                onPressed: () => widget.select(next),
                icon: Icon(next.icon),
                label: Text('${next.number}   ${next.title(context)}'),
              ),
            ),
        ];
        // Keep short entries and their source together for accessibility.
        // Long works are virtualized at paragraph boundaries.
        return ListView(
          controller: widget.scroll,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: body.length > 24
              ? blocks
              : [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: blocks,
                  ),
                ],
        );
      },
    );
  }
}
