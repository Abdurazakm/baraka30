import 'package:flutter/material.dart';

import '../../services/interface_text.dart';
import 'book.dart';
import 'catalog.dart';
import 'files.dart';
import 'hub.dart';
import 'people.dart' show openSubject;
import 'reader.dart';
import 'record.dart';
import 'reminders.dart';
import 'search.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

const _area = LibraryArea.essentials;

/// Five ways into one set of lessons. No lesson requires another first.
class EssentialsScreen extends StatelessWidget {
  const EssentialsScreen({super.key, required this.shelf, required this.files});
  final LibraryShelf shelf;
  final LibraryFiles files;

  static const _details = {
    EssentialsSection.start: 'Follow the path or open any topic directly.',
    EssentialsSection.worship: 'Purification, prayer, fasting, Zakat and Hajj.',
    EssentialsSection.daily: 'Manners, family life and seasonal guidance.',
    EssentialsSection.questions: 'Find an answer for a situation.',
    EssentialsSection.mine: 'Your lessons, bookmarks, downloads and reminders.',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final catalog = files.catalog;
      final language = shelf.language(_area, interfaceCode(context));
      return Scaffold(
        appBar: AppBar(title: Text(t(_area.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files, area: _area),
              Card(
                child: ListTile(
                  key: const ValueKey('essentials-search'),
                  leading: const Icon(Icons.search),
                  title: Text(t('Search lessons and questions')),
                  onTap: () => openLibraryPage<void>(
                    context,
                    EssentialsSearch(shelf: shelf, files: files),
                  ),
                ),
              ),
              LibraryLanguages(shelf: shelf, catalog: catalog, area: _area),
              if (catalog.choices(_area, language).isEmpty)
                AvailabilityNote(
                  language: language,
                  others: [
                    for (final code in catalog.languages(_area))
                      if (code != language) code,
                  ],
                  onLanguage: (code) =>
                      keepChange(context, () => shelf.setLanguage(_area, code)),
                ),
              for (final section in EssentialsSection.values)
                Card(
                  child: ListTile(
                    key: ValueKey('section-${section.name}'),
                    leading: Icon(section.icon),
                    title: Text(t(section.label)),
                    subtitle: Text(t(_details[section]!)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openLibraryPage<void>(
                      context,
                      section == EssentialsSection.mine
                          ? MyLearning(shelf: shelf, files: files)
                          : EssentialsList(
                              shelf: shelf,
                              files: files,
                              section: section,
                            ),
                    ),
                  ),
                ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(LibraryArea.sahaba.icon),
                title: Text(t(LibraryArea.sahaba.label)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openLibraryPage<void>(
                  context,
                  libraryArea(LibraryArea.sahaba, shelf, files),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class EssentialsList extends StatelessWidget {
  const EssentialsList({
    super.key,
    required this.shelf,
    required this.files,
    required this.section,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final EssentialsSection section;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final path = section == EssentialsSection.start;
      return Scaffold(
        appBar: AppBar(title: Text(t(section.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (path)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    t('A suggested order. You can open any topic first.'),
                  ),
                ),
              for (final (i, s) in section.subjects.indexed)
                SubjectTile(
                  shelf: shelf,
                  files: files,
                  subject: s,
                  number: path ? i + 1 : null,
                ),
            ],
          ),
        ),
      );
    },
  );
}

class SubjectTile extends StatelessWidget {
  const SubjectTile({
    super.key,
    required this.shelf,
    required this.files,
    required this.subject,
    this.number,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibrarySubject subject;
  final int? number;

  @override
  Widget build(BuildContext context) {
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final question = essentialQuestions.contains(subject);
    final edition = shelf.preferred(
      files.catalog,
      _area,
      shelf.language(_area, interfaceCode(context)),
      subject: subject.id,
    );
    final lessons =
        edition?.about(subject.id).toList() ?? const <LibraryChapter>[];
    LibraryRecord record;
    try {
      record = edition == null
          ? const LibraryRecord()
          : shelf.record(edition.id);
    } on Exception {
      record = const LibraryRecord();
    }
    final done = lessons.where((c) => record.done.containsKey(c.id)).length;
    final detail = [
      if (subject.detail case final text?) t(text),
      if (question && edition == null) t('A reviewed answer is not ready yet.'),
      if (!question && lessons.isNotEmpty)
        t('{v0} of {v1} lessons completed', [done, lessons.length]),
    ].join('\n');
    return Card(
      child: ListTile(
        key: ValueKey('subject-${subject.id}'),
        leading: number == null
            ? Icon(question ? Icons.help_outline : Icons.topic_outlined)
            : CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: lessons.isNotEmpty && done == lessons.length
                    ? const Icon(Icons.check)
                    : Text(
                        '$number',
                        style: TextStyle(
                          color: Theme.of(
                            context,
                          ).colorScheme.onPrimaryContainer,
                        ),
                      ),
              ),
        title: Text(t(subject.title)),
        subtitle: detail.isEmpty ? null : Text(detail),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => openSubject(context, shelf, files, _area, subject.id),
      ),
    );
  }
}

/// Search in everyday language. An unanswered question leads to topics for
/// browsing. Baraka never composes an answer.
class EssentialsSearch extends StatefulWidget {
  const EssentialsSearch({super.key, required this.shelf, required this.files});
  final LibraryShelf shelf;
  final LibraryFiles files;
  @override
  State<EssentialsSearch> createState() => _EssentialsSearchState();
}

class _EssentialsSearchState extends State<EssentialsSearch> {
  String query = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final shelf = widget.shelf, files = widget.files;
      final interface = interfaceLanguage(context);
      final language = shelf.language(_area, interfaceCode(context));
      final asked = query.trim().length >= 2;
      final questions = asked
          ? findSubjects(essentialQuestions, query, interface, least: .6)
          : essentialQuestions;
      final lessons = asked
          ? findChapters(files.catalog, _area, language, query, interface)
          : const <(LibraryEdition, LibraryChapter)>[];
      final matches = asked
          ? findSubjects(essentialTopics, query, interface)
          : const <LibrarySubject>[];
      final answered =
          lessons.isNotEmpty ||
          questions.any(
            (q) => files.catalog
                .choices(_area, language, subject: q.id)
                .isNotEmpty,
          );
      final topics = {
        ...matches,
        if (asked)
          for (final q in questions)
            for (final id in q.related) essentialTopic(id),
      };
      return Scaffold(
        appBar: AppBar(title: Text(t('Search lessons and questions'))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                key: const ValueKey('essentials-query'),
                autofocus: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t('Describe the situation or name a topic'),
                ),
                onChanged: (value) => setState(() => query = value),
              ),
              if (asked && !answered)
                Padding(
                  key: const ValueKey('no-answer'),
                  padding: const EdgeInsets.only(top: 14),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      t(
                        'No reviewed answer matches yet. These topics may help you find the right lesson. For a ruling on your own situation, ask a qualified scholar.',
                      ),
                    ),
                  ),
                ),
              if (lessons.isNotEmpty) ...[
                const LibraryHeading('Lessons'),
                for (final (edition, chapter) in lessons.take(20))
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(Icons.school_outlined),
                    title: Text(chapter.title),
                    subtitle: Text(edition.title),
                    onTap: () => openLibraryPage<void>(
                      context,
                      LibraryReader(
                        shelf: shelf,
                        files: files,
                        edition: edition,
                        chapter: chapter.id,
                      ),
                    ),
                  ),
              ],
              if (questions.isNotEmpty) ...[
                const LibraryHeading('Questions'),
                for (final q in questions)
                  SubjectTile(shelf: shelf, files: files, subject: q),
              ],
              if (asked) ...[
                const LibraryHeading('Topics'),
                for (final s in topics.isEmpty ? essentialTopics : topics)
                  SubjectTile(shelf: shelf, files: files, subject: s),
              ],
            ],
          ),
        ),
      );
    },
  );
}

