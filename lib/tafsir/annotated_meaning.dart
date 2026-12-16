import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'models.dart';
import 'repository.dart';
import '../screens/azkar_screen.dart';

/// Optional, explicitly requested edition. Never merged with bundled wording.
class AnnotatedMeaning extends StatefulWidget {
  const AnnotatedMeaning({
    super.key,
    required this.repository,
    required this.ayah,
    required this.amharic,
    required this.style,
  });
  final TafsirRepository repository;
  final Ayah ayah;
  final bool amharic;
  final TextStyle style;
  @override
  State<AnnotatedMeaning> createState() => _AnnotatedState();
}

class _AnnotatedState extends State<AnnotatedMeaning> {
  Future<Meaning>? pending;
  void read() => setState(
    () => pending = widget.repository.annotated(
      widget.ayah,
      amharic: widget.amharic,
    ),
  );
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final attribution = widget.amharic
        ? 'Muhammad Sadiq · 1.1.2'
        : 'Noor International Center · 1.1.2';
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(t('Another translation & notes', 'ተጨማሪ ትርጉምና ማብራሪያ')),
      subtitle: Text(interfaceText(context, "QuranEnc · {v0}", [attribution])),
      onExpansionChanged: (open) {
        if (open && pending == null) read();
      },
      children: [
        FutureBuilder(
          future: pending,
          builder: (_, snapshot) {
            if (snapshot.hasError) {
              return TextButton(
                onPressed: read,
                child: Text(t('Unavailable · Retry', 'አይገኝም · እንደገና ሞክር')),
              );
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final value = snapshot.requireData;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SelectableText(value.text, style: widget.style),
                if (value.notes.isNotEmpty) ...[
                  const Divider(height: 28),
                  SelectableText(
                    value.notes,
                    style: widget.style.copyWith(
                      fontSize: widget.style.fontSize! - 1,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
              ],
            );
          },
        ),
      ],
    );
  }
}
