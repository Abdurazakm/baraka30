import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../tafsir/models.dart';
import '../tafsir/repository.dart';
import 'azkar_screen.dart';
import 'passage_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class StudyDownloads extends StatefulWidget {
  const StudyDownloads({super.key, this.work, this.surah = 1, this.repository});
  final String? work;
  final int surah;
  final TafsirRepository? repository;
  @override
  State<StudyDownloads> createState() => _StudyDownloadsState();
}

class _StudyDownloadsState extends State<StudyDownloads> {
  late final repo = widget.repository ?? TafsirRepository();
  List<Edition> editions = [];
  Edition? edition;
  late int? chapter = widget.surah.clamp(1, 114);
  Map<int, int> stored = {};
  bool missingCatalog = false;
  bool busy = true, cancel = false;
  String status = '';
  double? progress;
  @override
  void initState() {
    super.initState();
    init();
  }

  @override
  void dispose() {
    cancel = true;
    if (widget.repository == null) repo.close();
    super.dispose();
  }

  String t(String a, String b) => words(context, a, b);
  Future<void> init() async {
    final previous = edition;
    final available = {for (final e in Edition.core) e.slug: e};
    missingCatalog = false;
    try {
      for (final e in await repo.catalog()) {
        available[e.slug] = e;
      }
    } on Exception {
      missingCatalog = true;
    }
    if (!mounted) return;
    editions = available.values.toList();
    await select(
      available[previous?.slug] ??
          editions.where((e) => e.work == widget.work).firstOrNull ??
          editions.first,
    );
  }

  Future<void> select(Edition ed) async {
    setState(() {
      edition = ed;
      busy = true;
      status = '';
      stored = {};
    });
    try {
      stored = await repo.sizes(ed);
    } catch (_) {
      status = t('Could not read local storage.', 'ማከማቻውን ማንበብ አልተቻለም።');
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> openSaved(Edition ed, int n) async {
    if (busy) return;
    try {
      final book = await repo.chapter(ed, n);
      if (book == null || book.isEmpty) throw const FormatException();
      final first = (book.keys.toList()..sort()).first;
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PassageScreen(
            prefs: prefs,
            surah: n,
            ayah: first,
            tafsir: true,
            initialWork: ed.work,
            initialEdition: ed.slug,
            language: QuranLanguage.english,
          ),
        ),
      );
      if (mounted) await select(ed);
    } catch (_) {
      if (mounted) {
        setState(
          () => status = 'This copy cannot be read. Save the chapter again.',
        );
      }
    }
  }

