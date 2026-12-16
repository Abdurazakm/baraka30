import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../services/app_errors.dart';
import '../services/app_language.dart';
import '../services/seerah_context.dart';
import '../services/review_questions.dart';
import '../services/seerah_progress.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/reading_privacy.dart';
import '../services/offline_books.dart';
import '../services/report_links.dart';
import '../services/study_lessons.dart';
import 'azkar_screen.dart';
import 'hadith_library.dart';
import 'study_screen.dart';

Future<void> reportCorrection(BuildContext context, String ref) async {
  var detail = '';
  final key = 'correction.${DateTime.now().microsecondsSinceEpoch}';
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, refresh) => AlertDialog(
        scrollable: true,
        title: Text(words(context, 'Report an issue', 'ችግር ሪፖርት ያድርጉ')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ref),
            TextField(
              maxLength: 1600,
              minLines: 3,
              maxLines: 6,
              decoration: InputDecoration(
                hintText: interfaceText(
                  context,
                  "Describe the correction and cite your source. Omit personal details.",
                ),
              ),
              onChanged: (v) => refresh(() => detail = v.trim()),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          SaveButton(
            label: words(context, 'Save', 'አስቀምጥ'),
            save: detail.isEmpty
                ? null
                : () async {
                    final p = await SharedPreferences.getInstance();
                    return p.setStringList(key, [ref, detail]);
                  },
          ),
        ],
      ),
    ),
  );
  if (result != true) return;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          words(context, 'Saved in Sources and review', 'በምንጮችና ግምገማ ተቀምጧል'),
        ),
      ),
    );
  }
}

class CorrectionLog extends StatefulWidget {
  const CorrectionLog({super.key});
  @override
  State<CorrectionLog> createState() => _Corrections();
}

class _Corrections extends State<CorrectionLog> {
  late Future<SharedPreferences> storage = SharedPreferences.getInstance();
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: storage,
    builder: (context, s) {
      if (s.hasError) {
        return RetryPanel(
          AppProblem.load,
          () => setState(() {
            storage = SharedPreferences.getInstance();
          }),
        );
      }
      final p = s.data;
      if (p == null) return const SizedBox.shrink();
      final keys =
          p.getKeys().where((k) => k.startsWith('correction.')).toList()
            ..sort();
      return ExpansionTile(
        title: Text(
          '${words(context, "Saved corrections", "የተቀመጡ እርማቶች")} · ${keys.length}',
        ),
        children: [
          if (keys.isEmpty)
            Text(
              interfaceText(
                context,
                "Use the flag in Seerah or Hadith to save a correction here.",
              ),
            ),
          for (final k in keys.reversed)
            Builder(
              builder: (ctx) {
                final row = p.get(k);
                if (row is! List<String> || row.length < 2) {
                  return Text(
                    AppProblem.invalid.message(AppStrings.of(ctx).language),
                  );
                }
                return ListTile(
                  title: Text(row[0]),
                  subtitle: Text(row[1]),
                  leading: IconButton(
                    icon: const Icon(Icons.share_outlined),
                    tooltip: words(context, 'Share', 'አጋራ'),
                    onPressed: () =>
                        shareText(context, 'Baraka · ${row.join("\n")}'),
                  ),
                  trailing: Checkbox(
                    value: row.length > 2,
                    onChanged: (v) async {
                      await p.setStringList(k, [
                        ...row.take(2),
                        if (v == true) 'done',
                      ]);
                      if (mounted) setState(() {});
                    },
                    semanticLabel: interfaceText(context, "Reviewed locally"),
                  ),
                );
              },
            ),
        ],
      );
    },
  );
}

List<String> sourceParts(String raw) {
  final parts = <String>[];
  for (final entry in raw.split(' • ')) {
    final m = RegExp(r'^(Bukhari|Muslim) (\d.*)').firstMatch(entry);
    if (m == null) {
      parts.add(entry);
      continue;
    }
    for (final number in m[2]!.split(', ')) {
      final limits = number.split('–');
      if (limits.length == 1) {
        parts.add('${m[1]} $number');
        continue;
      }
      for (int i = int.parse(limits.first); i <= int.parse(limits.last); i++) {
        parts.add('${m[1]} $i');
      }
    }
  }
  return parts;
}

Future<HadithRecord> _lookup((int, int, Uint8List) input) async {
  final (book, id, bytes) = input;
  final row = parseHadith(book, utf8.decode(bytes))[id - 1];
  if (row.row.first != id) throw const FormatException();
  return row;
}

class ReferenceRow extends StatefulWidget {
  final String ref;
  const ReferenceRow(this.ref, {super.key});
  @override
  State<ReferenceRow> createState() => _Reference();
}

