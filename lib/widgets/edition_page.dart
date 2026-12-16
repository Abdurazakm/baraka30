import 'package:flutter/material.dart';

/// One rectangle per printed line segment. Coordinates are fractions of
/// the complete uncropped scan, including the margins.
class VerseRegion {
  final String reference;
  final Rect bounds;
  const VerseRegion(this.reference, this.bounds);
}

class EditionPage extends StatelessWidget {
  final String edition;
  final int number;
  final double aspectRatio;
  final Widget artwork;
  final List<VerseRegion> regions;
  final String? highlighted;
  final bool zoom;
  final ValueChanged<String>? options;
  final Set<String> highlights;
  const EditionPage({
    super.key,
    required this.edition,
    required this.number,
    required this.aspectRatio,
    required this.artwork,
    required this.regions,
    this.highlighted,
    this.zoom = false,
    this.options,
    this.highlights = const {},
  });

  @override
  Widget build(BuildContext context) {
    if (edition.trim().isEmpty ||
        number < 1 ||
        number > 604 ||
        !aspectRatio.isFinite ||
        aspectRatio <= 0 ||
        regions.isEmpty ||
        regions.any(
          (r) =>
              r.bounds.isEmpty ||
              !r.bounds.isFinite ||
              r.bounds.left < 0 ||
              r.bounds.top < 0 ||
              r.bounds.right > 1 ||
              r.bounds.bottom > 1,
        )) {
      throw const FormatException('Invalid edition or page geometry');
    }
    final paper = LayoutBuilder(
      builder: (context, size) => Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(child: artwork),
          for (final r in regions)
            Positioned(
              left: r.bounds.left * size.maxWidth,
              top: r.bounds.top * size.maxHeight,
              width: r.bounds.width * size.maxWidth,
              height: r.bounds.height * size.maxHeight,
              child: Semantics(
                button: true,
                label: r.reference,
                selected: highlighted == r.reference,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: options == null
                      ? null
                      : () => options!(r.reference),
                  child: ColoredBox(
                    color: highlighted == r.reference
                        ? const Color(0x44008055)
                        : highlights.contains(r.reference)
                        ? const Color(0x33FFB300)
                        : Colors.transparent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Center(
      child: AspectRatio(
        aspectRatio: aspectRatio,
        child: zoom
            ? InteractiveViewer(
                key: ValueKey('$edition/$number'),
                maxScale: 5,
                child: paper,
              )
            : paper,
      ),
    );
  }
}

class CommentaryPassage {
  final String edition, language, source, text;
  final int surah, first, last;
  const CommentaryPassage({
    required this.edition,
    required this.language,
    required this.source,
    required this.text,
    required this.surah,
    required this.first,
    required this.last,
  });
}

/// Supply only a reviewed, edition-specific collection. Never infer commentary
/// from the verse translation when a range or language is unavailable.
CommentaryPassage? commentaryFor(
  Iterable<CommentaryPassage> collection,
  String edition,
  String language,
  int surah,
  int verse,
) {
  final matches = collection.where(
    (p) =>
        p.edition == edition &&
        p.language == language &&
        p.surah == surah &&
        p.first <= verse &&
        p.last >= verse,
  );
  if (matches.length != 1) return null;
  final result = matches.single;
  if (result.source.trim().isEmpty || result.text.trim().isEmpty) return null;
  return result;
}
