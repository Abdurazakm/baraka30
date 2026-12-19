import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../appearance.dart';
import '../../services/app_errors.dart';
import '../../services/app_language.dart';
import '../../services/interface_text.dart';
import '../../widgets/info_sheet.dart';
import '../../widgets/recovery.dart';
import '../../widgets/reference_link.dart';
import 'catalog.dart';
import 'files.dart';
import 'record.dart';
import 'store.dart';
import 'subjects.dart';

AppLanguage interfaceLanguage(BuildContext context) =>
    context
        .dependOnInheritedWidgetOfExactType<AppLanguageScope>()
        ?.notifier
        ?.language ??
    AppLanguage.english;

String interfaceCode(BuildContext context) => interfaceLanguage(context).code;

/// Each language is named in its own words.
String contentLanguage(String code) =>
    AppLanguage.values.where((l) => l.code == code).firstOrNull?.label ??
    const {
      'ur': 'اردو',
      'fr': 'Français',
      'sw': 'Kiswahili',
      'tr': 'Türkçe',
      'ha': 'Hausa',
      'id': 'Bahasa Indonesia',
    }[code] ??
    code.toUpperCase();

String fileSize(int bytes) => bytes < 1000000
    ? '${(bytes / 1000).ceil()} KB'
    : '${(bytes / 1000000).toStringAsFixed(1)} MB';

/// The name shown to a reader. Companions use verified spellings only.
String subjectName(
  BuildContext context,
  LibraryCatalog catalog,
  LibraryArea area,
  String id,
) {
  for (final s in areaSubjects(area)) {
    if (s.id == id) return interfaceText(context, s.title);
  }
  final code = interfaceLanguage(context).code;
  final person = catalog.people.where((p) => p.id == id).firstOrNull;
  return person?.names[code] ?? person?.names['en'] ?? '';
}

String? subjectArabic(LibraryCatalog catalog, LibraryArea area, String id) {
  for (final s in areaSubjects(area)) {
    if (s.id == id) return s.arabic;
  }
  return catalog.people.where((p) => p.id == id).firstOrNull?.names['ar'];
}

bool rightToLeft(String language) =>
    const {'ar', 'ur', 'fa'}.contains(language);

TextDirection bookDirection(String language) =>
    rightToLeft(language) ? TextDirection.rtl : TextDirection.ltr;

/// A title from a book, inside an interface that may run the other way. Its
/// punctuation follows the book and its position follows the interface.
class BookText extends StatelessWidget {
  const BookText(this.text, this.language, {super.key, this.style});
  final String text, language;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Text(
    text,
    textDirection: bookDirection(language),
    textAlign: Directionality.of(context) == TextDirection.rtl
        ? TextAlign.right
        : TextAlign.left,
    style: style,
  );
}

/// Opens the catalog, the reader's records and the saved files together, and
/// keeps the page current as any of them changes.
class LibraryLoader extends StatefulWidget {
  const LibraryLoader({super.key, required this.title, required this.builder});
  final String title;
  final Widget Function(BuildContext, LibraryShelf, LibraryFiles) builder;

  @override
  State<LibraryLoader> createState() => _LibraryLoaderState();
}

class _LibraryLoaderState extends State<LibraryLoader> with RecoverableLoad {
  LibraryShelf? shelf;
  LibraryFiles? files;