  Future<void> run(String action) async {
    if (busy || edition == null) return;
    final ed = edition!;
    final ids = chapter == null ? List.generate(114, (i) => i + 1) : [chapter!];
    if (action == 'remove') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            interfaceText(context, "Remove {v0} · {v1}?", [
              ed.work,
              chapter ?? "all chapters",
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'ሰርዝ')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Remove', 'አጥፋ')),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() {
      busy = true;
      cancel = false;
      progress = 0;
      status = '';
    });
    int errors = 0, done = 0;
    for (final n in ids) {
      if (!mounted || cancel) break;
      try {
        if (action == 'remove') {
          await repo.removeChapter(ed, n);
        } else if (await (action == 'refresh'
                ? repo.refreshChapter(ed, n)
                : repo.chapter(ed, n, fetch: true)) ==
            null) {
          errors++;
        }
      } catch (_) {
        errors++;
        if (errors >= 3) break;
      }
      done++;
      if (mounted) setState(() => progress = done / ids.length);
    }
    if (!mounted) return;
    try {
      stored = await repo.sizes(ed);
    } catch (_) {
      errors++;
    }
    if (mounted) {
      setState(() {
        status = errors > 0
            ? 'Some chapters were unavailable. Check storage and connection, then retry.'
            : cancel
            ? 'Stopped after $done chapters.'
            : '${stored.length} / 114 saved';
        busy = false;
        progress = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ed = edition;
    int? coverage(int n) => ed == null ? null : repo.coverage(ed, n);
    bool partial(int n) => (coverage(n) ?? 0) < Quran.getSurah(n).verseCount;
    final incomplete = stored.keys.where(partial).length;
    final bytes = stored.values.fold(0, (a, b) => a + b);
    final enabled = ed != null && TafsirRepository.canDownload(ed, chapter);
    final works = editions.map((e) => e.work).toSet();
    final alternatives = editions.where((e) => e.work == ed?.work).toList();
    return Scaffold(
      appBar: AppBar(title: Text(t('Tafsir', 'ተፍሲር'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (ed != null) ...[
              Text(
                '${ed.work} · ${ed.label}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text('${ed.title} · ${ed.credit}'),
              DropdownButton<String>(
                key: const ValueKey('download-tafsir-work'),
                isExpanded: true,
                value: ed.work,
                menuMaxHeight: 420,
                items: [
                  for (final work in works)
                    DropdownMenuItem(
                      value: work,
                      child: Text(work, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (name) {
                        if (name == null || ed.work == name) return;
                        final choices = editions.where((e) => e.work == name);
                        select(
                          choices
                                  .where((e) => e.language == ed.language)
                                  .firstOrNull ??
                              choices.first,
                        );
                      },
              ),
              if (alternatives.length > 1)
                DropdownButton<Edition>(
                  isExpanded: true,
                  value: ed,
                  items: [
                    for (final item in alternatives)
                      DropdownMenuItem(
                        value: item,
                        child: Text(
                          '${item.label} · ${item.title}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (e) {
                          if (e != null) select(e);
                        },
                ),
              if (!enabled)
                Text(
                  t(
                    'Download pending independent content and rights review.',
                    'ለማውረድ የይዘትና የመብት ማረጋገጫ ይጠበቃል።',
                  ),
                ),
              if (TafsirRepository.preview)
                Text(t('Study preview · Review pending', 'የሙከራ ቅጂ')),
              DropdownButton<int>(
                isExpanded: true,
                value: chapter ?? 0,
                items: [
                  DropdownMenuItem(
                    value: 0,
                    child: Text(t('Complete edition', 'ሙሉ እትም')),
                  ),
                  for (int i = 1; i <= 114; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(
                        '${stored.containsKey(i) ? (partial(i) ? "◐ " : "✓ ") : ""}$i · ${surahTitle(context, Quran.getSurah(i))}',
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (v) => setState(() => chapter = v == 0 ? null : v),
              ),
              Text(
                interfaceText(context, "{v0} / 114 · {v1} MB", [
                  stored.length,
                  (bytes / 1048576).toStringAsFixed(2),
                ]),
              ),
              if (incomplete > 0)
                Text(
                  t(
                    '$incomplete saved chapters have missing entries. See the verse counts below.',
                    'በ$incomplete ሱራዎች ውስጥ አንዳንድ አንቀጾች የሉም።',
                  ),
                ),
              if (!busy)
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: enabled ? () => run('save') : null,
                      child: Text(t('Download', 'አውርድ')),
                    ),
                    if (chapter == null
                        ? stored.isNotEmpty
                        : stored.containsKey(chapter)) ...[
                      OutlinedButton(
                        onPressed: enabled ? () => run('refresh') : null,
                        child: Text(t('Update', 'አዘምን')),
                      ),
                      TextButton(
                        onPressed: () => run('remove'),
                        child: Text(t('Remove', 'አጥፋ')),
                      ),
                    ],
                  ],
                ),
            ],
            if (busy) LinearProgressIndicator(value: progress),
            if (progress != null)
              TextButton(
                onPressed: () => cancel = true,
                child: Text(t('Stop after this chapter', 'ከዚህ ምዕራፍ በኋላ አቁም')),
              ),
            if (status.isNotEmpty) Text(status),
            if (missingCatalog && !busy && TafsirRepository.catalogAvailable)
              FilledButton(
                onPressed: () {
                  setState(() => busy = true);
                  init();
                },
                child: Text(t('Retry', 'እንደገና ሞክር')),
              ),
            for (final n in (stored.keys.toList()..sort()))
              ListTile(
                leading: const Icon(Icons.offline_pin_outlined),
                title: Text(surahTitle(context, Quran.getSurah(n))),
                subtitle: Text(
                  '${coverage(n) ?? 0}/${Quran.getSurah(n).verseCount} · '
                  '${interfaceText(context, "{v0} KB", [(stored[n]! / 1024).ceil()])}',
                ),
                onTap: busy || ed == null ? null : () => openSaved(ed, n),
              ),
          ],
        ),
      ),
    );
  }
}
