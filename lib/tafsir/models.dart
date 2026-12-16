import 'package:quran_flutter/quran_flutter.dart';

typedef Ayah = ({int surah, int verse});
typedef Report = ({num number, String text});

class Edition {
  const Edition(this.work, this.slug, this.language, this.title, this.source);
  final String work, slug, language, title, source;
  bool get rtl => const {
    'arabic',
    'urdu',
    'persian',
    'pashto',
    'uighur',
    'kurdish',
  }.contains(language);
  String get label => language[0].toUpperCase() + language.substring(1);

  // Stable switcher order and source IDs, independent of catalog order.
  // These are metadata only. Text still requires validation on every read.
  static const core = <Edition>[
    Edition(
      'Ibn Kathir',
      'ar-tafsir-ibn-kathir',
      'arabic',
      'Tafsir Ibn Kathir',
      'https://qul.tarteel.ai/resources/tafsir/22',
    ),
    Edition(
      'Al-Tabari',
      'ar-tafsir-al-tabari',
      'arabic',
      'Tafsir al-Tabari',
      'https://qul.tarteel.ai/resources/tafsir/37',
    ),
    Edition(
      "As-Sa'di",
      'ar-tafsir-as-saadi',
      'arabic',
      "Tafsir as-Sa'di",
      'https://qul.tarteel.ai/resources/tafsir/308',
    ),
    Edition(
      'Al-Jalalayn',
      'ar-tafsir-al-jalalayn',
      'arabic',
      'Tafsir al-Jalalayn',
      'https://qul.tarteel.ai/resources/tafsir/523',
    ),
    Edition(
      'Al-Qurtubi',
      'ar-tafseer-al-qurtubi',
      'arabic',
      'Tafsir al-Qurtubi',
      'https://qul.tarteel.ai/resources/tafsir/23',
    ),
  ];

  // Identify works separately from translations. Slug prefixes are unreliable.
  static List<Edition> catalog(Object? json) {
    if (json is! List) throw const FormatException('Invalid catalog');
    final editions = <String, Edition>{};
    for (final row in json) {
      if (row case {
        'slug': String slug,
        'language_name': String language,
        'name': String name,
        'source': String source,
      }) {
        if (!RegExp(r'^[a-z0-9-]{1,100}$').hasMatch(slug) ||
            !RegExp(r'^[a-zA-Z][a-zA-Z -]{1,40}$').hasMatch(language) ||
            source.trim().isEmpty ||
            name.trim().isEmpty) {
          continue;
        }
        final work = switch (slug) {
          'ar-tafsir-al-tabari' => 'Al-Tabari',
          'ar-tafseer-al-qurtubi' => 'Al-Qurtubi',
          'al-muyassar-fi-al-gharib' => 'Al-Muyassar · Vocabulary',
          'asseraj-fi-bayan-gharib-alquran' => 'As-Siraj · Vocabulary',
          'ar-tafsir-muyassar' => 'Al-Muyassar',
          'en-asbab-al-nuzul-by-al-wahidi' => 'Al-Wahidi · Asbab al-Nuzul',
          'al-i-rab-al-muyassar' => "I‘rab al-Muyassar · Grammar",
          _ when RegExp('ibn[e-].*(kathir|kahtir|kaseer)').hasMatch(slug) =>
            'Ibn Kathir',
          _ when slug.contains('saadi') || slug.endsWith('al-saddi') =>
            "As-Sa'di",
          _ when slug.endsWith('mokhtasar') || slug.endsWith('al-mukhtasar') =>
            'Al-Mukhtasar',
          _ when slug.endsWith('jalalayn') => 'Al-Jalalayn',
          _ => null,
        };
        if (work == null) continue;
        if (editions.containsKey(slug)) {
          throw const FormatException('Duplicate edition');
        }
        editions[slug] = Edition(
          work,
          slug,
          language.toLowerCase(),
          slug == 'en-tafisr-ibn-kathir' ? 'Ibn Kathir (Abridged)' : name,
          source,
        );
      }
    }
    if (editions.isEmpty) throw const FormatException('No supported works');
    return editions.values.toList();
  }
}

class Reading {
  Reading(
    this.edition,
    this.text,
    this.saved, {
    this.range,
    this.personal = false,
  });
  final bool personal;
  final (int, int)? range;
  final Edition edition;
  final String text;
  final bool saved;
  late final paragraphs = text
      .split(RegExp(r'\n\s*'))
      .where((p) => p.isNotEmpty)
      .toList();
  late final references = citations(text);
}

