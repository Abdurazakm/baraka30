import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:quran_flutter/quran_flutter.dart' show MetaDataLoader;

import 'offline_books.dart';
import 'quran_finder.dart' show westernDigits, searchForm;

/// Only explicit citations in the supplied text. No inferred links from topics
/// or similarities between the wording of a report and a verse.
typedef VerseCitation = ({int surah, int start, int end});

extension CitationText on VerseCitation {
  String get reference => '$surah:$start';
  String get label => start == end ? reference : '$reference–$end';
  bool includes(int chapter, int verse) =>
      surah == chapter && start <= verse && verse <= end;
}

// Muslim often prints the surah in Roman numerals. Accept canonical numerals
// only, avoiding guesses for ambiguous OCR (e.g. "Iiii").
String _roman(int n) {
  const tens = ['', 'x', 'xx', 'xxx', 'xl', 'l', 'lx', 'lxx', 'lxxx', 'xc'];
  const units = ['', 'i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii', 'ix'];
  return '${n >= 100 ? 'c' : ''}${tens[n ~/ 10 % 10]}${units[n % 10]}';
}

// The search isolate has no initialized Quran text or translation cache.
final _chapters = MetaDataLoader.loadSurah();
final _surahs = {for (var i = 1; i <= 114; i++) _roman(i): i};
final _brackets = RegExp(r'[\[(]([^\[\]()]{1,160})[\])]');
final _reference = RegExp(
  r'\b(?:(\d{1,3})\s*[:.]\s*|([ivxlc]+)(?:[.,:]\s*|\s+))(\d{1,3})\b'
  r'(?:\s*(?:[-–—]|up to|to)\s*(?:(\d{1,3})\s*[:.]\s*)?(\d{1,3})\b)?',
  caseSensitive: false,
);

Set<VerseCitation> hadithCitations(String text) {
  if (!text.contains('(') && !text.contains('[')) return const {};
  final result = <VerseCitation>{};
  for (final brackets in _brackets.allMatches(westernDigits(text))) {
    final group = brackets[1]!;
    for (final m in _reference.allMatches(group)) {
      final surah = m[1] != null
          ? int.parse(m[1]!)
          : _surahs[m[2]!.toLowerCase()];
      if (surah == null || surah < 1 || surah > 114) continue;
      if (m[4] != null && int.parse(m[4]!) != surah) continue;
      final start = int.parse(m[3]!);
      final end = int.parse(m[5] ?? m[3]!);
      if (start > 0 && end >= start && end <= _chapters[surah]!.verseCount) {
        result.add((surah: surah, start: start, end: end));
      }
    }
  }
  return result;
}

const hadithBooks = [
  'Sahih al-Bukhari',
  'Sahih Muslim',
  'Riyad as-Salihin',
  '40 Hadith Nawawi',
];
const hadithFiles = ['bukhari', 'muslim', 'riyad_assalihin', 'nawawi40'];
const hadithCounts = [7277, 7459, 1896, 42];
String hadithName(String id) {
  final parts = id.split(':');
  return '${hadithBooks[int.parse(parts.first)]} · #${parts.last}';
}

const themes = <String, List<String>>{
  'Mercy': ['mercy', 'merciful', 'compassion', 'رحمة'],
  'Prayer': ['prayer', 'salah', 'صلاة'],
  'Charity': ['charity', 'alms', 'zakat', 'صدقة'],
  'Family': ['parents', 'mother', 'children', 'father', 'والدين'],
  'Knowledge': ['knowledge', 'teaching', 'learned', 'العلم'],
  'Patience': ['patience', 'patiently', 'الصبر'],
  'Pilgrimage': ['hajj', 'pilgrimage', 'umra', 'الحج'],
};
final _marks = RegExp(r'[\u0610-\u061a\u200f\u200e]');
final _spaces = RegExp(r'\s+');
final _punctuation = RegExp(r'''[.,،؛:;!?؟"“”«»()\[\]{}…]+''');
String reportSearch(String input) => westernDigits(searchForm(input))
    .replaceAll('ى', 'ي')
    .replaceAll(_marks, '')
    .replaceAll('’', "'")
    .replaceAll(_spaces, ' ')
    .trim();

String _words(String input) =>
    reportSearch(input.replaceAll(_punctuation, ' '));

const arabicHadithBooks = [
  'صحيح البخاري',
  'صحيح مسلم',
  'رياض الصالحين',
  'الأربعون النووية',
];

