import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/interface_text.dart';
import 'catalog.dart';
import 'document.dart';
import 'files.dart';
import 'reader.dart';
import 'record.dart';
import 'search.dart';
import 'store.dart';
import 'widgets.dart';

enum BookTab { contents, search, marks, downloads }

/// One edition: its contents, search, private marks and downloads. The same
/// screen opens from every route to the book.
class BookScreen extends StatelessWidget {
  const BookScreen({
    super.key,
    required this.shelf,
    required this.files,
    required this.edition,
    this.tab = BookTab.contents,
    this.picking = false,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryEdition edition;
  final BookTab tab;

  /// Return the chosen place to an open reader instead of starting another.
  final bool picking;

  void open(BuildContext context, String chapter, [String? passage]) {
    if (picking) {
      Navigator.pop(context, (chapter, passage));
      return;
    }
    openLibraryPage<void>(
      context,
      LibraryReader(
        shelf: shelf,
        files: files,
        edition: edition,
        chapter: chapter,
        passage: passage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    String t(String text) => interfaceText(context, text);
    final lesson = edition.format == LibraryFormat.lesson;
    return DefaultTabController(
      length: BookTab.values.length,
      initialIndex: tab.index,
      child: Scaffold(
        appBar: AppBar(
          title: Text(edition.title),
          actions: [
            IconButton(
              tooltip: t(lesson ? 'About this lesson' : 'About this book'),
              icon: const Icon(Icons.info_outline),
              onPressed: () => aboutEdition(context, edition),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final label in const [
                'Contents',
                'Search',
                'Bookmarks and notes',
                'Downloads',
              ])
                Tab(text: t(label)),
            ],
          ),
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: shelf,
            builder: (context, _) => TabBarView(
              children: [
                _Contents(this),
                _Search(this),
                _Marks(this),
                BookDownloads(files: files, edition: edition),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Contents extends StatelessWidget {
  const _Contents(this.book);
  final BookScreen book;

  @override
  Widget build(BuildContext context) {
    final edition = book.edition;
    final LibraryRecord record;
    try {
      record = book.shelf.record(edition.id);
    } on Exception {
      return _plainContents(context, const LibraryRecord());
    }
    return _plainContents(context, record);
  }

  Widget _plainContents(BuildContext context, LibraryRecord record) {
    final edition = book.edition;
    final now = record.latest();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(editionDetail(context, edition)),
        for (final volume in edition.volumes) ...[
          if (volume.title case final title?)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
              child: Semantics(
                header: true,
                child: BookText(
                  title,
                  edition.language,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
          for (final chapter in volume.chapters)
            ListTile(
              key: ValueKey('chapter-${chapter.id}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              selected: chapter.id == now,
              leading: Icon(
                record.done.containsKey(chapter.id)
                    ? Icons.check_circle
                    : chapter.id == now
                    ? Icons.bookmark_outline
                    : Icons.circle_outlined,
                semanticLabel: record.done.containsKey(chapter.id)
                    ? interfaceText(context, 'Finished')
                    : null,
              ),
              title: BookText(chapter.title, edition.language),
              subtitle: Text(
                [
                  if (chapter.level case final level?)
                    interfaceText(context, level.label),
                  interfaceText(context, 'About {v0}', [
                    interfaceDuration(context, chapter.minutes * 60),
                  ]),
                ].join(' · '),
              ),
              onTap: () => book.open(context, chapter.id),
            ),
        ],
      ],
    );
  }
}

class _Search extends StatefulWidget {
  const _Search(this.book);
  final BookScreen book;
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> with AutomaticKeepAliveClientMixin {
  Timer? debounce;
  int ticket = 0;
  bool busy = false;
  BookSearch? result;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  void ask(String query) {
    debounce?.cancel();
    final request = ++ticket;
    debounce = Timer(const Duration(milliseconds: 250), () async {
      setState(() => busy = true);
      final found = query.trim().length < 2
          ? null
          : await searchBook(
              widget.book.files,
              widget.book.edition,
              query,
              cancelled: () => request != ticket,
            );
      if (!mounted || request != ticket) return;
      setState(() {
        result = found;
        busy = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final found = result;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: t('Search'),
          ),
          onChanged: ask,
        ),
        if (busy) const LinearProgressIndicator(),
        const SizedBox(height: 10),
        if (found != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              !found.indexed
                  ? t('Only chapter titles can be searched in this book.')
                  : found.complete
                  ? t('Searched the whole work.')
                  : t(
                      'Searched the text of {v0} of {v1} chapters. Download the rest to search the whole work.',
                      [found.searched, found.total],
                    ),
            ),
          ),
          if (found.hits.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(t('No matches found.')),
            ),
          for (final hit in found.hits)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              title: BookText(hit.chapter.title, widget.book.edition.language),
              subtitle: hit.passage == null
                  ? null
                  : Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: hit.before),
                          TextSpan(
                            text: hit.match,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: hit.after),
                        ],
                      ),
                      textDirection: bookDirection(
                        widget.book.edition.language,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
              onTap: () =>
                  widget.book.open(context, hit.chapter.id, hit.passage),
            ),
          if (found.more)
            Text(t('More passages match. Add another word to narrow them.')),
        ],
      ],
    );
  }
}

class _Marks extends StatelessWidget {
  const _Marks(this.book);
  final BookScreen book;

  @override
  Widget build(BuildContext context) {
    String t(String text) => interfaceText(context, text);
    final LibraryRecord record;
    try {
      record = book.shelf.record(book.edition.id);
    } on Exception {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t(
              'Your saved notes and place for this book could not be opened. They have not been changed.',
            ),
          ),
        ),
      );
    }
    final keys = {
      ...record.bookmarks.keys,
      ...record.highlights.keys,
      ...record.notes.keys,
    };
    final rows = [
      for (final chapter in book.edition.chapters)
        for (final key in keys)
          if (key.startsWith('${chapter.id}/')) (chapter, key),
    ];
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            t(
              'Hold a word to highlight it, add a note or save a bookmark. They stay private on this device.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (chapter, key) in rows)
          ListTile(
            key: ValueKey('mark-$key'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(
              record.notes.containsKey(key)
                  ? Icons.sticky_note_2_outlined
                  : record.highlights.containsKey(key)
                  ? Icons.border_color_outlined
                  : Icons.bookmark_outline,
            ),
            title: BookText(chapter.title, book.edition.language),
            subtitle: _Excerpt(book, chapter, key.split('/').last, record, key),
            onTap: () => book.open(context, chapter.id, key.split('/').last),
          ),
      ],
    );
  }
}

class _Excerpt extends StatefulWidget {
  const _Excerpt(this.book, this.chapter, this.passage, this.record, this.id);
  final BookScreen book;
  final LibraryChapter chapter;
  final String passage, id;
  final LibraryRecord record;
  @override
  State<_Excerpt> createState() => _ExcerptState();
}

class _ExcerptState extends State<_Excerpt> {
  late final Future<LibraryDocument> text = widget.book.files.chapter(
    widget.book.edition,
    widget.chapter,
    savedOnly: true,
  );

  @override
  Widget build(BuildContext context) {
    final marks = widget.record.highlights[widget.id] ?? const [];
    final note = widget.record.notes[widget.id];
    if (marks.isNotEmpty || note != null) {
      return Text(
        [for (final m in marks) '“${m.text}”', ?note?.text].join('\n'),
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
      );
    }
    // A bookmark shows its passage when the chapter is on this device.
    return FutureBuilder(
      future: text,
      builder: (_, snapshot) => Text(
        snapshot.data?.passage(widget.passage)?.text ?? '',
        textDirection: bookDirection(widget.book.edition.language),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

/// Download a chapter, a subject, a volume or the complete work, as far as
/// the edition's permissions allow. Sizes are shown before anything starts.
class BookDownloads extends StatelessWidget {
  const BookDownloads({super.key, required this.files, required this.edition});
  final LibraryFiles files;
  final LibraryEdition edition;

  @override
  Widget build(BuildContext context) {
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final id = edition.id;
    final chapters = edition.chapters;
    final lesson = edition.format == LibraryFormat.lesson;
    final parts = edition.uses.contains(LibraryUse.chapters);
    final audio = LibraryPack.audio(id, chapters);
    final subjects = [
      for (final s in edition.subjects)
        if (edition.about(s).length < chapters.length)
          if (subjectName(context, files.catalog, edition.area, s)
              case final name when name.isNotEmpty)
            (s, name),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          t(
            'Saved text opens without a connection. Your place, bookmarks, highlights and notes are kept separately.',
          ),
        ),
        PackTile(
          files: files,
          pack: LibraryPack.reading(id, chapters),
          title: t(lesson ? 'All lessons' : 'Complete work'),
        ),
        if (audio.files.isNotEmpty)
          PackTile(
            files: files,
            pack: audio,
            title: t('Audio'),
            icon: Icons.headphones,
          ),
        if (parts && subjects.length > 1) ...[
          LibraryHeading(lesson ? 'Topics' : 'Individual accounts'),
          for (final (subject, name) in subjects)
            PackTile(
              files: files,
              pack: LibraryPack.reading('$id/about/$subject', [
                ...edition.about(subject),
              ]),
              title: name,
            ),
        ],
        if (parts && edition.volumes.length > 1) ...[
          const LibraryHeading('Volumes'),
          for (final (i, volume) in edition.volumes.indexed)
            PackTile(
              files: files,
              pack: LibraryPack.reading('$id/volume/$i', volume.chapters),
              title: volume.title ?? t('Volume {v0}', [i + 1]),
            ),
        ],
        if (parts && chapters.length > 1)
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 4),
            title: Text(t(lesson ? 'Lessons' : 'Chapters')),
            children: [
              for (final c in chapters)
                PackTile(
                  files: files,
                  pack: LibraryPack.reading('$id/${c.id}', [c]),
                  title: c.title,
                ),
            ],
          ),
      ],
    );
  }
}