  @override
  void initState() {
    super.initState();
    loadSafely(() async {
      final prefs = await SharedPreferences.getInstance();
      final opened = await LibraryFiles.open();
      if (!mounted) return;
      setState(() {
        shelf = LibraryShelf(prefs);
        files = opened;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final shelf = this.shelf, files = this.files;
    if (shelf == null || files == null) {
      return Scaffold(
        appBar: AppBar(title: Text(interfaceText(context, widget.title))),
        body: loadFailure ?? const Center(child: CircularProgressIndicator()),
      );
    }
    return ListenableBuilder(
      listenable: shelf,
      builder: (context, _) => widget.builder(context, shelf, files),
    );
  }
}

Future<T?> openLibraryPage<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// Save a change and explain a failure without losing the reader's place.
Future<bool> keepChange(
  BuildContext context,
  Future<void> Function() work,
) async {
  try {
    await work();
    return true;
  } catch (error) {
    if (context.mounted) {
      showProblem(
        context,
        AppProblem.from(error, fallback: AppProblem.storage),
      );
    }
    return false;
  }
}

class LibraryHeading extends StatelessWidget {
  const LibraryHeading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Semantics(
      header: true,
      child: Text(
        interfaceText(context, text),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
  );
}

/// Says plainly what is missing. Nothing else is shown in its place.
class AvailabilityNote extends StatelessWidget {
  const AvailabilityNote({
    super.key,
    required this.language,
    this.others = const [],
    this.onLanguage,
  });

  /// The content language the reader is looking at.
  final String language;

  /// Languages that do have an approved edition here.
  final List<String> others;
  final ValueChanged<String>? onLanguage;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      key: const ValueKey('library-unavailable'),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              interfaceText(context, 'Not available yet'),
              style: text.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              interfaceText(
                context,
                'There is no reviewed edition in {v0} yet. Baraka adds a work only after its permission and scholarly review are complete.',
                [contentLanguage(language)],
              ),
            ),
            if (others.isNotEmpty && onLanguage != null) ...[
              const SizedBox(height: 10),
              Text(interfaceText(context, 'You can read it in:')),
              Wrap(
                spacing: 8,
                children: [
                  for (final code in others)
                    ActionChip(
                      label: Text(contentLanguage(code)),
                      onPressed: () => onLanguage!(code),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Choose the language of the books. The app language never changes it
/// silently, and it is only offered where there is a real choice.
class LibraryLanguages extends StatelessWidget {
  const LibraryLanguages({
    super.key,
    required this.shelf,
    required this.catalog,
    required this.area,
  });
  final LibraryShelf shelf;
  final LibraryCatalog catalog;
  final LibraryArea area;

  @override
  Widget build(BuildContext context) {
    final current = shelf.language(area, interfaceLanguage(context).code);
    final codes = {current, ...catalog.languages(area)}.toList();
    if (catalog.languages(area).isEmpty || codes.length < 2) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        spacing: 8,
        children: [
          for (final code in codes)
            ChoiceChip(
              label: Text(contentLanguage(code)),
              selected: code == current,
              onSelected: (_) =>
                  keepChange(context, () => shelf.setLanguage(area, code)),
            ),
        ],
      ),
    );
  }
}

/// Everything a reader needs to judge the source, without a connection.
Future<void> aboutEdition(BuildContext context, LibraryEdition edition) {
  String t(String text) => interfaceText(context, text);
  return showInfoSheet(
    context,
    title: edition.format == LibraryFormat.lesson
        ? 'About this lesson'
        : 'About this book',
    facts: [
      ('Title', edition.title),
      ('Original work', edition.original),
      ('Author', edition.author),
      ('Translator', edition.translator),
      ('Publisher', edition.publisher),
      ('Edition', edition.edition),
      ('Published', edition.published),
      ('Language', contentLanguage(edition.language)),
      ('Format', t(edition.format.label)),
      ('School of thought', edition.school),
      ('What this account covers', edition.limits),
      ('Permission', edition.rights),
      ('Terms of use', edition.license),
      ('Content reviewed by', edition.review.content),
      ('Language reviewed by', edition.review.language),
      ('Reviewed on', edition.review.date),
      ('Review covers', edition.review.scope),
      ('Source', edition.source.host),
    ],
    links: [edition.source.toString()],
  );
}

/// Format, author and length on one line each, so a short account is never
/// mistaken for a complete biography.
String editionDetail(
  BuildContext context,
  LibraryEdition edition, {
  String? subject,
}) {
  final minutes = edition.about(subject).fold(0, (a, c) => a + c.minutes);
  return [
    interfaceText(context, edition.format.label),
    edition.author,
    interfaceText(context, 'About {v0}', [
      interfaceDuration(context, minutes * 60),
    ]),
  ].join(' · ');
}

String percent(double value) => '${(value * 100).floor()}%';

/// One download with its size, progress and controls.
class PackTile extends StatefulWidget {
  const PackTile({
    super.key,
    required this.files,
    required this.pack,
    required this.title,
    this.icon = Icons.menu_book_outlined,
  });
  final LibraryFiles files;
  final LibraryPack pack;
  final String title;
  final IconData icon;

  @override
  State<PackTile> createState() => _PackTileState();
}

class _PackTileState extends State<PackTile> {
  int? saved;
  (TransferState, String?, int)? seen;

  LibraryFiles get files => widget.files;
  LibraryPack get pack => widget.pack;

  @override
  void initState() {
    super.initState();
    files.addListener(changed);
    measure();
  }

  @override
  void didUpdateWidget(PackTile old) {
    super.didUpdateWidget(old);
    if (old.files != files) {
      old.files.removeListener(changed);
      files.addListener(changed);
    }
    if (old.files != files || old.pack.id != pack.id) measure();
  }

  @override
  void dispose() {
    files.removeListener(changed);
    super.dispose();
  }

  void changed() {
    if (!mounted) return;
    final next = (files.state(pack), files.active, files.changes);
    if (next != seen) {
      seen = next;
      measure();
    }
    setState(() {});
  }

  int _measured = 0;
  Future<void> measure() async {
    final request = ++_measured;
    int? bytes;
    try {
      bytes = await files.savedBytes(pack);
    } on Exception {
      bytes = null;
    }
    // Only the newest measurement counts.
    if (mounted && request == _measured) setState(() => saved = bytes);
  }

  Future<void> remove() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(interfaceText(context, 'Remove this download?')),
        content: Text(
          [
            'Your place, bookmarks, highlights and notes stay saved. You can download it again.',
            if (pack.chapters.isNotEmpty)
              'Chapters that also belong to another download are removed from it too.',
          ].map((line) => interfaceText(context, line)).join('\n\n'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(interfaceText(context, 'Remove')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await keepChange(context, () => files.remove(pack));
  }

  @override
  Widget build(BuildContext context) {
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final state = files.state(pack);
    final active = files.active == pack.id;
    final done = saved ?? 0;
    final complete = !active && saved == pack.bytes;
    final size = fileSize(pack.bytes);
    final status = active
        ? t(
            state == TransferState.pausing
                ? 'Pausing…'
                : 'Downloading · {v0} of {v1}',
            [fileSize((files.progress * pack.bytes).round()), size],
          )
        : complete
        ? t('Saved on this device · {v0}', [size])
        : state == TransferState.failed
        ? t(
            'Download stopped. Check your connection and free space, then try again.',
          )
        : done > 0
        ? t(
            state == TransferState.paused
                ? 'Paused · {v0} of {v1}'
                : '{v0} of {v1} saved on this device',
            [fileSize(done), size],
          )
        : size;
    final (tip, icon, action) = active
        ? (
            'Pause',
            Icons.pause_circle_outline,
            state == TransferState.pausing ? null : () => files.pause(pack),
          )
        : complete
        ? ('Remove', Icons.delete_outline, remove)
        : (
            state == TransferState.failed
                ? 'Retry'
                : done > 0
                ? 'Resume'
                : 'Download',
            state == TransferState.failed
                ? Icons.refresh
                : Icons.download_outlined,
            () => unawaited(files.save(pack)),
          );
    return Column(
      children: [
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(complete ? Icons.offline_pin_outlined : widget.icon),
          title: Text(widget.title),
          subtitle: Semantics(liveRegion: !active, child: Text(status)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!active && !complete && done > 0)
                IconButton(
                  tooltip: t('Remove'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: files.active == null ? remove : null,
                ),
              IconButton(
                tooltip: t(tip),
                icon: Icon(icon),
                // Only one transfer runs at a time.
                onPressed: files.active != null && !active ? null : action,
              ),
            ],
          ),
        ),
        if (active) LinearProgressIndicator(value: files.progress),
      ],
    );
  }
}

/// Reading themes apply to the book only.
ThemeData libraryTheme(BuildContext context, LibraryPaper paper) {
  ThemeData warm(Color background) {
    final theme = barakaTheme(palette: Appearance.sepia);
    return theme.copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: theme.colorScheme.copyWith(surface: background),
      appBarTheme: theme.appBarTheme.copyWith(backgroundColor: background),
    );
  }

  return switch (paper) {
    LibraryPaper.app => Theme.of(context),
    LibraryPaper.light => barakaTheme(),
    LibraryPaper.parchment => warm(const Color(0xfffaf4e6)),
    LibraryPaper.sepia => warm(const Color(0xfff0e2c6)),
    LibraryPaper.dark => barakaTheme(dark: true),
  };
}

/// A labelled way to a reviewed original outside Baraka.
class ExternalSource extends StatelessWidget {
  const ExternalSource(this.link, {super.key});
  final LibraryLink link;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.public, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  interfaceText(context, 'External source · {v0}', [
                    link.provider,
                  ]),
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          BookText(
            link.title,
            link.language,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            interfaceText(
              context,
              'Copy the link to open it in your browser. It needs a connection and is not saved in Baraka.',
            ),
          ),
          ReferenceLink(link.url.toString()),
        ],
      ),
    ),
  );
}
