import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import '../adhkar/reader_focus.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'dwell.dart';
import 'plan.dart';
import 'store.dart';
import 'folio_index.dart';
import 'folios.dart';
import 'journey.dart';

class ReaderOptions extends StatefulWidget {
  const ReaderOptions(this.store, {super.key, this.page});
  final int? page;
  final KhatmahStore store;
  @override
  State<ReaderOptions> createState() => _ReaderOptionsState();
}

class _ReaderOptionsState extends State<ReaderOptions> {
  late final prefs = widget.store.prefs;
  late String layout = prefs.getString('reader.layout') ?? 'madani';
  late double size = prefs.getDouble('reader.large') ?? 30;
  late bool contrast = prefs.getBool('reader.contrast') ?? false;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(interfaceText(context, "Mushaf & text"))),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            interfaceText(
              context,
              "Choose the reader used by the planner and reading reminders.",
            ),
          ),
          for (final e in const {
            'madani': (
              'Madani · 604 pages',
              'Original printed pages with zoom',
            ),
            'text': (
              'Madani · adjustable text',
              '604 pages with selectable text and screen reader labels',
            ),
            'indo': (
              'Indo-Pak · 610 pages',
              '15-line edition page boundaries with reflowed Arabic text',
            ),
          }.entries)
            Card(
              child: ListTile(
                leading: Icon(
                  layout == e.key
                      ? Icons.radio_button_checked
                      : Icons.circle_outlined,
                ),
                title: Text(e.value.$1),
                subtitle: Text(e.value.$2),
                onTap: () async {
                  await prefs.setString('reader.layout', e.key);
                  if (mounted) setState(() => layout = e.key);
                },
              ),
            ),
          Text(
            interfaceText(
              context,
              "Targets and print logs use 604 Madani pages. Indo-Pak progress converts by verse. A split page counts only when all its parts have been read. The text reader uses the app’s Arabic text and numbering.",
            ),
          ),
          if (layout != 'madani') ...[
            const SizedBox(height: 16),
            Text(interfaceText(context, "Arabic size · {v0}", [size.round()])),
            Slider(
              min: 22,
              max: 52,
              divisions: 15,
              value: size,
              onChanged: (n) => setState(() => size = n),
              onChangeEnd: (n) => prefs.setDouble('reader.large', n),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(interfaceText(context, "High contrast")),
              value: contrast,
              onChanged: (v) {
                prefs.setBool('reader.contrast', v);
                setState(() => contrast = v);
              },
            ),
            FilledButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => TextReader(
                    widget.store,
                    widget.page ??
                        KhatmahPlan.number(widget.store.plan.resumeId),
                  ),
                ),
              ),
              child: Text(interfaceText(context, "Open text reader")),
            ),
            Text(
              interfaceText(
                context,
                "Scroll through the page and let it settle. The minimum time starts at the end. Tap the bookmark beside an Ayah to resume there.",
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            interfaceText(
              context,
              "Indo-Pak pagination · DigitalKhatt, MIT license. The opening chapter uses the numbering in the bundled Madani text.",
            ),
          ),
        ],
      ),
    ),
  );
}

class TextReader extends StatefulWidget {
  const TextReader(this.db, this.initial, {super.key});
  final KhatmahStore db;
  final int initial;
  @override
  State<TextReader> createState() => _TextReaderState();
}

