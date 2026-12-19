import 'package:flutter/material.dart';

import '../../screens/quran_screen.dart';
import '../../services/interface_text.dart';
import 'catalog.dart';
import 'files.dart';
import 'history.dart';
import 'hub.dart';
import 'reminders.dart';
import 'search.dart';
import 'store.dart';
import 'subject.dart';
import 'subjects.dart';
import 'widgets.dart';

void openSubject(
  BuildContext context,
  LibraryShelf shelf,
  LibraryFiles files,
  LibraryArea area,
  String subject,
) => openLibraryPage<void>(
  context,
  SubjectScreen(shelf: shelf, files: files, area: area, subject: subject),
);

class _NameSearch extends StatelessWidget {
  const _NameSearch(this.onChanged);
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: TextField(
      key: const ValueKey('name-search'),
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.search),
        hintText: interfaceText(context, 'Search by name'),
      ),
      onChanged: onChanged,
    ),
  );
}

/// What can be read about one person in the chosen language. Nothing is shown
/// when there is no edition, so a gap is never disguised as a format.
String? accountDetail(
  BuildContext context,
  LibraryShelf shelf,
  LibraryCatalog catalog,
  LibraryArea area,
  String subject,
) {
  final edition = shelf.preferred(
    catalog,
    area,
    shelf.language(area, interfaceCode(context)),
    subject: subject,
  );
  if (edition == null) return null;
  var read = 0.0;
  try {
    read = shelf.progress(edition, subject: subject);
  } on Exception {
    read = 0;
  }
  return [
    interfaceText(context, edition.format.label),
    edition.author,
    if (read > 0) interfaceText(context, '{v0} read', [percent(read)]),
  ].join(' · ');
}

class ProphetsScreen extends StatefulWidget {
  const ProphetsScreen({super.key, required this.shelf, required this.files});
  final LibraryShelf shelf;
  final LibraryFiles files;
  @override
  State<ProphetsScreen> createState() => _ProphetsScreenState();
}

class _ProphetsScreenState extends State<ProphetsScreen> {
  static const area = LibraryArea.prophets;
  String query = '';

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final shelf = widget.shelf, files = widget.files;
      final catalog = files.catalog;
      final language = shelf.language(area, interfaceCode(context));
      final names = query.trim().isEmpty
          ? prophets
          : findSubjects(prophets, query, interfaceLanguage(context), least: 1);
      return Scaffold(
        appBar: AppBar(title: Text(t(area.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files, area: area),
              LibraryLanguages(shelf: shelf, catalog: catalog, area: area),
              if (catalog.choices(area, language).isEmpty)
                AvailabilityNote(
                  language: language,
                  others: [
                    for (final code in catalog.languages(area))
                      if (code != language) code,
                  ],
                  onLanguage: (code) =>
                      keepChange(context, () => shelf.setLanguage(area, code)),
                ),
              _NameSearch((value) => setState(() => query = value)),
              if (names.isEmpty) Text(t('No matches found.')),
              for (final p in names)
                ListTile(
                  key: ValueKey('prophet-${p.id}'),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: SizedBox(
                    width: 28,
                    child: Text(
                      '${prophets.indexOf(p) + 1}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                  title: Text(t(p.title)),
                  subtitle: switch (accountDetail(
                    context,
                    shelf,
                    catalog,
                    area,
                    p.id,
                  )) {
                    final detail? => Text(detail),
                    null => null,
                  },
                  trailing: Text(
                    p.arabic!,
                    textDirection: TextDirection.rtl,
                    style: Theme.of(
                      context,
                    ).textTheme.titleLarge?.copyWith(fontFamily: 'Amiri'),
                  ),
                  onTap: () => openSubject(context, shelf, files, area, p.id),
                ),
              const SizedBox(height: 12),
              Text(
                t(
                  'This order is for browsing. Some historical sequences are uncertain. The Quran also mentions messengers whose stories were not related.',
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  key: const ValueKey('quran-40-78'),
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: Text(t('Quran 40:78')),
                  onPressed: () => openLibraryPage<void>(
                    context,
                    const QuranScreen(citation: (40, 78, 78), fromBook: false),
                  ),
                ),
              ),
              if (catalog.history.any((r) => r.area == area))
                HistoryLink(shelf, files, area),
              LibraryReminderTile(shelf: shelf, files: files, area: area),
            ],
          ),
        ),
      );
    },
  );
}