final _number = RegExp(r'^(?:(?:hadith|حديث)\s*)?#?\s*(\d+)$');
final _chapter = RegExp(
  r'^(?:chapter|ch\.?|باب|الباب|كتاب|الكتاب|فصل|الفصل)(?:\s*[:#]\s*|\s+|(?=\d))(.+)$',
);
final _verse = RegExp(
  r"^(?:(?:qur'?an|verse|اية|القران)\s+)?(\d+)\s*[:.]\s*(\d+)$",
);
final _quoted = RegExp(r'["“«]([^"”»]+)["”»]|(\S+)');

/// Parsed once per request, with the same syntax in the library and global search.
class HadithQuery {
  HadithQuery(String raw, {bool phrase = false}) {
    final text = reportSearch(raw);
    final ref = hadithReference(text);
    final numberMatch = _number.firstMatch(text);
    final chapterMatch = _chapter.firstMatch(text);
    final verseMatch = _verse.firstMatch(text);
    if (ref != null || numberMatch != null) {
      book = ref?.$1;
      number = int.tryParse(ref?.$2 ?? numberMatch![1]!) ?? -1;
    } else if (verseMatch != null) {
      verse = (
        int.tryParse(verseMatch[1]!) ?? 0,
        int.tryParse(verseMatch[2]!) ?? 0,
      );
    } else if (chapterMatch != null) {
      final title = chapterMatch[1]!;
      chapter = int.tryParse(title);
      if (chapter == null) chapterName = _words(title);
    } else if (phrase) {
      phrases.add(_words(text));
    } else {
      for (final m in _quoted.allMatches(text)) {
        if (m[1] != null) {
          phrases.add(_words(m[1]!));
        } else {
          terms.addAll(_words(m[2]!).split(' '));
        }
      }
    }
    terms.removeWhere((v) => v.isEmpty);
    phrases.removeWhere((v) => v.isEmpty);
  }

  int? book, number, chapter;
  String? chapterName;
  (int, int)? verse;
  final terms = <String>[];
  final phrases = <String>[];

  bool matches(HadithRecord row, {String? topic, bool narratorOnly = false}) {
    if (book != null && book != row.book ||
        number != null && number != row.number ||
        chapter != null && chapter != row.chapterId ||
        chapterName != null && !row.chapterIndex.contains(chapterName!)) {
      return false;
    }
    final ref = verse;
    if (ref != null && !row.citations.any((v) => v.includes(ref.$1, ref.$2))) {
      return false;
    }
    if (!matchesReport(row, terms, topic, narratorOnly)) return false;
    if (phrases.isEmpty) return true;
    final body = narratorOnly ? row.narratorIndex : row.index;
    // Word boundaries keep "faith" from matching "faithful".
    return phrases.every((p) => ' $body '.contains(' $p '));
  }
}

String reportedBy(String text) {
  final match = RegExp(
    r'^(?:Narrated |It (?:is|was) (?:reported|narrated) on the authority of |On the authority of )?([^:."\n]{2,128}?)(?: (?:said|reported|narrated|reports|that|related|who said|who reported)\b|:)',
    caseSensitive: false,
  ).firstMatch(text);
  final n = match?[1]?.trim();
  return n == null || n.length > 90 ? '' : n;
}

bool matchesReport(
  HadithRecord row,
  List<String> terms,
  String? topic,
  bool narratorOnly,
) {
  if (topic != null && !themes[topic]!.any(row.index.contains)) return false;
  if (terms.isEmpty) return true;
  if (terms.length == 1 && int.tryParse(terms.first) != null) {
    return row.row[0].toString() == terms.first;
  }
  final text = narratorOnly ? row.narratorIndex : row.index;
  return terms.every(text.contains);
}

(int, String)? hadithReference(String input) {
  final match = RegExp(
    r'^(.+?)[\s#·:]+([0-9]+)$',
  ).firstMatch(reportSearch(input.trim()));
  if (match == null) return null;
  final book = switch (match[1]) {
    'bukhari' ||
    'sahih bukhari' ||
    'sahih al-bukhari' ||
    'البخاري' ||
    'صحيح البخاري' => 0,
    'muslim' || 'sahih muslim' || 'مسلم' || 'صحيح مسلم' => 1,
    'riyadh' || 'riyad' || 'riyad as-salihin' || 'رياض الصالحين' => 2,
    'nawawi' ||
    '40 hadith nawawi' ||
    'النووي' ||
    'الاربعون النووية' ||
    'nawawi 40' => 3,
    _ => null,
  };
  return book == null ? null : (book, match[2]!);
}