class _TextReaderState extends State<TextReader> with ReaderFocus<TextReader> {
  KhatmahStore get db => widget.db;
  late final prefs = db.prefs;
  late final bool indo = prefs.getString('reader.layout') == 'indo';
  late final starts = indo ? indoStarts : madaniStarts;
  late final size = prefs.getDouble('reader.large') ?? 30;
  late int offset = db.plan.offset;
  late int page = widget.initial;
  final scroll = ScrollController();
  final moving = ValueNotifier(false);
  final anchor = GlobalKey();
  int? opening;
  bool settled = false;
  int? get folio => indo ? offset ~/ 604 * 610 + page : null;
  int get id => indo
      ? pagesForFolio(folio!).firstWhere(
          (v) => v >= db.plan.first && !db.plan.pages.containsKey(v),
          orElse: () => pagesForFolio(folio!).last,
        )
      : offset + page;
  @override
  void initState() {
    super.initState();
    opening = ordinal(db.plan.partial[offset + widget.initial]);
    if (indo) {
      final pages = foliosFor(offset + widget.initial);
      page = opening != null
          ? pageForOrdinal(starts, opening!)
          : ((pages.firstWhere(
                          (n) => !db.plan.folios.contains(n),
                          orElse: () => pages.first,
                        ) -
                        1) %
                    610 +
                1);
    }
    scroll.addListener(check);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (anchor.currentContext case final ctx?) Scrollable.ensureVisible(ctx);
      check();
    });
  }

  void check() {
    if (!mounted ||
        !scroll.hasClients ||
        !scroll.position.hasContentDimensions) {
      return;
    }
    final atEnd = scroll.position.extentAfter < 1;
    if (atEnd != settled) setState(() => settled = atEnd);
  }

  void turn(int step) {
    final next = page + step;
    if (next < 1 || next >= starts.length) return;
    moving.value = true;
    setState(() {
      page = next;
      offset = db.plan.offset;
      settled = false;
      opening = null;
    });
    scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        moving.value = false;
        check();
      }
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    moving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final high = prefs.getBool('reader.contrast') ?? false;
    final scale = Theme.of(context);
    final ink = high ? Colors.black : scale.colorScheme.onSurface;
    return Scaffold(
      backgroundColor: high ? Colors.white : null,
      appBar: AppBar(
        title: Text(
          '${indo ? "Indo-Pak" : "Madani"} · $page / ${starts.length - 1}',
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Row(
          children: [
            IconButton(
              onPressed: page > 1 ? () => turn(-1) : null,
              tooltip: interfaceText(context, "Previous page"),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: db,
                builder: (context, _) {
                  final completed = indo
                      ? db.plan.folios.contains(folio)
                      : db.plan.pages.containsKey(id);
                  return Text(
                    completed
                        ? interfaceText(context, "Page recorded")
                        : db.paused
                        ? 'Plan paused'
                        : !settled
                        ? 'Scroll to the end to start timing'
                        : 'Minimum ${db.minimumSeconds} seconds',
                    style: TextStyle(color: ink),
                    textAlign: TextAlign.center,
                  );
                },
              ),
            ),
            IconButton(
              onPressed: page < starts.length - 1 ? () => turn(1) : null,
              tooltip: interfaceText(context, "Next page"),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ReadingDwell(
          key: ValueKey((page, offset)),
          store: db,
          id: id,
          folio: folio,
          dragging: moving,
          active: settled,
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification) moving.value = true;
              if (n is ScrollEndNotification) {
                moving.value = false;
                check();
              }
              return false;
            },
            child: SingleChildScrollView(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = starts[page - 1]; i < starts[page]; i++)
                    verse(i, ink, high),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget verse(int i, Color ink, bool high) {
    final (s, a) = verseAt(i);
    final key = '$s:$a';
    final pageId = offset + pageForOrdinal(madaniStarts, i);
    final text = Quran.getVerse(surahNumber: s, verseNumber: a).text;
    return ListenableBuilder(
      key: i == opening ? anchor : null,
      listenable: db,
      builder: (context, _) {
        final marked = db.plan.partial[pageId] == key;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: ink.withValues(alpha: .2)),
              right: BorderSide(
                color: marked ? ink : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${Quran.getSurah(s).nameEnglish} · $key',
                      style: TextStyle(color: ink, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    tooltip: interfaceText(context, "Reflect on {v0}", [key]),
                    onPressed: () =>
                        reflect(context, db, DateTime.now(), verse: key),
                    icon: Icon(Icons.edit_note, color: ink),
                  ),
                  IconButton(
                    tooltip: marked
                        ? interfaceText(context, "Remove resume point")
                        : interfaceText(context, "Resume at {v0}", [key]),
                    onPressed:
                        db.plan.pages.containsKey(pageId) ||
                            pageId < db.plan.first
                        ? null
                        : () async {
                            await db.progressAt(pageId, marked ? null : key);
                            if (mounted) setState(() => settled = false);
                          },
                    icon: Icon(
                      marked ? Icons.bookmark : Icons.bookmark_outline,
                      color: ink,
                    ),
                  ),
                ],
              ),
              Semantics(
                label: '$key. $text',
                excludeSemantics: true,
                child: SelectableText(
                  text,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    color: ink,
                    fontSize: size,
                    fontFamily: prefs.getString('ui.script') ?? 'Amiri',
                    height: 1.85,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
