import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:quran_flutter/quran_flutter.dart';

import '../../appearance.dart';
import '../../screens/hadith_library.dart';
import '../../screens/learning_tools.dart' show reportCorrection;
import '../../screens/quran_screen.dart';
import '../../screens/study_screen.dart';
import '../../services/app_errors.dart';
import '../../services/interface_text.dart';
import '../../widgets/recovery.dart';
import '../adhkar/reader_focus.dart';
import 'audio.dart';
import 'book.dart';
import 'catalog.dart';
import 'document.dart';
import 'files.dart';
import 'passage.dart';
import 'quiz.dart';
import 'record.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

/// Where the top of the page is.
class _Anchor {
  const _Anchor(this.passage, this.fraction, [this.inside, this.look]);
  final String passage;

  /// Share of the passage above the top of the page.
  final double fraction;

  /// The same distance in pixels, true only while the text has this [look].
  final double? inside;
  final Object? look;
}

/// Reads one exact published edition. The place is kept as a passage and a
/// fraction of its height, so text size, themes and rotation never move it.
class LibraryReader extends StatefulWidget {
  const LibraryReader({
    super.key,
    required this.shelf,
    required this.files,
    required this.edition,
    this.subject,
    this.chapter,
    this.passage,
    this.createPlayer,
  });

  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryEdition edition;

  /// The topic, prophet or Companion this was opened from.
  final String? subject;
  final String? chapter, passage;
  final AudioPlayer Function()? createPlayer;

  @override
  State<LibraryReader> createState() => _LibraryReaderState();
}