class HadithRecord {
  final int book;
  final List row;
  final String chapter;
  HadithRecord(this.book, this.row, this.chapter);
  int get number => row[0];
  int get chapterId => row[1];
  bool get sahihCollection =>
      book < 2 && chapterId != 0 && row[4] == 'Sahih · collection';
  String get id => '$book:${row[0]}';
  String get ar => row[2];
  String get en => row[3];
  // An attribution in a composite report is not a grade for the whole text.
  String get grade =>
      row[4] == 'Sahih · cited source' ? 'Cites Bukhari or Muslim' : row[4];
  late final narrator = reportedBy(en);
  late final narratorIndex = _words(narrator);
  late final chapterIndex = _words(chapter);
  late final index = '$chapterIndex \n ${_words(ar)} \n ${_words(en)}';
  late final citations = {...hadithCitations(en), ...hadithCitations(ar)};
}

List<HadithRecord> parseHadith(int book, String json) {
  final data = jsonDecode(json) as List;
  final map = data.first as Map;
  final rows = data.last as List;
  if (rows.length != hadithCounts[book]) throw const FormatException();
  return [
    for (final row in rows) HadithRecord(book, row, map[row[1].toString()]),
  ];
}

/// Find an excerpt in the original, unmodified spelling. Index normalization
/// removes characters, so normalized offsets cannot be applied to the source.
typedef HadithExcerpt = ({
  String before,
  String hit,
  String after,
  bool arabic,
});
final _token = RegExp(r'''[^\s.,،؛:;!?؟"“”«»()\[\]{}…]+''');

(int, int)? _findWords(String text, HadithQuery query) {
  final normalized = _words(text);
  for (final phrase in query.phrases) {
    final at = ' $normalized '.indexOf(' $phrase ');
    if (at < 0) continue;
    // Count normalized characters up to the phrase, retaining the original
    // token boundaries for diacritics, punctuation and selectable Arabic.
    var offset = 0;
    int? start;
    for (final token in _token.allMatches(text)) {
      final word = reportSearch(token[0]!);
      if (word.isEmpty) continue;
      if (offset == at) start = token.start;
      offset += word.length;
      if (start != null && offset == at + phrase.length) {
        return (start, token.end);
      }
      offset++;
    }
  }
  if (!query.terms.any(normalized.contains)) return null;
  for (final token in _token.allMatches(text)) {
    final word = reportSearch(token[0]!);
    if (query.terms.any(word.contains)) return (token.start, token.end);
  }
  return null;
}

HadithExcerpt hadithExcerpt(
  HadithRecord row,
  HadithQuery query, {
  bool arabic = false,
}) {
  final verse = query.verse;
  for (final isArabic in [arabic, !arabic]) {
    final text = isArabic ? row.ar : row.en;
    if (text.isEmpty) continue;
    int start = 0, end = 0;
    if (verse != null) {
      final match = _brackets
          .allMatches(westernDigits(text))
          .where(
            (m) => hadithCitations(
              m[0]!,
            ).any((v) => v.includes(verse.$1, verse.$2)),
          )
          .firstOrNull;
      if (match == null) continue;
      start = match.start;
      end = match.end;
    } else if (query.phrases.isNotEmpty || query.terms.isNotEmpty) {
      final range = _findWords(text, query);
      if (range == null) continue;
      (start, end) = range;
    }
    final cut = start > 50 ? text.indexOf(' ', start - 50) + 1 : 0;
    return (
      before:
          '${cut > 0 ? '… ' : ''}${text.substring(cut.clamp(0, start), start)}',
      hit: text.substring(start, end),
      after: text.substring(end),
      arabic: isArabic,
    );
  }
  // A match on the chapter title alone has no corresponding text span.
  final useArabic = row.en.isEmpty || arabic && row.ar.isNotEmpty;
  return (
    before: '',
    hit: '',
    after: useArabic ? row.ar : row.en,
    arabic: useArabic,
  );
}