String _normalize(String text) => text
    .replaceAll(RegExp(r'[\u0640\u064b-\u065f\u0670\u06d6-\u06ed]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAllMapped(
      RegExp('[٠-٩۰-۹]'),
      (m) => (m[0]!.codeUnitAt(0) & 15).toString(),
    );

final _surahNumbers = {
  for (final surah in Quran.getSurahAsList())
    _normalize(surah.name): surah.number,
};

final _bookCitation = RegExp(r'\((\d{1,3})[.:](\d{1,3})(?:[-–](\d{1,3}))?\)');
final _verseCitation = RegExp(
  r'[\[(]\s*(\d{1,3}|[\u0621-\u064a ]{2,28})\s*:\s*(\d{1,3})(?:\s*[-–]\s*(\d{1,3}))?\s*[\])]',
);

// Restrict matches to delimited citations, never arbitrary numbers in prose.
Set<Ayah> citations(String text, {bool bukhari = false}) {
  final pattern = bukhari ? _bookCitation : _verseCitation;
  if (!bukhari) text = _normalize(text);
  final results = <Ayah>{};
  for (final match in pattern.allMatches(text)) {
    final name = match[1]!.trim();
    final ch = int.tryParse(name) ?? _surahNumbers[name] ?? 0;
    final start = int.parse(match[2]!);
    final end = int.parse(match[3] ?? match[2]!);
    if (ch < 1 ||
        ch > 114 ||
        start < 1 ||
        end > Quran.getSurah(ch).verseCount) {
      continue;
    }
    for (var n = start; n <= end; n++) {
      results.add((surah: ch, verse: n));
    }
  }
  return results;
}

List<Report> reportsFor(List<Report> reports, Ayah ayah) => [
  for (final report in reports)
    if (citations(report.text, bukhari: true).contains(ayah) ||
        (ayah.surah == 1 && const {4474, 4704}.contains(report.number)) ||
        (ayah == (surah: 15, verse: 87) && report.number == 4704) ||
        (ayah == (surah: 108, verse: 1) && report.number == 4964))
      report,
];

Map<int, String> decodeStudyChapter(Object? json, int surah, int count) {
  if (json is! List || json.isEmpty || json.length > count) {
    throw const FormatException('Invalid chapter');
  }
  final result = <int, String>{};
  for (final row in json) {
    if (row case {'surah': int chapter, 'ayah': int n, 'text': String text}
        when chapter == surah &&
            n >= 1 &&
            n <= count &&
            !result.containsKey(n) &&
            text.trim().isNotEmpty &&
            !text.contains('�')) {
      result[n] = text.trim();
    } else {
      throw const FormatException('Invalid entry');
    }
  }
  return result;
}

(int, int) sharedRange(Map<int, String> book, int verse) {
  final text = book[verse];
  if (text == null) throw ArgumentError.value(verse);
  int start = verse, end = verse;
  while (book[start - 1] == text) {
    start--;
  }
  while (book[end + 1] == text) {
    end++;
  }
  return (start, end);
}

String searchKey(String value) => _normalize(value).toLowerCase().trim();

typedef WordDetail = ({String arabic, String meaning, String latin});
List<WordDetail> decodeWords(Object? json, Ayah key) {
  if (json case {
    'verse': {'verse_key': String ref, 'words': List words},
  } when ref == '${key.surah}:${key.verse}') {
    final result = <WordDetail>[];
    for (final word in words) {
      if (word case {'char_type_name': 'end'}) continue;
      if (word
          case {
            'char_type_name': 'word',
            'position': int n,
            'text_uthmani': String arabic,
            'translation': {'language_name': 'english', 'text': String meaning},
            'transliteration': {'text': String latin},
          }
          when n == result.length + 1 &&
              arabic.trim().isNotEmpty &&
              meaning.trim().isNotEmpty) {
        result.add((arabic: arabic, meaning: meaning, latin: latin));
      } else {
        throw const FormatException('Invalid word');
      }
    }
    if (result.isNotEmpty) return result;
  }
  throw const FormatException('Invalid verse');
}

// English Hadith API numbering, book 56. Index direct passages only.
const muslimIndex = <Ayah, Set<int>>{
  (surah: 2, verse: 58): {7523},
  (surah: 7, verse: 161): {7523},
  (surah: 5, verse: 3): {7525, 7526, 7527},
  (surah: 4, verse: 3): {7528, 7529, 7530},
  (surah: 4, verse: 127): {7531, 7532},
  (surah: 4, verse: 6): {7533, 7534},
  (surah: 33, verse: 10): {7536},
  (surah: 4, verse: 128): {7537, 7538},
  (surah: 4, verse: 93): {7541},
  (surah: 25, verse: 68): {7544},
  (surah: 4, verse: 94): {7548},
  (surah: 2, verse: 189): {7549},
  (surah: 57, verse: 16): {7550},
  (surah: 7, verse: 31): {7551},
  (surah: 24, verse: 33): {7552, 7553},
  (surah: 17, verse: 57): {7554, 7556},
  (surah: 22, verse: 19): {7562},
};

typedef Meaning = ({String text, String notes});