/// The way in to reviewed dates, family links and places of one area.
class HistoryLink extends StatelessWidget {
  const HistoryLink(this.shelf, this.files, this.area, {super.key});
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryArea area;
  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
    leading: const Icon(Icons.timeline),
    title: Text(interfaceText(context, 'Timeline, family and places')),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => openLibraryPage<void>(
      context,
      HistoryScreen(shelf: shelf, files: files, area: area),
    ),
  );
}

/// Companions come only from reviewed records. Their names and collections
/// are never filled in from anywhere else.
class SahabaScreen extends StatefulWidget {
  const SahabaScreen({super.key, required this.shelf, required this.files});
  final LibraryShelf shelf;
  final LibraryFiles files;
  @override
  State<SahabaScreen> createState() => _SahabaScreenState();
}

class _SahabaScreenState extends State<SahabaScreen> {
  static const area = LibraryArea.sahaba;
  String query = '';
  CompanionGroup? group;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final shelf = widget.shelf, files = widget.files;
      final catalog = files.catalog;
      final language = shelf.language(area, interfaceCode(context));
      final found = query.trim().isEmpty
          ? catalog.people
          : findPeople(catalog.people, query);
      final people = [
        for (final p in found)
          if (group == null || p.collections.contains(group)) p,
      ];
      return Scaffold(
        appBar: AppBar(title: Text(t(area.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files, area: area),
              LibraryLanguages(shelf: shelf, catalog: catalog, area: area),
              if (catalog.choices(area, language).isEmpty)
                AvailabilityNote(
                  language: language,
                  others: [
                    for (final code in catalog.languages(area))
                      if (code != language) code,
                  ],
                  onLanguage: (code) =>
                      keepChange(context, () => shelf.setLanguage(area, code)),
                ),
              if (catalog.people.isNotEmpty)
                _NameSearch((value) => setState(() => query = value)),
              const LibraryHeading('Collections'),
              if (catalog.people.isEmpty)
                Text(
                  t('Each collection opens once its names have been reviewed.'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  for (final g in CompanionGroup.values)
                    FilterChip(
                      key: ValueKey('collection-${g.name}'),
                      label: Text(t(g.label)),
                      selected: group == g,
                      onSelected:
                          catalog.people.any((p) => p.collections.contains(g))
                          ? (on) => setState(() => group = on ? g : null)
                          : null,
                    ),
                ],
              ),
              if (catalog.people.isNotEmpty) ...[
                LibraryHeading(group?.label ?? 'All Companions'),
                if (people.isEmpty) Text(t('No matches found.')),
                if (group case final g? when query.trim().isEmpty)
                  if (LibraryPack.collection(
                        catalog,
                        area,
                        language,
                        g.name,
                        subjects: {for (final p in people) p.id},
                      )
                      case final pack when pack.files.isNotEmpty)
                    PackTile(
                      files: files,
                      pack: pack,
                      title: t('Complete collection'),
                      icon: Icons.library_books_outlined,
                    ),
                for (final p in people)
                  ListTile(
                    key: ValueKey('companion-${p.id}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    title: Text(subjectName(context, catalog, area, p.id)),
                    subtitle: switch (accountDetail(
                      context,
                      shelf,
                      catalog,
                      area,
                      p.id,
                    )) {
                      final detail? => Text(detail),
                      null => Text(t('Not available yet')),
                    },
                    trailing: Text(
                      p.names['ar']!,
                      textDirection: TextDirection.rtl,
                      style: Theme.of(
                        context,
                      ).textTheme.titleMedium?.copyWith(fontFamily: 'Amiri'),
                    ),
                    onTap: () => openSubject(context, shelf, files, area, p.id),
                  ),
              ],
              if (catalog.history.any((r) => r.area == area))
                HistoryLink(shelf, files, area),
              LibraryReminderTile(shelf: shelf, files: files, area: area),
            ],
          ),
        ),
      );
    },
  );
}
