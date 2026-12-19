import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../appearance.dart';
import '../../services/interface_text.dart';
import 'document.dart';
import 'record.dart';
import 'widgets.dart' show bookDirection;

/// What a reader can do with the words in front of them.
class PassageActions {
  const PassageActions({
    required this.highlight,
    required this.note,
    required this.bookmark,
    required this.more,
    required this.reference,
  });

  /// Start and text of the selected words.
  final void Function(int start, String text) highlight;
  final VoidCallback note, bookmark, more;
  final ValueChanged<LibraryReference> reference;
}

/// One published passage. The author's words are shown exactly as supplied.
/// Marks, notes and labels are drawn around them.
class PassageText extends StatelessWidget {
  const PassageText({
    super.key,
    required this.passage,
    required this.footnotes,
    required this.type,
    required this.language,
    required this.actions,
    this.step,
    this.marks = const [],
    this.note,
    this.bookmarked = false,
    this.found = false,
    this.links = true,
    this.image,
  });

  final LibraryPassage passage;
  final Map<String, LibraryFootnote> footnotes;
  final LibraryType type;
  final String language;
  final PassageActions actions;

  /// The printed order of a step in its sequence.
  final int? step;
  final List<LibraryHighlight> marks;
  final LibraryNote? note;
  final bool bookmarked, found, links;
  final Future<Uint8List>? image;

  String get _code => passage.language ?? language;
  bool get _arabic => _code == 'ar';
  TextDirection get direction => bookDirection(_code);

  static String? kindLabel(PassageKind kind) => switch (kind) {
    PassageKind.example => 'Example',
    PassageKind.mistake => 'Common mistake',
    PassageKind.view => 'A documented scholarly view',
    _ => null,
  };

  TextStyle _style(BuildContext context) {
    final heading = passage.kind == PassageKind.heading;
    // The app's own text size is already part of every text on the screen.
    final size = 17.0 + type.size * 2 + (_arabic ? 4 : 0);
    return TextStyle(
      fontSize: heading ? size * 1.25 : size,
      height: (heading ? 1.35 : type.leading) + (_arabic ? .15 : 0),
      fontWeight: heading ? FontWeight.w700 : FontWeight.w400,
      fontFamily: _arabic ? arabicScript.value : null,
      color: Theme.of(context).colorScheme.onSurface,
    );
  }

  List<TextSpan> _spans(BuildContext context) {
    final ranges = [for (final mark in marks) ?mark.within(passage.text)]
      ..sort((a, b) => a.$1.compareTo(b.$1));
    final colour = Theme.of(context).colorScheme.tertiaryContainer;
    final result = <TextSpan>[];
    var at = 0;
    for (final (start, end) in ranges) {
      if (end <= at) continue;
      final from = start < at ? at : start;
      if (from > at) {
        result.add(TextSpan(text: passage.text.substring(at, from)));
      }
      result.add(
        TextSpan(
          text: passage.text.substring(from, end),
          style: TextStyle(
            backgroundColor: colour,
            color: Theme.of(context).colorScheme.onTertiaryContainer,
          ),
        ),
      );
      at = end;
    }
    result.add(TextSpan(text: passage.text.substring(at)));
    return result;
  }

  Widget _text(BuildContext context) {
    String t(String text) => interfaceText(context, text);
    return Semantics(
      header: passage.kind == PassageKind.heading,
      customSemanticsActions: {
        CustomSemanticsAction(label: t('Passage options')): actions.more,
      },
      child: SelectableText.rich(
        TextSpan(children: _spans(context)),
        style: _style(context),
        textDirection: direction,
        textScaler: MediaQuery.textScalerOf(context),
        contextMenuBuilder: (_, field) {
          final value = field.textEditingValue;
          final range = value.selection;
          return AdaptiveTextSelectionToolbar.buttonItems(
            anchors: field.contextMenuAnchors,
            buttonItems: [
              if (range.isValid && !range.isCollapsed)
                ContextMenuButtonItem(
                  label: t('Highlight'),
                  onPressed: () {
                    field.hideToolbar();
                    actions.highlight(
                      range.start,
                      range.textInside(value.text),
                    );
                  },
                ),
              ContextMenuButtonItem(
                label: t('Add note'),
                onPressed: () {
                  field.hideToolbar();
                  actions.note();
                },
              ),
              ContextMenuButtonItem(
                label: t(bookmarked ? 'Remove bookmark' : 'Bookmark'),
                onPressed: () {
                  field.hideToolbar();
                  actions.bookmark();
                },
              ),
              ...field.contextMenuButtonItems,
            ],
          );
        },
      ),
    );
  }

