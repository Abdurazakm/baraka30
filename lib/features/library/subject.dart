import 'package:flutter/material.dart';

import '../../screens/seerah.dart';
import '../../services/interface_text.dart';
import 'book.dart';
import 'catalog.dart';
import 'files.dart';
import 'history.dart';
import 'hub.dart';
import 'reader.dart';
import 'record.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

/// One topic, question, prophet or Companion. It offers what has really been
/// published in the chosen language and says so when nothing has.
class SubjectScreen extends StatefulWidget {
  const SubjectScreen({
    super.key,
    required this.shelf,
    required this.files,
    required this.area,
    required this.subject,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryArea area;
  final String subject;

  @override
  State<SubjectScreen> createState() => _SubjectScreenState();
}

class _SubjectScreenState extends State<SubjectScreen> {
  LibraryLevel? level;

  LibraryShelf get shelf => widget.shelf;
  LibraryFiles get files => widget.files;
  LibraryCatalog get catalog => files.catalog;
  LibraryArea get area => widget.area;
  String get subject => widget.subject;
  LibrarySubject? get entry =>
      areaSubjects(area).where((s) => s.id == subject).firstOrNull;
  bool get question => essentialQuestions.contains(entry);
  bool get lesson => area == LibraryArea.essentials;
  bool get seerah => area == LibraryArea.prophets && subject == 'muhammad';

  String t(String text, [List<Object?> values = const []]) =>
      interfaceText(context, text, values);

  void read(LibraryEdition edition, {String? chapter}) => openLibraryPage<void>(
    context,
    LibraryReader(
      shelf: shelf,
      files: files,
      edition: edition,
      subject: subject,
      chapter: chapter,
    ),
  );

  Widget header() {
    final text = Theme.of(context).textTheme;
    final arabic = subjectArabic(catalog, area, subject);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (arabic != null && !question)
          Text(
            arabic,
            textDirection: TextDirection.rtl,
            style: text.headlineMedium?.copyWith(
              fontFamily: 'Amiri',
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        Semantics(
          header: true,
          child: Text(
            subjectName(context, catalog, area, subject),
            style: text.headlineSmall,
          ),
        ),
        if (area == LibraryArea.prophets && !seerah)
          Text(
            prophetHonorific,
            textDirection: TextDirection.rtl,
            style: text.titleMedium?.copyWith(fontFamily: 'Amiri'),
          ),
        if (entry?.detail case final detail?) Text(t(detail)),
      ],
    );
  }

  /// The existing daily series and the book library stay separate choices.
  List<Widget> seerahChoices() => [
    const SizedBox(height: 14),
    Card(
      child: ListTile(
        key: const ValueKey('daily-stories'),
        leading: const Icon(Icons.history_edu),
        title: Text(t('Daily Stories')),
        subtitle: Text(t('Continue the Seerah series already in Baraka.')),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openLibraryPage<void>(context, const Seerah()),
      ),
    ),
    Card(
      child: ListTile(
        key: const ValueKey('seerah-library'),
        leading: Icon(LibraryArea.seerah.icon),
        title: Text(t(LibraryArea.seerah.label)),
        subtitle: Text(t(LibraryArea.seerah.detail)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openLibraryArea(context, LibraryArea.seerah),
      ),
    ),
  ];

  List<Widget> relatedTopics() => [
    const LibraryHeading('Related topics'),
    for (final id in entry!.related)
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: const Icon(Icons.topic_outlined),
        title: Text(t(essentialTopic(id).title)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openLibraryPage<void>(
          context,
          SubjectScreen(shelf: shelf, files: files, area: area, subject: id),
        ),
      ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Text(
        t('For a ruling on your own situation, ask a qualified scholar.'),
      ),
    ),
  ];

  List<Widget> available(
    LibraryEdition edition,
    List<LibraryEdition> options,
    String language,
  ) {
    LibraryRecord record;
    try {
      record = shelf.record(edition.id);
    } on Exception {
      record = const LibraryRecord();
    }
    final chapters = edition.about(subject).toList();
    final started = record.latest(chapters.map((c) => c.id)) != null;
    final done = chapters.where((c) => record.done.containsKey(c.id)).length;
    final biography = !lesson && area != LibraryArea.seerah;
    final detailed = options.any((e) => e.format == LibraryFormat.detailed);
    final levels = {for (final c in chapters) ?c.level};
    final parts = edition.uses.contains(LibraryUse.chapters);
    return [
      if (biography && !detailed)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(
            key: const ValueKey('format-notice'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(
                    options.any((e) => e.format == LibraryFormat.short)
                        ? 'Only a short biography is available in {v0}. There is no detailed biography in this language yet.'
                        : 'Only selected stories are available in {v0}. They do not cover a whole life.',
                    [contentLanguage(language)],
                  ),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      RadioGroup<String>(
        groupValue: edition.id,
        onChanged: (id) => keepChange(
          context,
          () => shelf.choose(
            options.firstWhere((e) => e.id == id),
            subject: subject,
          ),
        ),
        child: Column(
          children: [
            for (final e in options)
              Card(
                child: ListTile(
                  key: ValueKey('edition-${e.id}'),
                  leading: options.length > 1
                      ? Radio<String>(value: e.id)
                      : const Icon(Icons.menu_book_outlined),
                  title: BookText(e.title, e.language),
                  subtitle: Text(editionDetail(context, e, subject: subject)),
                  trailing: IconButton(
                    tooltip: t(
                      lesson ? 'About this lesson' : 'About this book',
                    ),
                    icon: const Icon(Icons.info_outline),
                    onPressed: () => aboutEdition(context, e),
                  ),
                  onTap: options.length > 1
                      ? () => keepChange(
                          context,
                          () => shelf.choose(e, subject: subject),
                        )
                      : () => read(e),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      FilledButton.icon(
        key: const ValueKey('read'),
        icon: const Icon(Icons.play_arrow_rounded),
        label: Text(
          t(
            started
                ? (lesson ? 'Continue learning' : 'Continue reading')
                : (lesson ? 'Start learning' : 'Start reading'),
          ),
        ),
        onPressed: () => read(edition),
      ),
      const SizedBox(height: 10),
      MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: progressOf(edition),
              semanticsLabel: t('Progress'),
            ),
            const SizedBox(height: 4),
            Text(
              t(
                lesson
                    ? '{v0} of {v1} lessons completed'
                    : '{v0} of {v1} chapters finished',
                [done, chapters.length],
              ),
            ),
          ],
        ),
      ),
      if (levels.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(t('All levels')),
                selected: level == null,
                onSelected: (_) => setState(() => level = null),
              ),
              for (final l in LibraryLevel.values)
                if (levels.contains(l))
                  ChoiceChip(
                    label: Text(t(l.label)),
                    selected: level == l,
                    onSelected: (_) => setState(() => level = l),
                  ),
            ],
          ),
        ),
      LibraryHeading(
        question
            ? 'Answer'
            : lesson
            ? 'Lessons'
            : 'Chapters',
      ),
      for (final c in chapters)
        if (level == null || c.level == level)
          ListTile(
            key: ValueKey('chapter-${c.id}'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(
              record.done.containsKey(c.id)
                  ? Icons.check_circle
                  : Icons.circle_outlined,
              semanticLabel: record.done.containsKey(c.id)
                  ? t('Finished')
                  : null,
            ),
            title: BookText(c.title, edition.language),
            subtitle: Text(
              [
                if (c.level case final l?) t(l.label),
                t('About {v0}', [interfaceDuration(context, c.minutes * 60)]),
              ].join(' · '),
            ),
            onTap: () => read(edition, chapter: c.id),
          ),
      const LibraryHeading('Downloads'),
      if (parts)
        PackTile(
          files: files,
          pack: LibraryPack.reading('${edition.id}/about/$subject', chapters),
          title: subjectName(context, catalog, area, subject),
        ),
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: const Icon(Icons.library_books_outlined),
        title: Text(t(lesson ? 'All lessons' : 'Open the whole book')),
        subtitle: BookText(edition.title, edition.language),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openLibraryPage<void>(
          context,
          BookScreen(shelf: shelf, files: files, edition: edition),
        ),
      ),
    ];
  }

  double progressOf(LibraryEdition edition) {
    try {
      return shelf.progress(edition, subject: subject);
    } on Exception {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      final language = shelf.language(area, interfaceCode(context));
      final options = catalog.choices(area, language, subject: subject);
      final edition = shelf.preferred(
        catalog,
        area,
        language,
        subject: subject,
      );
      final records = [
        for (final r in catalog.history)
          if (r.area == area &&
              (r.subjects.contains(subject) ||
                  r.from == subject ||
                  r.to == subject))
            r,
      ];
      return Scaffold(
        appBar: AppBar(title: Text(t(area.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              header(),
              if (seerah) ...seerahChoices(),
              LibraryLanguages(shelf: shelf, catalog: catalog, area: area),
              if (edition != null)
                ...available(edition, options, language)
              else if (!seerah) ...[
                const SizedBox(height: 14),
                AvailabilityNote(
                  language: language,
                  others: [
                    for (final code in catalog.languages(area, subject))
                      if (code != language) code,
                  ],
                  onLanguage: (code) =>
                      keepChange(context, () => shelf.setLanguage(area, code)),
                ),
              ],
              if (question) ...relatedTopics(),
              for (final link in catalog.linksFor(area, subject, language))
                ExternalSource(link),
              if (records.isNotEmpty)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: const Icon(Icons.timeline),
                  title: Text(t('Timeline, family and places')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => openLibraryPage<void>(
                    context,
                    HistoryScreen(
                      shelf: shelf,
                      files: files,
                      area: area,
                      subject: subject,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
