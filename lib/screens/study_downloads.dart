import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../tafsir/models.dart';
import '../tafsir/repository.dart';
import 'azkar_screen.dart';
import 'study_screen.dart';

class StudyDownloads extends StatefulWidget {
  const StudyDownloads({super.key});
  @override
  State<StudyDownloads> createState() => _StudyDownloadsState();
}

class _StudyDownloadsState extends State<StudyDownloads> {
  final repo = TafsirRepository();
  List<Edition> editions = [];
  Edition? edition;
  int? chapter = 1;
  Map<int, int> stored = {};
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
    repo.close();
    super.dispose();
  }

  String t(String a, String b) => words(context, a, b);
  Future<void> init() async {
    try {
      editions = await repo.catalog();
      edition = editions.first;
      stored = await repo.sizes(edition!);
      status = '';
    } catch (_) {
      status =
          'Could not load the catalog. Connect once to download the list of editions.';
    }
    if (mounted) setState(() => busy = false);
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
    final bytes = stored.values.fold(0, (a, b) => a + b);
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
              SelectableText(
                '${ed.source}\nSpa5k ${TafsirRepository.version} · ${ed.slug}',
              ),
              DropdownButton<Edition>(
                isExpanded: true,
                value: ed,
                items: [
                  for (final e in editions)
                    DropdownMenuItem(
                      value: e,
                      child: Text(
                        '${e.label} · ${e.title}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (v) async {
                        setState(() {
                          busy = true;
                          status = '';
                          edition = v;
                          stored = {};
                        });
                        try {
                          stored = await repo.sizes(v!);
                        } catch (_) {
                          status = 'Could not read local storage.';
                        }
                        if (mounted) setState(() => busy = false);
                      },
              ),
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
                        '${stored.containsKey(i) ? "✓ " : ""}$i · ${surahTitle(context, Quran.getSurah(i))}',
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
              if (!busy)
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: () => run('save'),
                      child: Text(t('Download', 'አውርድ')),
                    ),
                    if (chapter == null
                        ? stored.isNotEmpty
                        : stored.containsKey(chapter)) ...[
                      OutlinedButton(
                        onPressed: () => run('refresh'),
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
            if (ed == null && !busy)
              FilledButton(
                onPressed: () {
                  setState(() => busy = true);
                  init();
                },
                child: Text(t('Retry', 'እንደገና ሞክር')),
              ),
            for (final n in stored.keys)
              ListTile(
                leading: const Icon(Icons.offline_pin_outlined),
                title: Text(surahTitle(context, Quran.getSurah(n))),
                subtitle: Text(
                  interfaceText(context, "{v0} KB", [
                    (stored[n]! / 1024).ceil(),
                  ]),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StudyScreen(initialReference: '$n:1'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