class _Reference extends State<ReferenceRow> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final ref = widget.ref;
    if (ref.startsWith('Quran ')) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(ref),
        trailing: const Icon(Icons.menu_book),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudyScreen(
              initialReference: ref
                  .substring(6)
                  .split('–')
                  .first
                  .split(',')
                  .first,
            ),
          ),
        ),
      );
    }
    if (!RegExp(r'^(Bukhari|Muslim) \d').hasMatch(ref)) {
      return SelectableText(ref);
    }
    final code = ref.toLowerCase().replaceFirst(' ', ':');
    final id = reportLinks[code];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(ref),
      subtitle: Text(
        id == null
            ? interfaceText(context, "Sunnah.com · online")
            : '${words(context, "Offline", "ከመስመር ውጭ")} · #$id',
      ),
      trailing: busy
          ? const SizedBox.square(
              dimension: 22,
              child: CircularProgressIndicator(),
            )
          : Icon(id == null ? Icons.open_in_new : Icons.library_books_outlined),
      onTap: busy
          ? null
          : () async {
              setState(() => busy = true);
              try {
                if (id == null) {
                  if (await studyChannel.invokeMethod<bool>('source', {
                        'text': code,
                      }) !=
                      true) {
                    throw StateError('browser');
                  }
                } else {
                  final book = code.startsWith('bukhari') ? 0 : 1;
                  final bytes = Uint8List.sublistView(
                    await OfflineBooks.load(
                      'assets/data/${hadithFiles[book]}.json',
                    ),
                  );
                  final item = await compute(_lookup, (book, id, bytes));
                  final p = await SharedPreferences.getInstance();
                  if (context.mounted) await openHadith(context, item, p);
                }
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        interfaceText(context, "Could not open {v0}", [ref]),
                      ),
                    ),
                  );
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
    );
  }
}

class StudyQuiz extends StatefulWidget {
  final int id;
  final int language;
  final SharedPreferences prefs;
  final VoidCallback? onRated;
  final Widget? explanation;
  const StudyQuiz(
    this.id,
    this.prefs, {
    super.key,
    this.language = 0,
    this.onRated,
    this.explanation,
  });
  @override
  State<StudyQuiz> createState() => _Quiz();
}