  Widget _picture(BuildContext context) => FutureBuilder(
    future: image,
    builder: (context, snapshot) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (snapshot.data case final bytes?)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.memory(
              bytes,
              semanticLabel: passage.text,
              errorBuilder: (_, _, _) =>
                  const Icon(Icons.image_not_supported_outlined),
            ),
          )
        else
          const SizedBox(height: 120, child: Icon(Icons.image_outlined)),
        ExcludeSemantics(
          excluding: snapshot.hasData,
          child: Text(
            passage.text,
            textDirection: direction,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
        if (passage.credit case final credit?)
          Text(credit, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  Widget _references(BuildContext context) {
    final cited = passage.references.where(
      (r) => r.role == ReferenceRole.cited,
    );
    final related = passage.references.where(
      (r) => r.role == ReferenceRole.related,
    );
    final small = Theme.of(context).textTheme.bodySmall;
    Widget row(Iterable<LibraryReference> refs) => Wrap(
      spacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final ref in refs)
          if (links && ref.opens)
            TextButton.icon(
              icon: Icon(
                ref.verses != null
                    ? Icons.menu_book_outlined
                    : Icons.library_books_outlined,
                size: 16,
              ),
              label: Text(ref.printed),
              onPressed: () => actions.reference(ref),
            )
          else
            // A printed citation stays visible with links turned off.
            Text(ref.printed, style: small),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (cited.isNotEmpty) row(cited),
        if (links && related.isNotEmpty) ...[
          Text(
            interfaceText(
              context,
              'Related passages, reviewed separately from the book',
            ),
            style: small,
          ),
          row(related),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final small = Theme.of(context).textTheme.bodySmall;
    final label = kindLabel(passage.kind);
    final title = [
      if (label != null) interfaceText(context, label),
      // The tile of a detail already carries its label.
      if (passage.kind != PassageKind.detail) ?passage.label,
    ].join(' · ');
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: colors.primary),
            ),
          ),
        if (passage.kind == PassageKind.image)
          _picture(context)
        else
          _text(context),
        for (final id in passage.notes)
          if (footnotes[id] case final footnote?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${footnote.mark} ${footnote.text}',
                textDirection: direction,
                style: small?.copyWith(height: 1.5),
              ),
            ),
        if (passage.references.isNotEmpty) _references(context),
        if (bookmarked || note != null)
          // The reader's own words follow the language of the app.
          Directionality(
            textDirection: Directionality.of(context),
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    note == null
                        ? Icons.bookmark
                        : Icons.sticky_note_2_outlined,
                    size: 18,
                    color: colors.primary,
                    semanticLabel: interfaceText(
                      context,
                      note == null ? 'Bookmark' : 'Personal note',
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (note case final note?)
                    Expanded(
                      child: InkWell(
                        onTap: actions.note,
                        child: Text(note.text, style: small),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
    Widget shape(Widget child) => switch (passage.kind) {
      PassageKind.quote => Container(
        padding: const EdgeInsetsDirectional.only(start: 14),
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: colors.primary, width: 3),
          ),
        ),
        child: child,
      ),
      PassageKind.step => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 15,
            backgroundColor: colors.primaryContainer,
            child: FittedBox(
              child: Text(
                '$step',
                style: TextStyle(color: colors.onPrimaryContainer),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
      PassageKind.example ||
      PassageKind.mistake ||
      PassageKind.view => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colors.primaryContainer.withValues(alpha: .35),
          borderRadius: BorderRadius.circular(14),
        ),
        child: child,
      ),
      PassageKind.detail => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        initiallyExpanded: found || marks.isNotEmpty || note != null,
        title: Text(passage.label ?? interfaceText(context, 'More detail')),
        childrenPadding: const EdgeInsets.only(bottom: 8),
        children: [child],
      ),
      _ => child,
    };
    return Container(
      padding: EdgeInsets.only(
        top: passage.kind == PassageKind.heading ? 14 : 0,
        bottom: 16,
      ),
      decoration: found
          ? BoxDecoration(
              color: colors.secondaryContainer.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      // Bars, step numbers and references sit on the side the book reads from.
      child: Directionality(textDirection: direction, child: shape(body)),
    );
  }
}
