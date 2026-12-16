import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../screens/azkar_screen.dart';
import 'models.dart';
import 'repository.dart';

/// Saves whole chapters, including those intersecting the selected Juz.
class StudyLibrary extends StatefulWidget {
  const StudyLibrary({
    super.key,
    required this.repository,
    required this.edition,
    required this.ayah,
  });
  final TafsirRepository repository;
  final Edition edition;
  final Ayah ayah;
  @override
  State<StudyLibrary> createState() => _LibraryState();
}

class _LibraryState extends State<StudyLibrary> {
  bool busy = false, stop = false;
  int done = 0, total = 0, missing = 0;
  String query = '';
  final hits = <(Ayah, String)>[];
  late final juz = Quran.getJuzNumber(
    surahNumber: widget.ayah.surah,
    verseNumber: widget.ayah.verse,
  );
  Future<void> run(List<int> chapters, {String? search}) async {
    if (busy) return;
    setState(() {
      done = missing = 0;
      total = chapters.length;
      busy = true;
      stop = false;
      hits.clear();
      query = searchKey(search ?? '');
    });
    for (final n in chapters) {
      if (stop || !mounted) break;
      try {
        final chapter = await widget.repository.chapter(
          widget.edition,
          n,
          fetch: search == null,
        );
        if (!mounted) return;
        if (chapter == null) {
          missing++;
        } else if (search != null) {
          for (final entry in chapter.entries) {
            if (chapter[entry.key - 1] == entry.value) continue;
            final index = searchKey(entry.value).indexOf(query);
            if (index < 0) continue;
            final start = (index - 32).clamp(0, entry.value.length);
            hits.add((
              (surah: n, verse: entry.key),
              entry.value.substring(
                start,
                (start + 155).clamp(start, entry.value.length),
              ),
            ));
          }
        }
      } on Exception {
        missing++;
      }
      if (mounted) setState(() => done++);
    }
    if (mounted) setState(() => busy = false);
  }

  List<int> get all => List.generate(114, (i) => i + 1);
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final n = widget.ayah.surah;
    return Scaffold(
      appBar: AppBar(title: Text(t('Offline study', 'ከመስመር ውጭ ጥናት'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.edition.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(widget.edition.label),
            const SizedBox(height: 20),
            TextField(
              enabled: !busy,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: t('Search saved chapters', 'የተቀመጡ ምዕራፎችን ፈልግ'),
              ),
              onSubmitted: (q) {
                if (q.trim().isNotEmpty) run(all, search: q);
              },
            ),
            const SizedBox(height: 20),
            if (busy) ...[
              LinearProgressIndicator(value: done / total),
              TextButton(
                onPressed: () => stop = true,
                child: Text(t('Stop after this chapter', 'ከዚህ ምዕራፍ በኋላ አቁም')),
              ),
            ] else ...[
              Text(
                t('Save for offline reading', 'ያለ በይነመረብ ለማንበብ አስቀምጥ'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final (label, chapters) in [
                (Quran.getSurah(n).nameEnglish, [n]),
                (
                  'Juz $juz · ${t('whole chapters', 'ሙሉ ምዕራፎች')}',
                  Quran.getSurahVersesInJuzAsList(
                    juz,
                  ).map((s) => s.surahNumber).toList(),
                ),
                (t('Complete edition', 'ሙሉ እትም'), all),
              ])
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: Text(label),
                  onTap: () => run(chapters),
                ),
              Text(
                t(
                  'Large editions can use substantial data. Keep this screen open. Saved chapters are reused.',
                  'ትልልቅ እትሞች ብዙ ዳታ ይጠቀማሉ። ይህን ገጽ ክፍት ያድርጉ።',
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (total > 0) ...[
              const Divider(height: 32),
              Text(
                '${done - missing} / $total ${t('chapters saved', 'ምዕራፎች ተቀምጠዋል')}',
              ),
              if (query.isEmpty && missing > 0)
                Text(
                  '$missing ${t('unavailable. Retry to resume.', 'አይገኙም። ደግመው ይሞክሩ።')}',
                ),
              if (query.isNotEmpty)
                Text('${hits.length} ${t('matches', 'ውጤቶች')}'),
              for (final (key, sample) in hits)
                ListTile(
                  title: Text('${key.surah}:${key.verse}'),
                  subtitle: Text(
                    sample,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    textDirection: widget.edition.rtl
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                  ),
                  onTap: () => Navigator.pop(context, key),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