// Keep parsing and repeated searches away from the UI isolate. Pages sent back
// to the UI contain the matching rows only, without their normalized indexes.
void _index(SendPort out) {
  final inbox = ReceivePort();
  out.send(inbox.sendPort);
  final data = <HadithRecord>[];
  inbox.listen((message) {
    try {
      final m = message as List;
      if (m.first == 'lookup') {
        final h = data.where((r) => r.id == m[1]).firstOrNull;
        (m[2] as SendPort).send(
          h == null ? null : HadithRecord(h.book, h.row, h.chapter),
        );
        return;
      }
      if (m.first == 'load') {
        final book = m[1] as int;
        final rows = parseHadith(
          book,
          utf8.decode(
            (m[2] as TransferableTypedData).materialize().asUint8List(),
          ),
        );
        for (final r in rows) {
          r.index;
        }
        data.addAll(rows);
        out.send([
          'ready',
          book,
          {for (final h in rows) h.row[1] as int: h.chapter},
        ]);
        return;
      }
      final query = HadithQuery(m[2], phrase: m[9]);
      final selected = m[3] as int?;
      final chapter = m[4] as int?;
      final saved = m[5] as Set<String>?;
      final limit = m[6] as int;
      var count = 0;
      final result = <HadithRecord>[];
      for (final h in data) {
        if (selected != null && selected != h.book ||
            chapter != null && chapter != h.chapterId ||
            m[10] == true && !h.sahihCollection ||
            saved != null && !saved.contains(h.id)) {
          continue;
        }
        if (!query.matches(h, topic: m[7], narratorOnly: m[8])) continue;
        if (count++ < limit) result.add(HadithRecord(h.book, h.row, h.chapter));
      }
      out.send(['results', m[1], count, result]);
    } catch (_) {
      out.send(['error']);
    }
  });
}

/// One worker for the life of the search screen. Newer queries supersede
/// in-flight replies, including replies received while a book is loading.
class HadithIndex {
  HadithIndex({
    required this.onBook,
    required this.onResults,
    required this.onError,
  });
  final void Function(int, Map<int, String>) onBook;
  final void Function(int, List<HadithRecord>) onResults;
  final VoidCallback onError;
  final _inbox = ReceivePort();
  SendPort? _port;
  Isolate? _worker;
  int _generation = 0;
  bool _closed = false;

  Future<void> start() async {
    if (_closed) return;
    _inbox.listen((message) async {
      if (_closed) return;
      if (message is SendPort) {
        _port = message;
        await _load(0);
      } else if (message[0] == 'ready') {
        final book = message[1] as int;
        onBook(book, message[2]);
        if (book + 1 < hadithFiles.length) await _load(book + 1);
      } else if (message[0] == 'results' && message[1] == _generation) {
        onResults(message[2], message[3]);
      } else if (message[0] == 'error') {
        onError();
      }
    });
    try {
      _worker = await Isolate.spawn(_index, _inbox.sendPort);
      if (_closed) _worker?.kill(priority: Isolate.immediate);
    } catch (_) {
      if (!_closed) onError();
    }
  }

  Future<void> _load(int book) async {
    if (_closed) return;
    try {
      final bytes = await OfflineBooks.load(
        'assets/data/${hadithFiles[book]}.json',
      );
      if (!_closed) {
        _port!.send([
          'load',
          book,
          TransferableTypedData.fromList([Uint8List.sublistView(bytes)]),
        ]);
      }
    } catch (_) {
      if (!_closed) onError();
    }
  }

  Future<HadithRecord> lookup(String id) async {
    if (_closed || _port == null) throw StateError('Index unavailable');
    final reply = ReceivePort();
    try {
      _port!.send(['lookup', id, reply.sendPort]);
      final record = await reply.first.timeout(const Duration(seconds: 10));
      if (record is! HadithRecord) throw StateError('Report unavailable');
      return record;
    } finally {
      reply.close();
    }
  }

  void cancel() => _generation++;

  void search(
    String query, {
    int? book,
    int? chapter,
    Set<String>? saved,
    int limit = 60,
    String? topic,
    bool narratorOnly = false,
    bool phrase = false,
    bool sahihOnly = false,
  }) {
    _port?.send([
      'search',
      ++_generation,
      query,
      book,
      chapter,
      saved,
      limit,
      topic,
      narratorOnly,
      phrase,
      sahihOnly,
    ]);
  }

  void dispose() {
    _closed = true;
    _inbox.close();
    _worker?.kill(priority: Isolate.immediate);
  }
}
