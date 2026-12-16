import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../services/hadith_search.dart';
import '../services/offline_books.dart';
import '../services/translation_review.dart';
import '../screens/azkar_screen.dart' show words;
import 'models.dart';
import 'repository.dart';

// Use the numbering of the bundled edition only. Online indexes use other
// numbering. Exact verse references and chapter context stay separate.
List<HadithRecord> commentaryRecords(Uint8List bytes) {
  final data = jsonDecode(utf8.decode(bytes)) as List;
  final title = data.first['65'] as String;
  final records = <HadithRecord>[];
  for (final row in data[1] as List) {
    if (row is! List || row.length != 5 || row[1] != 65) continue;
    final entry = HadithRecord(0, row, title);
    if (entry.citations.isNotEmpty) records.add(entry);
  }
  return records;
}

Future<List<HadithRecord>>? _index;
Future<List<HadithRecord>> offlineCommentary() => _index ??= _load();

Future<List<HadithRecord>> _load() async {
  try {
    final data = await OfflineBooks.load('assets/data/bukhari.json');
    return await compute(commentaryRecords, Uint8List.sublistView(data));
  } catch (_) {
    _index = null;
    rethrow;
  }
}

class OfflineCommentary extends StatefulWidget {
  const OfflineCommentary({
    super.key,
    required this.ayah,
    required this.language,
    required this.work,
    required this.size,
  });
  final Ayah ayah;
  final String language, work;
  final double size;
  @override
  State<OfflineCommentary> createState() => _OfflineCommentaryState();
}

class _OfflineCommentaryState extends State<OfflineCommentary> {
  late Future<List<HadithRecord>> results = offlineCommentary();
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final ayah = widget.ayah;
    final meaning = bundledMeaning(
      widget.language == 'amharic'
          ? QuranLanguage.amharic
          : QuranLanguage.english,
      ayah.surah,
      ayah.verse,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!TafsirRepository.catalogAvailable)
          Text(
            t(
              '${widget.work} · Online edition awaiting review.',
              'የመስመር ላይ ተፍሲር ማረጋገጫ ይጠብቃል።',
            ),
          ),
        if (meaning != null)
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(t('Verse meaning · Offline', 'የአንቀጹ ትርጉም')),
            children: [
              SelectableText(
                meaning,
                style: TextStyle(fontSize: widget.size, height: 1.6),
              ),
            ],
          ),
        const SizedBox(height: 12),
        Text(
          t('Sahih al-Bukhari · Book of Tafsir', 'ሶሒሕ አልቡኻሪ · ተፍሲር'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text(t('Book 65 · Offline collection', 'መጽሐፍ 65 · ያለ በይነመረብ')),
        FutureBuilder<List<HadithRecord>>(
          future: results,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return TextButton.icon(
                onPressed: () => setState(() => results = offlineCommentary()),
                icon: const Icon(Icons.refresh),
                label: Text(t('Reload offline commentary', 'ተፍሲርን እንደገና ጫን')),
              );
            }
            if (!snapshot.hasData) {
              return Text(t('Opening offline collection…', 'በመክፈት ላይ…'));
            }
            final direct = <HadithRecord>[], sameChapter = <HadithRecord>[];
            for (final row in snapshot.data!) {
              if (row.citations.any(
                (c) => c.includes(ayah.surah, ayah.verse),
              )) {
                direct.add(row);
              } else if (row.citations.any((c) => c.surah == ayah.surah)) {
                sameChapter.add(row);
              }
            }
            Widget report(HadithRecord row, {bool expand = false}) {
              final refs = row.citations
                  .where((c) => c.surah == ayah.surah)
                  .map((c) => c.label)
                  .join(', ');
              return ExpansionTile(
                key: ValueKey((ayah, row.number)),
                initiallyExpanded: expand,
                tilePadding: EdgeInsets.zero,
                title: Text('Bukhari #${row.number} · $refs'),
                children: [
                  SelectableText(
                    row.ar,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: 'Uthmanic',
                      fontSize: widget.size + 4,
                      height: 1.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    row.en,
                    style: TextStyle(fontSize: widget.size, height: 1.6),
                  ),
                  const SizedBox(height: 12),
                ],
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (direct.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      t(
                        'No report in this book explicitly cites this verse.',
                        'ይህን አንቀጽ በቀጥታ የሚጠቅስ ሐዲስ አልተገኘም።',
                      ),
                    ),
                  ),
                for (final (index, row) in direct.indexed)
                  report(row, expand: index == 0),
                if (sameChapter.isNotEmpty)
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: Text(
                      t('Other verses in this surah', 'ሌሎች የዚህ ሱራ አንቀጾች'),
                    ),
                    children: [for (final row in sameChapter) report(row)],
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
