import 'package:flutter/material.dart';
import 'models.dart';

class SourcePill extends StatelessWidget {
  const SourcePill(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        margin: const EdgeInsets.only(top: 4, bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: c.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: c.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}

class Prose extends StatelessWidget {
  const Prose(
    this.text,
    this.size, {
    super.key,
    this.rtl = false,
    this.heading = false,
  });
  final String text;
  final double size;
  final bool rtl, heading;
  static final _arabic = RegExp(r'^[^a-zA-Z\u0600-\u06ff]*[\u0600-\u06ff]');
  @override
  Widget build(BuildContext context) {
    final isArabic = _arabic.hasMatch(text);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SelectableText(
        text,
        textDirection: rtl || isArabic ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(
          fontFamily: isArabic ? 'Amiri' : null,
          fontSize: size + (isArabic ? 4 : 0),
          height: isArabic ? 1.85 : 1.65,
          color: heading
              ? theme.colorScheme.primary
              : theme.colorScheme.onSurface,
          fontWeight: heading ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}

final _sourceHeading = RegExp(
  r'^(?:القول في|قَوْلُهُ|مسألة|المسألة|التوجيهات|الوقفات التدبرية|العمل بالآيات|معاني الكلمات|The (?:Meaning|Virtue|Reason|Ruling|Explanation|Story)|Chapter |Section )',
);

/// Each item is a direct child of the scrolling list. A long commentary
/// costs only the layout of the visible paragraphs and viewport cache.
Iterable<Widget> readingBlocks(Reading reading, double size) sync* {
  var part = 0;
  var length = 0;
  for (final text in reading.paragraphs) {
    final heading = text.length < 180 && _sourceHeading.hasMatch(text);
    if (length >= 2300 && !heading) {
      yield const Divider(height: 24);
      yield SourcePill('${reading.edition.work} · § ${++part + 1}');
      length = 0;
    }
    if (heading) length = 0;
    length += text.length;
    yield Prose(text, size, rtl: reading.edition.rtl, heading: heading);
  }
}

String sourceFor(Reading reading, Ayah a) {
  final edition = reading.edition;
  return '${edition.title} · ${edition.credit} · ${edition.label} · ${a.surah}:${a.verse}';
}