class MyLearning extends StatelessWidget {
  const MyLearning({super.key, required this.shelf, required this.files});
  final LibraryShelf shelf;
  final LibraryFiles files;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      String t(String text, [List<Object?> v = const []]) =>
          interfaceText(context, text, v);
      final started = [
        for (final e in files.catalog.inArea(_area))
          if (_record(e) case final record
              when record.places.isNotEmpty || record.done.isNotEmpty)
            (e, record),
      ];
      return Scaffold(
        appBar: AppBar(title: Text(t(EssentialsSection.mine.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files, area: _area),
              if (started.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(t('Lessons you open will appear here.')),
                ),
              for (final (edition, record) in started)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: Text(edition.title),
                    subtitle: Text(
                      t('{v0} of {v1} lessons completed', [
                        edition.chapters
                            .where((c) => record.done.containsKey(c.id))
                            .length,
                        edition.chapters.length,
                      ]),
                    ),
                    trailing: IconButton(
                      tooltip: t('Bookmarks and notes'),
                      icon: const Icon(Icons.bookmark_outline),
                      onPressed: () =>
                          openBook(context, edition, BookTab.marks),
                    ),
                    onTap: () => openBook(context, edition, BookTab.contents),
                  ),
                ),
              if (files.catalog.inArea(_area).isNotEmpty) ...[
                const LibraryHeading('Downloads'),
                for (final e in files.catalog.inArea(_area))
                  PackTile(
                    files: files,
                    pack: LibraryPack.reading(e.id, e.chapters),
                    title: '${e.title} · ${contentLanguage(e.language)}',
                  ),
              ],
              LibraryReminderTile(shelf: shelf, files: files, area: _area),
            ],
          ),
        ),
      );
    },
  );

  LibraryRecord _record(LibraryEdition edition) {
    try {
      return shelf.record(edition.id);
    } on Exception {
      return const LibraryRecord();
    }
  }

  void openBook(BuildContext context, LibraryEdition edition, BookTab tab) =>
      openLibraryPage<void>(
        context,
        BookScreen(shelf: shelf, files: files, edition: edition, tab: tab),
      );
}
