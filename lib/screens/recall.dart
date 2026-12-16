import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'azkar_screen.dart';

/// Compare a typed cue with the start of the selected passage. Normalization
/// affects only matching, never the Arabic displayed to the reader.
int matchingWords(String input, String passage) {
  List<String> tokens(String s) => s
      .split(RegExp(r'\s+'))
      .map(
        (w) => w
            .replaceAll(RegExp(r'[\u0640\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
            .replaceAll('ٱ', 'ا'),
      )
      .where((w) => w.isNotEmpty)
      .toList();
  final a = tokens(input), b = tokens(passage);
  int n = 0;
  while (n < a.length && n < b.length && a[n] == b[n]) {
    n++;
  }
  return n;
}

class RecallScreen extends StatefulWidget {
  final String reference, arabic;
  const RecallScreen({
    super.key,
    required this.reference,
    required this.arabic,
  });
  @override
  State<RecallScreen> createState() => _RecallState();
}

class _RecallState extends State<RecallScreen> {
  final input = TextEditingController();
  bool show = false;
  int? matched;
  int hints = 0;
  late final wordsOfVerse = widget.arabic.trim().split(RegExp(r'\s+'));
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    return Scaffold(
      appBar: AppBar(title: Text(widget.reference)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              t('Practice from memory', 'በቃል ይለማመዱ'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              t(
                'Read aloud on your own or type the opening words. The app never records audio or saves your answer.',
                'በራስዎ ያንብቡ ወይም መጀመሪያዎቹን ቃላት ይጻፉ። መተግበሪያው ድምፅንም ሆነ መልስዎን አያስቀምጥም።',
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: input,
              textDirection: TextDirection.rtl,
              minLines: 2,
              maxLines: 6,
              maxLength: 1500,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              onChanged: (_) => setState(() {
                matched = null;
                show = false;
              }),
              decoration: InputDecoration(
                labelText: t('Arabic · optional', 'ዐረብኛ · አማራጭ'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (!show) ...[
              if (hints > 0)
                SelectableText(
                  wordsOfVerse.take(hints).join(' '),
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'Uthmanic',
                    fontSize: 27,
                    height: 1.8,
                  ),
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: hints >= wordsOfVerse.length
                        ? null
                        : () => setState(() => hints++),
                    icon: const Icon(Icons.lightbulb_outline),
                    label: Text(t('Show one more word', 'ተጨማሪ ቃል አሳይ')),
                  ),
                  if (hints > 0)
                    TextButton(
                      onPressed: () => setState(() => hints = 0),
                      child: Text(t('Hide hints', 'ፍንጮችን ደብቅ')),
                    ),
                ],
              ),
            ],
            FilledButton.icon(
              icon: const Icon(Icons.menu_book),
              onPressed: () {
                FocusScope.of(context).unfocus();
                setState(() {
                  show = true;
                  matched = input.text.trim().isEmpty
                      ? null
                      : matchingWords(input.text, widget.arabic);
                });
              },
              label: Text(t('Show and compare', 'አሳይ እና አወዳድር')),
            ),
            if (show) ...[
              if (matched != null)
                Text(
                  t(
                    interfaceText(context, "Matching opening words · {v0}", [
                      matched,
                    ]),
                    'የተዛመዱ የመጀመሪያ ቃላት · $matched',
                  ),
                ),
              Text(
                t(
                  'Text matching ignores some marks. It cannot judge recitation. Ask a teacher if unsure.',
                  'የጽሑፍ ንጽጽሩ አንዳንድ ምልክቶችን አያካትትም። አነባበብን አይገመግምም። አስተማሪ ያማክሩ።',
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(
                    widget.arabic,
                    textDirection: TextDirection.rtl,
                    style: const TextStyle(
                      fontFamily: 'Uthmanic',
                      fontSize: 28,
                      height: 1.8,
                    ),
                  ),
                ),
              ),
            ],
            TextButton.icon(
              onPressed: () {
                input.clear();
                hints = 0;
                setState(() {
                  show = false;
                  matched = null;
                });
              },
              icon: const Icon(Icons.refresh),
              label: Text(t('Clear and retry', 'አጽዳና እንደገና ሞክር')),
            ),
          ],
        ),
      ),
    );
  }
}