class _LibraryReaderState extends State<LibraryReader>
    with ReaderFocus<LibraryReader>, WidgetsBindingObserver {
  late LibraryChapter chapter;
  LibraryDocument? document;
  Map<String, GlobalKey> keys = {};
  final images = <String, Future<Uint8List>>{};
  AppProblem? problem;
  int ticket = 0;
  bool full = false, busy = false, warned = false, jumping = false;
  String? found;

  /// The reader's place, or null at the very beginning of the chapter.
  _Anchor? anchor;
  String get here => anchor?.passage ?? document!.passages.first.id;

  /// A bookmark, search result or citation is open. The place to continue
  /// from stays where it was until they read on from here.
  bool visiting = false;

  final scroll = ScrollController(keepScrollOffset: false);
  final progress = ValueNotifier(0.0);

  LibraryShelf get shelf => widget.shelf;
  LibraryFiles get files => widget.files;
  LibraryEdition get edition => widget.edition;
  bool get lesson => edition.format == LibraryFormat.lesson;
  late LibraryType type = shelf.settings.type;

  String t(String text, [List<Object?> values = const []]) =>
      interfaceText(context, text, values);

  /// The published text stays readable when a private record is damaged.
  bool damaged = false;
  LibraryRecord get record {
    try {
      final value = shelf.record(edition.id);
      damaged = false;
      return value;
    } on Exception {
      damaged = true;
      return const LibraryRecord();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shelf.addListener(changed);
    files.addListener(arrived);
    record;
    chapter =
        edition.chapter(widget.chapter) ??
        (damaged
            ? edition.about(widget.subject).firstOrNull ??
                  edition.chapters.first
            : shelf.start(edition, subject: widget.subject));
    unawaited(open(chapter, passage: widget.passage));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shelf.removeListener(changed);
    files.removeListener(arrived);
    if (full) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    scroll.dispose();
    progress.dispose();
    super.dispose();
  }

  void changed() {
    if (mounted) setState(() => type = shelf.settings.type);
  }

  /// Open the chapter as soon as its download has finished.
  Future<void> arrived() async {
    if (problem == null || files.active != null) return;
    final request = ticket;
    if (!await files.saved([chapter.file])) return;
    if (mounted && request == ticket && problem != null) {
      await open(chapter, passage: found);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) unawaited(remember());
  }

  // --- Place ---------------------------------------------------------------

  Future<void> open(LibraryChapter next, {String? passage}) async {
    final request = ++ticket;
    setState(() {
      chapter = next;
      document = null;
      problem = null;
      found = passage;
      anchor = null;
      visiting = passage != null;
      images.clear();
    });
    progress.value = 0;
    try {
      final opened = await files.chapter(edition, next);
      if (!mounted || request != ticket) return;
      final saved = passage == null ? record.places[next.id] : null;
      final at = passage ?? saved?.passage;
      final fraction = saved?.fraction ?? 0;
      setState(() {
        document = opened;
        keys = {for (final p in opened.passages) p.id: GlobalKey()};
        if (keys.containsKey(at) &&
            (fraction > 0 || at != opened.passages.first.id)) {
          anchor = _Anchor(at!, fraction);
        }
      });
      // Opening a chapter makes it the one Continue reading returns to.
      unawaited(remember());
    } catch (error) {
      if (!mounted || request != ticket) return;
      setState(() {
        waiting = error is LibraryNotSaved;
        problem = AppProblem.from(error, fallback: AppProblem.network);
      });
    }
  }

  /// This work can only be saved complete, and has not been yet.
  bool waiting = false;

  RenderBox? box(String passage) {
    final box = keys[passage]?.currentContext?.findRenderObject() as RenderBox?;
    return box == null || !box.hasSize ? null : box;
  }

  double top(RenderBox box) =>
      RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset;

  /// Everything that changes the height of the same words.
  Object look(RenderBox box) => (
    box.size.width,
    type.size,
    type.spacing,
    MediaQuery.textScalerOf(context).scale(16),
    arabicScript.value,
  );

  _Anchor? locate() {
    if (document == null || !scroll.hasClients || scroll.offset <= 0) {
      return null;
    }
    _Anchor? at;
    for (final p in document!.passages) {
      final box = this.box(p.id);
      if (box == null || box.size.height == 0) continue;
      final inside = scroll.offset - top(box);
      final part = (inside / box.size.height).clamp(0.0, 1.0);
      at = _Anchor(p.id, part, inside, look(box));
      if (inside < box.size.height) break;
    }
    return at;
  }

  /// Keep the reader's passage at the top after any change of layout, such as
  /// a rotation, another text size or a picture above that has just loaded.
  void hold() {
    final at = anchor;
    if (at == null ||
        !scroll.hasClients ||
        scroll.position.userScrollDirection != ScrollDirection.idle) {
      return;
    }
    final box = this.box(at.passage);
    if (box == null) return;
    // Opening a detail or adding a note makes a passage taller without moving
    // its words. A picture has no words, so only its share is meaningful.
    final fixed =
        at.inside != null &&
        at.look == look(box) &&
        document!.passage(at.passage)?.kind != PassageKind.image;
    final inside = fixed ? at.inside! : box.size.height * at.fraction;
    anchor = _Anchor(at.passage, at.fraction, inside, look(box));
    final to = (top(box) + inside).clamp(0.0, scroll.position.maxScrollExtent);
    if ((to - scroll.offset).abs() < .5) return;
    jumping = true;
    scroll.jumpTo(to);
    jumping = false;
  }

  Future<void> remember() async {
    if (document == null || visiting || damaged) return;
    try {
      await shelf.remember(edition.id, chapter.id, here, anchor?.fraction ?? 0);
    } catch (error) {
      if (!mounted || warned) return;
      warned = true;
      showProblem(
        context,
        AppProblem.from(error, fallback: AppProblem.storage),
      );
    }
  }

  void show(ScrollMetrics metrics) {
    final max = metrics.maxScrollExtent;
    progress.value = max <= 0 ? 1 : (metrics.pixels / max).clamp(0.0, 1.0);
  }

  bool scrolled(Notification event) {
    if (event is ScrollMetricsNotification && event.depth == 0) {
      hold();
      show(scroll.position);
    } else if (event is ScrollNotification && event.depth == 0) {
      show(event.metrics);
      if (event is ScrollEndNotification && !jumping) {
        final before = anchor?.passage;
        anchor = locate();
        if (anchor?.passage != before) setState(() {});
        visiting = false;
        unawaited(remember());
      }
    }
    return false;
  }

  void fullScreen(bool value) {
    setState(() => full = value);
    SystemChrome.setEnabledSystemUIMode(
      value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  // --- References ----------------------------------------------------------

  Future<void> reference(LibraryReference ref) async {
    await remember();
    if (!mounted) return;
    if (ref.verses case final verses?) {
      final study = await showModalBottomSheet<bool>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _VerseSheet(ref, verses),
      );
      if (!mounted || study == null) return;
      await openLibraryPage(
        context,
        study
            ? StudyScreen(
                initialReference: '${verses.$1}:${verses.$2}',
                citation: true,
              )
            : QuranScreen(citation: verses),
      );
    } else if (ref.hadith case final report?) {
      await openHadithByReference(context, shelf.prefs, report, citation: true);
    }
  }

  // --- Annotations ---------------------------------------------------------

  String key(LibraryPassage p) => passageKey(chapter.id, p.id);

  Future<void> bookmark(String passage) async {
    final id = passageKey(chapter.id, passage);
    final on = !record.bookmarks.containsKey(id);
    if (!await keepChange(context, () => shelf.bookmark(edition.id, id, on))) {
      return;
    }
    if (mounted) say(on ? 'Bookmark saved' : 'Bookmark removed');
  }

  void say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t(text))));

  Future<void> note(LibraryPassage p) async {
    var text = record.notes[key(p)]?.text ?? '';
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(t('Personal note')),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          maxLength: 4000,
          onChanged: (v) => text = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          SaveButton(
            label: t('Save'),
            save: () async {
              await shelf.note(edition.id, key(p), text);
              return true;
            },
          ),
        ],
      ),
    );
  }

  /// The same choices as the selection menu, for readers who use a screen
  /// reader or find long presses difficult.
  Future<void> more(LibraryPassage p) async {
    final marks = record.highlights[key(p)] ?? const [];
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (id, icon, label) in [
                (
                  'bookmark',
                  Icons.bookmark_border,
                  record.bookmarks.containsKey(key(p))
                      ? 'Remove bookmark'
                      : 'Bookmark',
                ),
                ('highlight', Icons.border_color_outlined, 'Highlight passage'),
                if (marks.isNotEmpty)
                  ('clear', Icons.format_color_reset, 'Remove highlights'),
                ('note', Icons.sticky_note_2_outlined, 'Add note'),
                ('copy', Icons.copy_outlined, 'Copy'),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(t(label)),
                  onTap: () => Navigator.pop(ctx, id),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'bookmark':
        await bookmark(p.id);
      case 'highlight':
        await keepChange(
          context,
          () => shelf.highlight(edition.id, key(p), 0, p.text),
        );
      case 'clear':
        await keepChange(context, () async {
          for (int i = marks.length - 1; i >= 0; i--) {
            await shelf.removeHighlight(edition.id, key(p), i);
          }
        });
      case 'note':
        await note(p);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: p.text));
        if (mounted) say('Copied');
    }
  }

  // --- Finishing -----------------------------------------------------------

  Future<void> finish(bool done) async {
    if (busy) return;
    setState(() => busy = true);
    final saved = await keepChange(
      context,
      () => done
          ? shelf.finish(edition, chapter.id)
          : shelf.unfinish(edition, chapter.id),
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (saved && done) say(lesson ? 'Lesson completed' : 'Chapter finished');
  }

  Future<void> session() async {
    if (await keepChange(context, () => shelf.session(edition, chapter.id)) &&
        mounted) {
      say('Reading session recorded');
    }
  }

  Future<void> contents(BookTab tab) async {
    await remember();
    if (!mounted) return;
    final target = await openLibraryPage<(String, String?)>(
      context,
      BookScreen(
        shelf: shelf,
        files: files,
        edition: edition,
        tab: tab,
        picking: true,
      ),
    );
    if (!mounted || target == null) return;
    final next = edition.chapter(target.$1);
    if (next != null) await open(next, passage: target.$2);
  }

  Future<void> menu(String value) async {
    switch (value) {
      case 'full':
        fullScreen(true);
      case 'search':
        await contents(BookTab.search);
      case 'marks':
        await contents(BookTab.marks);
      case 'downloads':
        await contents(BookTab.downloads);
      case 'session':
        await session();
      case 'about':
        await aboutEdition(context, edition);
      case 'report':
        await reportCorrection(
          context,
          'library/${edition.id}/${chapter.id}/${document == null ? '' : here}',
        );
    }
  }

  // --- Layout --------------------------------------------------------------

  LibraryChapter? beside(int step) {
    final at = edition.chapters.indexOf(chapter) + step;
    return at < 0 || at >= edition.chapters.length
        ? null
        : edition.chapters[at];
  }

  List<Widget> passages(LibraryRecord record) {
    final links = shelf.settings.links;
    // Steps are counted from the heading they follow.
    final steps = <String, int>{};
    var step = 0;
    for (final p in document!.passages) {
      if (p.kind == PassageKind.heading) step = 0;
      if (p.kind == PassageKind.step) steps[p.id] = ++step;
    }
    return [
      for (final p in document!.passages)
        KeyedSubtree(
          key: keys[p.id],
          child: PassageText(
            passage: p,
            footnotes: document!.footnotes,
            type: type,
            language: edition.language,
            step: steps[p.id],
            marks: record.highlights[key(p)] ?? const [],
            note: record.notes[key(p)],
            bookmarked: record.bookmarks.containsKey(key(p)),
            found: found == p.id,
            links: links,
            image: p.image == null
                ? null
                : images[p.image!] ??= files.media(
                    document!.copy.images[p.image]!,
                  ),
            actions: PassageActions(
              highlight: (start, text) => keepChange(
                context,
                () => shelf.highlight(edition.id, key(p), start, text),
              ),
              note: () => note(p),
              bookmark: () => bookmark(p.id),
              more: () => more(p),
              reference: reference,
            ),
          ),
        ),
    ];
  }

  Widget ending(BuildContext context, LibraryRecord record) {
    final done = record.done.containsKey(chapter.id);
    final next = beside(1);
    final biography = next != null || lesson
        ? null
        : nextBiography(
            shelf,
            files.catalog,
            edition,
            chapter.subjects.contains(widget.subject)
                ? widget.subject!
                : chapter.subjects.last,
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 36),
        if (done)
          Row(
            children: [
              const Icon(Icons.check_circle_outline),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t(lesson ? 'Lesson completed' : 'Chapter finished'),
                ),
              ),
              TextButton(
                onPressed: busy ? null : () => finish(false),
                child: Text(t('Undo')),
              ),
            ],
          )
        else
          FilledButton.icon(
            key: const ValueKey('finish-chapter'),
            onPressed: busy ? null : () => finish(true),
            icon: const Icon(Icons.check),
            label: Text(t(lesson ? 'Complete lesson' : 'Finish chapter')),
          ),
        if (document!.quiz.isNotEmpty)
          LibraryQuiz(
            key: ValueKey(chapter.id),
            questions: document!.quiz,
            language: edition.language,
            score: record.scores[chapter.id],
            save: (correct, total) =>
                shelf.score(edition.id, chapter.id, correct, total),
          ),
        if (next != null)
          OutlinedButton.icon(
            onPressed: () => open(next),
            icon: const Icon(Icons.arrow_forward),
            label: Text(
              t(lesson ? 'Next lesson · {v0}' : 'Next chapter · {v0}', [
                next.title,
              ]),
            ),
          )
        else if (biography != null)
          OutlinedButton.icon(
            key: const ValueKey('next-biography'),
            onPressed: () => Navigator.pushReplacement(
              context,
              MaterialPageRoute<void>(
                builder: (_) => LibraryReader(
                  shelf: shelf,
                  files: files,
                  edition: biography.$1,
                  subject: biography.$2,
                  createPlayer: widget.createPlayer,
                ),
              ),
            ),
            icon: const Icon(Icons.arrow_forward),
            // The label says what kind of account comes next.
            label: Text(
              [
                t('Next'),
                subjectName(
                  context,
                  files.catalog,
                  biography.$1.area,
                  biography.$2,
                ),
                t(biography.$1.format.label),
              ].join(' · '),
            ),
          ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget unavailable() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      if (waiting)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Text(
            t(
              'This work is available only as one complete download. It opens here when the download finishes.',
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        )
      else
        RetryPanel(problem!, () => open(chapter, passage: found)),
      PackTile(
        files: files,
        pack: edition.uses.contains(LibraryUse.chapters)
            ? LibraryPack.reading('${edition.id}/${chapter.id}', [chapter])
            : LibraryPack.reading(edition.id, edition.chapters),
        title: edition.uses.contains(LibraryUse.chapters)
            ? chapter.title
            : edition.title,
      ),
      if (!waiting)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Text(
            t(
              'Your place is saved. Download this to keep reading without a connection.',
            ),
          ),
        ),
      OutlinedButton(
        onPressed: () => contents(BookTab.contents),
        child: Text(t('Contents')),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final record = this.record;
    final theme = libraryTheme(context, type.paper);
    final marked =
        document != null &&
        record.bookmarks.containsKey(passageKey(chapter.id, here));
    final session =
        !lesson && shelf.counts && !shelf.sessionDone(edition, chapter.id);
    final volume = edition.volumes[chapter.volume];
    final small = theme.textTheme.bodySmall;
    final body = document == null
        ? problem == null
              ? const Center(child: CircularProgressIndicator())
              : unavailable()
        : NotificationListener<Notification>(
            onNotification: scrolled,
            child: ListenableBuilder(
              listenable: arabicScript,
              builder: (context, _) => SingleChildScrollView(
                key: ValueKey(ticket),
                controller: scroll,
                padding: EdgeInsets.symmetric(
                  horizontal: type.inset,
                  vertical: 18,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          [edition.title, ?volume.title].join(' · '),
                          textDirection: bookDirection(edition.language),
                          style: small,
                        ),
                        Semantics(
                          header: true,
                          child: Text(
                            document!.copy.title,
                            textDirection: bookDirection(edition.language),
                            style: theme.textTheme.headlineSmall,
                          ),
                        ),
                        Text(
                          [
                            t(edition.format.label),
                            edition.author,
                            t('About {v0}', [
                              interfaceDuration(context, chapter.minutes * 60),
                            ]),
                          ].join(' · '),
                          style: small,
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            icon: const Icon(Icons.info_outline, size: 18),
                            label: Text(
                              t(
                                lesson
                                    ? 'About this lesson'
                                    : 'About this book',
                              ),
                            ),
                            onPressed: () => aboutEdition(context, edition),
                          ),
                        ),
                        if (damaged)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Text(
                                t(
                                  'Your saved notes and place for this book could not be opened. They have not been changed.',
                                ),
                              ),
                            ),
                          ),
                        if (chapter.audio case final audio?)
                          ChapterAudio(
                            key: ValueKey('audio-${chapter.id}'),
                            files: files,
                            audio: audio,
                            createPlayer: widget.createPlayer,
                          ),
                        const SizedBox(height: 10),
                        ...passages(record),
                        ending(context, record),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
    return PopScope(
      canPop: !full,
      onPopInvokedWithResult: (popped, _) {
        if (popped) {
          unawaited(remember());
        } else {
          fullScreen(false);
        }
      },
      child: Theme(
        data: theme,
        child: Scaffold(
          appBar: full
              ? null
              : AppBar(
                  title: Text(chapter.title),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(3),
                    child: ValueListenableBuilder(
                      valueListenable: progress,
                      builder: (_, value, _) => ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 3,
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(
                      tooltip: t(marked ? 'Remove bookmark' : 'Bookmark'),
                      icon: Icon(
                        marked ? Icons.bookmark : Icons.bookmark_border,
                      ),
                      onPressed: document == null ? null : () => bookmark(here),
                    ),
                    IconButton(
                      tooltip: t('Reading options'),
                      icon: const Icon(Icons.text_fields),
                      onPressed: () => showReadingOptions(context, shelf),
                    ),
                    PopupMenuButton<String>(
                      onSelected: menu,
                      itemBuilder: (_) => [
                        for (final (id, label) in [
                          ('full', 'Full screen'),
                          ('search', lesson ? 'Search' : 'Search this book'),
                          ('marks', 'Bookmarks and notes'),
                          ('downloads', 'Downloads'),
                          if (session)
                            ('session', 'Finish this reading session'),
                          (
                            'about',
                            lesson ? 'About this lesson' : 'About this book',
                          ),
                          ('report', 'Report an issue'),
                        ])
                          PopupMenuItem(value: id, child: Text(t(label))),
                      ],
                    ),
                  ],
                ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
          floatingActionButton: full
              ? FloatingActionButton.small(
                  tooltip: t('Exit full screen'),
                  onPressed: () => fullScreen(false),
                  child: const Icon(Icons.fullscreen_exit),
                )
              : null,
          body: SafeArea(bottom: full, child: body),
          bottomNavigationBar: full
              ? null
              : SafeArea(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: t(
                          lesson ? 'Previous lesson' : 'Previous chapter',
                        ),
                        icon: const Icon(Icons.chevron_left),
                        onPressed: beside(-1) == null
                            ? null
                            : () => open(beside(-1)!),
                      ),
                      Flexible(
                        child: TextButton.icon(
                          icon: const Icon(Icons.toc),
                          label: Text(
                            '${t('Contents')} · ${edition.chapters.indexOf(chapter) + 1} / ${edition.chapters.length}',
                          ),
                          onPressed: () => contents(BookTab.contents),
                        ),
                      ),
                      IconButton(
                        tooltip: t(lesson ? 'Next lesson' : 'Next chapter'),
                        icon: const Icon(Icons.chevron_right),
                        onPressed: beside(1) == null
                            ? null
                            : () => open(beside(1)!),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// The next person in the same collection with an edition in this language.
(LibraryEdition, String)? nextBiography(
  LibraryShelf shelf,
  LibraryCatalog catalog,
  LibraryEdition edition,
  String subject,
) {
  final order = switch (edition.area) {
    LibraryArea.prophets => [for (final p in prophets) p.id],
    LibraryArea.sahaba => [for (final p in catalog.people) p.id],
    _ => const <String>[],
  };
  final at = order.indexOf(subject);
  if (at < 0) return null;
  for (final id in order.skip(at + 1)) {
    final next = shelf.preferred(
      catalog,
      edition.area,
      edition.language,
      subject: id,
    );
    if (next != null) return (next, id);
  }
  return null;
}

/// The cited Arabic verses, with a choice of how to explore them. True opens
/// translations and Tafsir. False opens the Quran reader.
class _VerseSheet extends StatelessWidget {
  const _VerseSheet(this.reference, this.verses);
  final LibraryReference reference;
  final (int, int, int) verses;

  @override
  Widget build(BuildContext context) {
    final (surah, from, to) = verses;
    String t(String text) => interfaceText(context, text);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .75,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${surahTitle(context, Quran.getSurah(surah))} · $surah:$from${to == from ? '' : '–$to'}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                t(
                  reference.role == ReferenceRole.cited
                      ? 'Cited by the author'
                      : 'Related passages, reviewed separately from the book',
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (int verse = from; verse <= to; verse++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            Quran.getVerse(
                              surahNumber: surah,
                              verseNumber: verse,
                            ).text,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontFamily: 'Uthmanic',
                              fontSize: 25,
                              height: 1.9,
                              color: Theme.of(context).colorScheme.onSurface,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, false),
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(t('Open in the Quran')),
              ),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, true),
                icon: const Icon(Icons.school_outlined),
                label: Text(t('Translation and Tafsir')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showReadingOptions(BuildContext context, LibraryShelf shelf) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReadingOptions(shelf),
    );

class _ReadingOptions extends StatelessWidget {
  const _ReadingOptions(this.shelf);
  final LibraryShelf shelf;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: shelf,
    builder: (context, _) {
      String t(String text) => interfaceText(context, text);
      final settings = shelf.settings, type = settings.type;
      void change(LibraryType next) =>
          keepChange(context, () => shelf.configure((s) => s.copy(type: next)));
      Widget choices<T>(
        String title,
        List<(T, String)> options,
        T current,
        ValueChanged<T> pick,
      ) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(t(title), style: Theme.of(context).textTheme.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in options)
                ChoiceChip(
                  label: Text(t(label)),
                  selected: value == current,
                  onSelected: (_) => pick(value),
                ),
            ],
          ),
        ],
      );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Reading options'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Row(
                children: [
                  Expanded(child: Text(t('Text size'))),
                  IconButton(
                    tooltip: t('Smaller text'),
                    icon: const Icon(Icons.text_decrease),
                    onPressed: type.size <= LibraryType.sizes.$1
                        ? null
                        : () => change(type.copy(size: type.size - 1)),
                  ),
                  Text('${17 + type.size * 2}'),
                  IconButton(
                    tooltip: t('Larger text'),
                    icon: const Icon(Icons.text_increase),
                    onPressed: type.size >= LibraryType.sizes.$2
                        ? null
                        : () => change(type.copy(size: type.size + 1)),
                  ),
                ],
              ),
              choices(
                'Line spacing',
                const [
                  (0, 'Compact'),
                  (1, 'Normal'),
                  (2, 'Relaxed'),
                  (3, 'Wide'),
                ],
                type.spacing,
                (v) => change(type.copy(spacing: v)),
              ),
              choices(
                'Margins',
                const [(0, 'Narrow'), (1, 'Normal'), (2, 'Wide')],
                type.margin,
                (v) => change(type.copy(margin: v)),
              ),
              choices(
                'Reading theme',
                [for (final p in LibraryPaper.values) (p, p.label)],
                type.paper,
                (v) => change(type.copy(paper: v)),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(t('Open Quran and Hadith references')),
                subtitle: Text(
                  t("The author's printed citations stay visible either way."),
                ),
                value: settings.links,
                onChanged: (value) => keepChange(
                  context,
                  () => shelf.configure((s) => s.copy(links: value)),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
