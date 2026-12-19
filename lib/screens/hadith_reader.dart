import 'package:baraka30/services/interface_text.dart';
import 'dart:convert';

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../appearance.dart';
import '../services/app_language.dart';
import '../features/streak/records.dart';
import '../features/streak/widgets.dart';
import '../services/hadith_search.dart';
import '../services/offline_books.dart';
import '../widgets/passage_view.dart';
import 'azkar_screen.dart' show words;
import 'learning_tools.dart' show reportCorrection;
import 'study_screen.dart' show StudyScreen;

enum HadithLanguage { both, arabic, english }

HadithLanguage hadithLanguage(SharedPreferences prefs) =>
    HadithLanguage.values
        .where((l) => l.name == prefs.getString('hadith.language'))
        .firstOrNull ??
    HadithLanguage.both;

String collectionTitle(BuildContext context, int book) =>
    AppStrings.of(context).language == AppLanguage.arabic
    ? arabicHadithBooks[book]
    : hadithBooks[book];

String reportTitle(BuildContext context, HadithRecord item) =>
    '${collectionTitle(context, item.book)} · #${item.number}';

Future<void> showHadithDisplay(BuildContext context, SharedPreferences prefs) {
  var language = hadithLanguage(prefs);
  var size = (prefs.getInt('hadith.size') ?? 0).clamp(-2, 6);
  String t(String en, String am) => words(context, en, am);
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, change) {
        final theme = Theme.of(ctx);
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                t('Reading settings', 'የንባብ ቅንብሮች'),
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: [
                  for (final value in HadithLanguage.values)
                    ChoiceChip(
                      label: Text(switch (value) {
                        HadithLanguage.both => t('Both', 'ሁለቱም'),
                        HadithLanguage.arabic => 'العربية',
                        HadithLanguage.english => 'English',
                      }),
                      selected: value == language,
                      onSelected: (_) {
                        change(() => language = value);
                        prefs.setString('hadith.language', value.name);
                        prefs.remove('hadith.position');
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                t('Text size', 'የጽሑፍ መጠን'),
                style: theme.textTheme.titleMedium,
              ),
              if (language != HadithLanguage.english)
                Text(
                  'العربية',
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: arabicScript.value,
                    fontSize: 26.0 + size,
                  ),
                ),
              if (language != HadithLanguage.arabic)
                Text(
                  interfaceText(context, "English"),
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 18.0 + size),
                ),
              Slider(
                min: -2,
                max: 6,
                divisions: 4,
                value: size.toDouble(),
                onChanged: (v) {
                  change(() => size = v.round());
                  prefs.setInt('hadith.size', size);
                },
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t('Done', 'ተጠናቋል')),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> openHadith(
  BuildContext context,
  HadithRecord item,
  SharedPreferences prefs, {
  HadithIndex? index,
  bool citation = false,
}) async {
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          HadithReader(item, prefs, index: index, citation: citation),
    ),
  );
}

class HadithReader extends StatefulWidget {
  final HadithRecord item;
  final SharedPreferences prefs;
  final HadithIndex? index;

  /// Opened from a book's reference. The reader's own place stays as it is.
  final bool citation;
  const HadithReader(
    this.item,
    this.prefs, {
    this.index,
    this.citation = false,
    super.key,
  });
  @override
  State<HadithReader> createState() => _HadithReaderState();
}

class _HadithReaderState extends State<HadithReader> {
  late HadithRecord h;
  bool focus = false, moving = false;
  SharedPreferences get prefs => widget.prefs;
  String t(String en, String am) => words(context, en, am);

  @override
  void initState() {
    super.initState();
    h = widget.item;
    if (!widget.citation) prefs.setString('hadith.last', h.id);
  }

  Future<void> move(int delta) async {
    if (moving) return;
    setState(() => moving = true);
    try {
      final id = '${h.book}:${h.number + delta}';
      final next = await (widget.index?.lookup(id) ?? _loadRecord(id));
      if (!mounted) return;
      setState(() => h = next);
      if (widget.citation) return;
      prefs.setString('hadith.last', id);
      prefs.remove('hadith.position');
    } catch (_) {
      if (mounted) _openError(context);
    } finally {
      if (mounted) setState(() => moving = false);
    }
  }

  Future<void> display() async {
    await showHadithDisplay(context, prefs);
    if (!mounted) return;
    setState(() {});
  }

