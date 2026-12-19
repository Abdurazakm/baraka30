import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/interface_text.dart';
import 'catalog.dart';
import 'files.dart';
import 'reader.dart';
import 'store.dart';
import 'subjects.dart';
import 'widgets.dart';

/// Reviewed events, family links and places. Each record shows its source and
/// how certain it is. Every view has the same information in a plain list.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    super.key,
    required this.shelf,
    required this.files,
    required this.area,
    this.subject,
  });
  final LibraryShelf shelf;
  final LibraryFiles files;
  final LibraryArea area;
  final String? subject;

  List<HistoryRecord> of(HistoryKind kind) => [
    for (final r in files.catalog.history)
      if (r.kind == kind &&
          r.area == area &&
          (subject == null ||
              r.subjects.contains(subject) ||
              r.from == subject ||
              r.to == subject))
        r,
  ];

  @override
  Widget build(BuildContext context) {
    String t(String text) => interfaceText(context, text);
    final places = of(HistoryKind.place);
    Widget list(List<HistoryRecord> rows, [Widget? above]) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(t('There are no reviewed records here yet.')),
          ),
        ?above,
        for (final row in rows) HistoryTile(this, row),
      ],
    );
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('Timeline, family and places')),
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              for (final label in const ['Timeline', 'Family tree', 'Places'])
                Tab(text: t(label)),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              list(of(HistoryKind.event)),
              list(of(HistoryKind.relation)),
              list(
                places,
                places.any((p) => p.latitude != null)
                    ? HistoryMap(places)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _local(BuildContext context, Map<String, String> text) =>
    text[interfaceCode(context)] ?? text['en'] ?? '';

/// English is shown when a reviewed translation is missing, and it says so.
bool _english(BuildContext context, Iterable<Map<String, String>> texts) =>
    texts.any((t) => t.isNotEmpty && !t.containsKey(interfaceCode(context)));

class HistoryTile extends StatelessWidget {
  const HistoryTile(this.screen, this.row, {super.key});
  final HistoryScreen screen;
  final HistoryRecord row;

  @override
  Widget build(BuildContext context) {
    String t(String text, [List<Object?> v = const []]) =>
        interfaceText(context, text, v);
    final text = Theme.of(context).textTheme;
    final catalog = screen.files.catalog;
    String name(String id) {
      final known = subjectName(context, catalog, row.area, id);
      return known.isEmpty ? _local(context, row.names[id] ?? const {}) : known;
    }

    final edition = catalog.edition(row.passage?.edition);
    final date = _local(context, row.dates), note = _local(context, row.notes);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_english(context, [row.titles, row.notes, row.dates]))
              Text(contentLanguage('en'), style: text.labelMedium),
            if (date.isNotEmpty) Text(date, style: text.labelLarge),
            if (row.kind == HistoryKind.relation)
              Text(
                '${name(row.from!)} · ${name(row.to!)}',
                style: text.titleMedium,
              ),
            Text(
              _local(context, row.titles),
              style: row.kind == HistoryKind.relation
                  ? text.bodyLarge
                  : text.titleMedium,
            ),
            if (note.isNotEmpty) Text(note),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: Icon(switch (row.certainty) {
                    Certainty.established => Icons.verified_outlined,
                    Certainty.approximate => Icons.adjust,
                    Certainty.disputed => Icons.forum_outlined,
                    Certainty.unknown => Icons.help_outline,
                  }, size: 18),
                  label: Text(t(row.certainty.label)),
                ),
                if (row.kind == HistoryKind.place && row.latitude == null)
                  Text(t('No location is marked')),
              ],
            ),
            Text(t('Source: {v0}', [row.source]), style: text.bodySmall),
            if (edition?.chapter(row.passage!.chapter) != null)
              TextButton.icon(
                icon: const Icon(Icons.menu_book_outlined),
                label: Text(
                  '${t('Read the related passage')} · ${contentLanguage(edition!.language)}',
                ),
                onPressed: () => openLibraryPage<void>(
                  context,
                  LibraryReader(
                    shelf: screen.shelf,
                    files: screen.files,
                    edition: edition,
                    chapter: row.passage!.chapter,
                    passage: row.passage!.passage,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A plain grid of reviewed coordinates. It draws no coast, border or route,
/// because none of those have been reviewed. Approximate places are rings.
class HistoryMap extends StatefulWidget {
  const HistoryMap(this.places, {super.key});
  final List<HistoryRecord> places;
  @override
  State<HistoryMap> createState() => _HistoryMapState();
}

class _HistoryMapState extends State<HistoryMap> {
  String? selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final marked = [
      for (final p in widget.places)
        if (p.latitude != null) p,
    ];
    final west = marked.map((p) => p.longitude!).reduce(math.min) - 1;
    final east = marked.map((p) => p.longitude!).reduce(math.max) + 1;
    final south = marked.map((p) => p.latitude!).reduce(math.min) - 1;
    final north = marked.map((p) => p.latitude!).reduce(math.max) + 1;
    final at = marked.where((p) => p.id == selected).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          interfaceText(
            context,
            'Relative positions only. North is up. The list below has the same places.',
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 300,
          child: LayoutBuilder(
            // Geography does not mirror in right-to-left languages.
            builder: (context, box) => Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                for (final p in marked)
                  Positioned(
                    left:
                        (p.longitude! - west) /
                        (east - west) *
                        (box.maxWidth - 48),
                    top:
                        (north - p.latitude!) /
                        (north - south) *
                        (box.maxHeight - 48),
                    child: IconButton(
                      tooltip: _local(context, p.titles),
                      icon: Icon(
                        p.certainty == Certainty.established
                            ? Icons.location_on
                            : Icons.radio_button_unchecked,
                        color: p.id == selected
                            ? colors.tertiary
                            : colors.primary,
                      ),
                      onPressed: () => setState(() => selected = p.id),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (at != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                [
                  _local(context, at.titles),
                  if (_english(context, [at.titles])) contentLanguage('en'),
                  interfaceText(context, at.certainty.label),
                ].join(' · '),
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
