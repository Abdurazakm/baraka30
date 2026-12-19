import 'package:flutter/material.dart';

import '../../services/interface_text.dart';
import 'book.dart';
import 'catalog.dart';
import 'essentials.dart';
import 'files.dart';
import 'people.dart';
import 'reader.dart';
import 'reminders.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

/// The same destination from Home, More, the streak, a reminder or a link.
Widget libraryArea(LibraryArea area, LibraryShelf shelf, LibraryFiles files) =>
    switch (area) {
      LibraryArea.essentials => EssentialsScreen(shelf: shelf, files: files),
      LibraryArea.prophets => ProphetsScreen(shelf: shelf, files: files),
      LibraryArea.sahaba => SahabaScreen(shelf: shelf, files: files),
      LibraryArea.seerah => SeerahLibraryScreen(shelf: shelf, files: files),
    };

Future<void> openLibraryArea(BuildContext context, LibraryArea area) =>
    openLibraryPage<void>(
      context,
      LibraryLoader(
        title: area.label,
        builder: (_, shelf, files) => libraryArea(area, shelf, files),
      ),
    );

/// Islamic Library. It brings the four reading areas together.
class LibraryHub extends StatelessWidget {
  const LibraryHub({super.key});

  @override
  Widget build(BuildContext context) => LibraryLoader(
    title: 'Islamic Library',
    builder: (context, shelf, files) {
      String t(String text) => interfaceText(context, text);
      return Scaffold(
        appBar: AppBar(title: Text(t('Islamic Library'))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files),
              if (files.catalog.editions.isEmpty) const PreparingNote(),
              for (final area in LibraryArea.values)
                Card(
                  child: ListTile(
                    key: ValueKey('library-${area.name}'),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      child: Icon(
                        area.icon,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                    title: Text(
                      t(area.label),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(t(area.detail)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openLibraryPage<void>(
                      context,
                      libraryArea(area, shelf, files),
                    ),
                  ),
                ),
              if (files.catalog.editions.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.download_outlined),
                    title: Text(t('Downloads')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => openLibraryPage<void>(
                      context,
                      LibraryDownloads(files: files),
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

/// Shown once while no edition has been approved.
class PreparingNote extends StatelessWidget {
  const PreparingNote({super.key});
  @override
  Widget build(BuildContext context) => Card(
    key: const ValueKey('library-preparing'),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            interfaceText(context, 'The library is being prepared'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            interfaceText(
              context,
              'No books or lessons have been published here yet. Baraka adds a work only after its permission and scholarly review are complete. You can look through the topics now.',
            ),
          ),
        ],
      ),
    ),
  );
}

/// Returns to the exact edition, chapter and passage.
class ContinueCard extends StatelessWidget {
  const ContinueCard({
    super.key,
    required this.shelf,
    required this.files,
    this.area,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryArea? area;

  @override
  Widget build(BuildContext context) {
    final edition = shelf.latest(files.catalog, area);
    if (edition == null) return const SizedBox.shrink();
    final chapter = shelf.start(edition);
    final volume = edition.volumes[chapter.volume].title;
    final progress = shelf.progress(edition);
    final lesson = edition.format == LibraryFormat.lesson;
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: colors.primaryContainer,
      child: InkWell(
        key: const ValueKey('continue-reading'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => openLibraryPage<void>(
          context,
          LibraryReader(shelf: shelf, files: files, edition: edition),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: colors.onPrimaryContainer),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  interfaceText(
                    context,
                    lesson ? 'Continue learning' : 'Continue reading',
                  ),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                BookText(
                  edition.title,
                  edition.language,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.onPrimaryContainer,
                  ),
                ),
                BookText(
                  [?volume, chapter.title].join(' · '),
                  edition.language,
                ),
                const SizedBox(height: 10),
                ExcludeSemantics(
                  child: LinearProgressIndicator(value: progress),
                ),
                const SizedBox(height: 4),
                Text(
                  [
                    interfaceText(context, edition.format.label),
                    interfaceText(context, '{v0} read', [percent(progress)]),
                  ].join(' · '),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The way in from Offline downloads. It stays out of the list until there is
/// something to download.
class LibraryDownloadsCard extends StatefulWidget {
  const LibraryDownloadsCard({super.key});
  @override
  State<LibraryDownloadsCard> createState() => _LibraryDownloadsCardState();
}

class _LibraryDownloadsCardState extends State<LibraryDownloadsCard> {
  final files = LibraryFiles.open();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: files,
    builder: (context, snapshot) {
      final opened = snapshot.data;
      if (opened == null || opened.catalog.editions.isEmpty) {
        return const SizedBox.shrink();
      }
      return Card(
        child: ListTile(
          leading: const Icon(Icons.local_library_outlined),
          title: Text(interfaceText(context, 'Islamic Library')),
          subtitle: Text(interfaceText(context, 'Books, lessons and audio')),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              openLibraryPage<void>(context, LibraryDownloads(files: opened)),
        ),
      );
    },
  );
}

/// Every published edition with its size and what is already saved.
class LibraryDownloads extends StatelessWidget {
  const LibraryDownloads({super.key, required this.files});
  final LibraryFiles files;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(interfaceText(context, 'Downloads'))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (files.catalog.editions.isEmpty) const PreparingNote(),
          for (final area in LibraryArea.values)
            if (files.catalog.inArea(area).isNotEmpty) ...[
              LibraryHeading(area.label),
              for (final language in files.catalog.languages(area))
                if (files.catalog.choices(area, language).length > 1)
                  PackTile(
                    files: files,
                    pack: LibraryPack.collection(
                      files.catalog,
                      area,
                      language,
                      'all',
                    ),
                    title:
                        '${interfaceText(context, 'Complete collection')} · ${contentLanguage(language)}',
                    icon: Icons.library_books_outlined,
                  ),
              for (final e in files.catalog.inArea(area))
                PackTile(
                  files: files,
                  pack: LibraryPack.reading(e.id, e.chapters),
                  title: '${e.title} · ${contentLanguage(e.language)}',
                ),
            ],
        ],
      ),
    ),
  );
}

/// Complete published works on the life of the Prophet ﷺ. The daily series
/// keeps its own screens, records and entry point.
class SeerahLibraryScreen extends StatelessWidget {
  const SeerahLibraryScreen({
    super.key,
    required this.shelf,
    required this.files,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      String t(String text, [List<Object?> v = const []]) =>
          interfaceText(context, text, v);
      const area = LibraryArea.seerah;
      final catalog = files.catalog;
      final language = shelf.language(area, interfaceCode(context));
      final editions = catalog.choices(area, language);
      return Scaffold(
        appBar: AppBar(title: Text(t(area.label))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ContinueCard(shelf: shelf, files: files, area: area),
              LibraryLanguages(shelf: shelf, catalog: catalog, area: area),
              if (editions.isEmpty)
                AvailabilityNote(
                  language: language,
                  others: [
                    for (final code in catalog.languages(area))
                      if (code != language) code,
                  ],
                  onLanguage: (code) =>
                      keepChange(context, () => shelf.setLanguage(area, code)),
                ),
              for (final e in editions)
                Card(
                  child: ListTile(
                    key: ValueKey('edition-${e.id}'),
                    leading: const Icon(Icons.menu_book_outlined),
                    title: BookText(e.title, e.language),
                    subtitle: Text(
                      [
                        t(e.format.label),
                        e.author,
                        contentLanguage(e.language),
                        t(e.volumes.length == 1 ? '1 volume' : '{v0} volumes', [
                          e.volumes.length,
                        ]),
                      ].join(' · '),
                    ),
                    trailing: IconButton(
                      tooltip: t('About this book'),
                      icon: const Icon(Icons.info_outline),
                      onPressed: () => aboutEdition(context, e),
                    ),
                    onTap: () => openLibraryPage<void>(
                      context,
                      BookScreen(shelf: shelf, files: files, edition: e),
                    ),
                  ),
                ),
              for (final link in catalog.links)
                if (link.area == area && link.language == language)
                  ExternalSource(link),
              if (catalog.history.any((r) => r.area == area))
                HistoryLink(shelf, files, area),
              LibraryReminderTile(shelf: shelf, files: files, area: area),
              const SizedBox(height: 8),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(LibraryArea.sahaba.icon),
                title: Text(t(LibraryArea.sahaba.label)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openLibraryArea(context, LibraryArea.sahaba),
              ),
            ],
          ),
        ),
      );
    },
  );
}