  void source() {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t('Source & grading', 'ምንጭና ደረጃ'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Text(reportTitle(context, h), style: theme.textTheme.titleMedium),
            Text(h.chapter),
            const SizedBox(height: 12),
            Text(switch (h.grade) {
              'Sahih · collection' => t(h.grade, 'ሶሒሕ · የስብስቡ መግለጫ'),
              'Cites Bukhari or Muslim' => t(h.grade, 'ቡኻሪን ወይም ሙስሊምን ይጠቅሳል'),
              'Grade not supplied' => t(h.grade, 'ደረጃ አልተገለጸም'),
              _ => h.grade,
            }, style: theme.textTheme.titleMedium),
            Text(
              t(
                'Collection labels and citations do not establish an individual grade. Grading and translations await review.',
                'የስብስብ ስምና ጥቅስ የአንድን ሐዲስ ደረጃ አይወስኑም። ደረጃና ትርጉሞች ግምገማ ይጠብቃሉ።',
              ),
            ),
            if (h.narrator.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                t('Attribution from English text', 'ከእንግሊዝኛው ዘገባ'),
                style: theme.textTheme.titleMedium,
              ),
              Text(h.narrator, textDirection: TextDirection.ltr),
            ],
            const Divider(height: 28),
            Text(
              interfaceText(context, "AhmedBaset · Sunnah.com"),
              textDirection: TextDirection.ltr,
            ),
            Text(
              t(
                'Numbers refer to this offline edition and may differ from other editions.',
                'ቁጥሮቹ የዚህ እትም ናቸው። ከሌሎች እትሞች ሊለዩ ይችላሉ።',
              ),
            ),
            TextButton.icon(
              icon: const Icon(Icons.flag_outlined),
              label: Text(t('Report an issue', 'ችግር ሪፖርት ያድርጉ')),
              onPressed: () {
                Navigator.pop(ctx);
                reportCorrection(context, '${hadithName(h.id)} · ${h.chapter}');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = (prefs.getStringList('hadith.saved') ?? []).toSet();
    final language = hadithLanguage(prefs);
    final size = (prefs.getInt('hadith.size') ?? 0).clamp(-2, 6);
    final ar = language != HadithLanguage.english;
    final en = language != HadithLanguage.arabic;
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final text = [
      '${hadithName(h.id)} · ${h.chapter}',
      if (ar) h.ar,
      if (en && h.en.isNotEmpty) h.en,
      '${h.grade} · AhmedBaset edition · Review pending',
    ].join('\n\n');
    return Scaffold(
      backgroundColor: paperColor(context),
      appBar: AppBar(
        title: Text(
          t('Hadith', 'ሐዲስ'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: focus
                ? t('Show tools', 'መሣሪያዎችን አሳይ')
                : t('Focus mode', 'የትኩረት ሁነታ'),
            icon: Icon(focus ? Icons.fullscreen_exit : Icons.fullscreen),
            onPressed: () => setState(() => focus = !focus),
          ),
          if (!focus) ...[
            IconButton(
              tooltip: t('Reading settings', 'የንባብ ቅንብሮች'),
              icon: const Icon(Icons.text_fields_rounded),
              onPressed: display,
            ),
            IconButton(
              tooltip: saved.contains(h.id)
                  ? t('Remove bookmark', 'ዕልባት አስወግድ')
                  : t('Bookmark', 'ዕልባት'),
              icon: Icon(
                saved.contains(h.id) ? Icons.bookmark : Icons.bookmark_outline,
              ),
              onPressed: () async {
                if (!saved.add(h.id)) saved.remove(h.id);
                await prefs.setStringList('hadith.saved', saved.toList());
                readingFeedback(prefs);
                if (mounted) setState(() {});
              },
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'source') {
                  source();
                  return;
                }
                if (v == 'share') {
                  await shareText(context, text);
                  return;
                }
                await Clipboard.setData(ClipboardData(text: text));
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(t('Copied', 'ተቀድቷል'))));
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'source',
                  child: Text(t('Source & grading', 'ምንጭና ደረጃ')),
                ),
                PopupMenuItem(value: 'copy', child: Text(t('Copy', 'ቅዳ'))),
                PopupMenuItem(value: 'share', child: Text(t('Share', 'አጋራ'))),
              ],
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: PassageView(
              key: ValueKey((h.id, language)),
              prefs: prefs,
              positionKey: 'hadith.position',
              passage: h.id,
              focus: focus,
              restore: !widget.citation,
              save: !widget.citation,
              padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
              before: [
                Text(
                  reportTitle(context, h),
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: color.primary,
                  ),
                ),
                if (h.book != 3 ||
                    h.chapter != 'Forty Hadith of an-Nawawi') ...[
                  const SizedBox(height: 6),
                  Text(
                    h.chapter,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: color.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
              paragraphs: [
                if (ar)
                  SelectableText(
                    h.ar,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: arabicScript.value,
                      height: readerLeading.value + .2,
                      fontSize: 26.0 + size,
                    ),
                  ),
                if (en)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (ar) const Divider(height: 40),
                      SelectableText(
                        h.en.isEmpty
                            ? t(
                                'English translation unavailable.',
                                'የእንግሊዝኛ ትርጉም የለም።',
                              )
                            : h.en,
                        textDirection: TextDirection.ltr,
                        style: theme.textTheme.bodyLarge!.copyWith(
                          height: readerLeading.value,
                          fontSize: 18.0 + size,
                        ),
                      ),
                    ],
                  ),
              ],
              after: [
                if (!focus) ...[
                  const SizedBox(height: 18),
                  if (h.citations.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final v in h.citations)
                          ActionChip(
                            avatar: const Icon(Icons.menu_book_outlined),
                            label: Text('${t("Quran", "ቁርአን")} ${v.label}'),
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => StudyScreen(
                                  initialReference: v.reference,
                                  citation: widget.citation,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      icon: const Icon(Icons.info_outline),
                      onPressed: source,
                      label: Text(t('Source & grading', 'ምንጭና ደረጃ')),
                    ),
                  ),
                ],
                // Focus mode hides study tools, never the end of the reading.
                FinishReading(
                  key: ValueKey('finish-${h.id}'),
                  prefs: prefs,
                  activity: StreakActivity.hadith,
                  reference: h.id,
                ),
                if (!focus) ...[
                  const Divider(height: 24),
                  Text(
                    collectionTitle(context, h.book),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge,
                  ),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (h.number > 1)
                        TextButton.icon(
                          onPressed: moving ? null : () => move(-1),
                          icon: const Icon(Icons.arrow_back),
                          label: Text('#${h.number - 1}'),
                        )
                      else
                        const SizedBox.shrink(),
                      if (moving)
                        const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      if (h.number < hadithCounts[h.book])
                        TextButton.icon(
                          onPressed: moving ? null : () => move(1),
                          iconAlignment: IconAlignment.end,
                          icon: const Icon(Icons.arrow_forward),
                          label: Text('#${h.number + 1}'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<HadithRecord> _loadRecord(String id) async {
  final path = 'assets/data/${hadithFiles[int.parse(id[0])]}.json';
  final bytes = Uint8List.sublistView(await OfflineBooks.load(path));
  return compute(_findReport, (id, bytes));
}

void _openError(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        words(
          context,
          'Could not open this Hadith. Try the library.',
          'ሐዲሱን መክፈት አልተቻለም። ቤተ መጻሕፍቱን ይሞክሩ።',
        ),
      ),
    ),
  );
}

Future<void> openHadithByReference(
  BuildContext context,
  SharedPreferences prefs,
  String id, {
  bool citation = false,
}) async {
  final route = ModalRoute.of(context);
  try {
    final record = await _loadRecord(id);
    if (context.mounted && route?.isCurrent != false) {
      await openHadith(context, record, prefs, citation: citation);
    }
  } catch (_) {
    if (context.mounted && route?.isCurrent != false) _openError(context);
  }
}

Future<void> resumeHadith(
  BuildContext context,
  SharedPreferences prefs, {
  HadithIndex? index,
}) async {
  final id = lastHadith(prefs);
  if (id == null) return;
  final route = ModalRoute.of(context);
  try {
    final record = await (index?.lookup(id) ?? _loadRecord(id));
    if (!context.mounted || route?.isCurrent == false) return;
    await openHadith(context, record, prefs, index: index);
  } catch (_) {
    if (context.mounted && route?.isCurrent != false) _openError(context);
  }
}

Future<void> shareText(BuildContext context, String text) async {
  try {
    await const MethodChannel(
      'baraka30/reader',
    ).invokeMethod('shareAdhkar', {'text': text});
  } catch (_) {
    var copied = false;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      copied = true;
    } catch (_) {
      // Both the share sheet and the clipboard can be disabled by the device.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copied
                ? interfaceText(
                    context,
                    "Sharing unavailable. Copied to clipboard.",
                  )
                : interfaceText(
                    context,
                    "Could not share or copy this text. Try again later.",
                  ),
          ),
        ),
      );
    }
  }
}

String? lastHadith(SharedPreferences prefs) {
  final id = prefs.get('hadith.last');
  if (id is! String || !RegExp(r'^[0-3]:[1-9]\d{0,3}$').hasMatch(id)) {
    return null;
  }
  return int.parse(id.substring(2)) <= hadithCounts[int.parse(id[0])]
      ? id
      : null;
}

HadithRecord _findReport((String, Uint8List) input) {
  final (id, bytes) = input;
  return parseHadith(
    int.parse(id[0]),
    utf8.decode(bytes),
  ).firstWhere((row) => row.id == id);
}