class _Quiz extends State<StudyQuiz> {
  int? answer;
  bool busy = false, showOptions = false, shown = false;
  Future<void> rate(int n) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await SeerahProgress(widget.prefs).rate(widget.id, n == 4);
      if (mounted) {
        setState(() => answer = n);
        widget.onRated?.call();
      }
    } catch (_) {
      if (mounted) showProblem(context, AppProblem.storage);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.id,
        row = widget.language == 0
            ? studies[i]
            : [
                ...studies[i].take(3),
                ...reviewQuestions[i]
                    .skip(widget.language == 1 ? 0 : 3)
                    .take(3),
              ],
        p = widget.prefs;
    final passed = (p.getStringList('seerah.quiz') ?? []).toSet();
    final solved = answer == 4;
    String label(String en, String ar, String am) =>
        studyLabel(context, en, ar, am);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words(context, 'Quick review', 'አጭር ክለሳ'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            Text(row[3], style: Theme.of(context).textTheme.titleMedium),
            if (widget.onRated != null && !showOptions && !shown) ...[
              const SizedBox(height: 12),
              Text(
                label(
                  'Try answering from memory.',
                  'حاول الإجابة من الذاكرة.',
                  'ከትውስታ ለመመለስ ይሞክሩ።',
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => setState(() => shown = true),
                child: Text(label('Show answer', 'أظهر الإجابة', 'መልሱን አሳይ')),
              ),
              TextButton(
                onPressed: () => setState(() => showOptions = true),
                child: Text(
                  label('Give me choices', 'أظهر الخيارات', 'ምርጫ አሳይ'),
                ),
              ),
            ] else if (shown) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  row[4],
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (answer == null)
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: busy ? null : () => rate(5),
                      child: Text(
                        label('Review tomorrow', 'أراجع غدًا', 'ነገ ልከልስ'),
                      ),
                    ),
                    FilledButton(
                      onPressed: busy ? null : () => rate(4),
                      child: Text(label('I remembered', 'تذكّرت', 'አስታውሻለሁ')),
                    ),
                  ],
                ),
            ] else
              for (final n
                  in row[3].codeUnits.fold<int>(0, (a, b) => a + b).isOdd
                      ? [4, 5]
                      : [5, 4])
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: OutlinedButton.icon(
                    icon: Icon(
                      solved && n == 4
                          ? Icons.check_circle
                          : answer == n
                          ? Icons.refresh
                          : Icons.circle_outlined,
                    ),
                    label: Text(row[n]),
                    onPressed: solved || busy ? null : () => rate(n),
                  ),
                ),
            if (solved && !shown)
              Text('✓ ${row[4]} · ${passed.length} / ${studies.length}')
            else if (answer != null && !shown)
              Text(words(context, 'Try again', 'እንደገና ሞክር')),
            if ((shown || answer != null) && widget.explanation != null)
              widget.explanation!,
            if (answer != null && (shown || solved))
              TextButton.icon(
                onPressed: () => setState(() {
                  answer = null;
                  shown = false;
                  showOptions = false;
                }),
                icon: const Icon(Icons.replay),
                label: Text(
                  label('Practise again', 'تدرّب مجددًا', 'እንደገና ልለማመድ'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class JourneyMap extends StatefulWidget {
  final void Function(int) open;
  final int language;
  const JourneyMap(this.open, {this.language = 0, super.key});
  @override
  State<JourneyMap> createState() => _MapState();
}

class _MapState extends State<JourneyMap> {
  int site = 0;
  // A labelled schematic, with independent horizontal and vertical scales.
  static const places = [
    (Offset(.68, .69), 1),
    (Offset(.86, .55), 4),
    (Offset(.62, .89), 13),
    (Offset(.4, .335), 14),
    (Offset(.41, .167), 15),
    (Offset(.50, 0), 18),
    (Offset(.04, .90), 8),
    (Offset(.96, .80), 10),
    (Offset(.42, .65), 22),
  ];
  String say(String en, String ar, String am) =>
      studyLabel(context, en, ar, am);
  @override
  Widget build(BuildContext context) {
    final place = places[site];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          say('Journeys from Makkah', 'رحلات من مكة', 'ከመካ የተነሱ ጉዞዎች'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        Text(
          say(
            'Schematic · north up · distances and paths are illustrative',
            'رسم تقريبي · الشمال للأعلى · المسافات والمسارات توضيحية',
            'ሰሜን ወደ ላይ ነው። ርቀቶቹና መንገዶቹ ለማብራሪያ ብቻ ናቸው።',
          ),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: ColoredBox(
            color: const Color(0xff103d43),
            child: SizedBox(
              height: 360,
              child: LayoutBuilder(
                builder: (ctx, c) => Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _Coast(site))),
                    for (final (i, p) in places.indexed)
                      Positioned(
                        left: p.$1.dx * (c.maxWidth - 48),
                        top: p.$1.dy * 312,
                        child: IconButton(
                          tooltip: placeTitles[i][widget.language],
                          icon: Icon(
                            i == site
                                ? Icons.location_on
                                : Icons.radio_button_checked,
                            color: i == site
                                ? const Color(0xffffcf78)
                                : Colors.white,
                            size: i == site ? 32 : 19,
                          ),
                          onPressed: () => setState(() => site = i),
                        ),
                      ),
                    Positioned(
                      left: 12,
                      top: 165,
                      child: RotatedBox(
                        quarterTurns: 3,
                        child: Text(
                          say('Red Sea', 'البحر الأحمر', 'ቀይ ባሕር'),
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ),
                    ),
                    const Positioned(
                      right: 18,
                      top: 16,
                      child: Text('↑ N', style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (int i = 0; i < places.length; i++)
              ChoiceChip(
                label: Text(placeTitles[i][widget.language]),
                selected: site == i,
                onSelected: (_) => setState(() => site = i),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(placeDescriptions[site][widget.language]),
        ),
        FilledButton(
          onPressed: () => widget.open(place.$2),
          child: Text(studies[place.$2][widget.language]),
        ),
      ],
    );
  }
}

class _Coast extends CustomPainter {
  _Coast(this.site);
  final int site;
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawPath(
      Path()
        ..lineTo(w * .12, 0)
        ..cubicTo(w * .14, h * .38, w * .38, h * .53, w * .36, h * .72)
        ..lineTo(w * .43, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0xff195775),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .6)
        ..quadraticBezierTo(w * .19, h * .72, w * .25, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0xff29675e),
    );
    Offset point(int i) {
      final o = _MapState.places[i].$1;
      return Offset(o.dx * (w - 48) + 24, o.dy * 312 + 24);
    }

    if (site == 6 || site == 7 || site == 8 || site == 1) {
      final a = point(0), b = point(site);
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo((a.dx + b.dx) / 2, a.dy - 24, b.dx, b.dy);
      final stroke = Paint()
        ..color = const Color(0xffffdc93)
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      for (final metric in path.computeMetrics()) {
        for (double step = 0; step < metric.length; step += 10) {
          canvas.drawPath(metric.extractPath(step, step + 6), stroke);
        }
      }
      return;
    }
    canvas.drawPath(
      Path()
        ..moveTo(point(0).dx, point(0).dy)
        ..lineTo(point(2).dx, point(2).dy)
        ..cubicTo(w * .34, h * .82, w * .275, h * .55, point(3).dx, point(3).dy)
        ..lineTo(point(4).dx, point(4).dy),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xffdbb676),
    );
  }

  @override
  bool shouldRepaint(_Coast oldDelegate) => site != oldDelegate.site;
}
