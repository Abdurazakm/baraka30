import 'package:quran_flutter/quran_flutter.dart';
import 'translation_review.dart';

typedef StudyRef = (int, int);
String address(StudyRef v) => '${v.$1}:${v.$2}';

final _accents = RegExp(r'[\u0640\u064B-\u065F\u0670\u06D6-\u06ED]');
final _alef = RegExp('[إأآٱ]');
final _digits = RegExp('[٠-٩۰-۹]');
String westernDigits(String s) =>
    s.replaceAllMapped(_digits, (m) => (m[0]!.codeUnitAt(0) & 15).toString());
String searchForm(String raw) =>
    raw.toLowerCase().replaceAll(_accents, '').replaceAll(_alef, 'ا').trim();

StudyRef? studyReference(String raw) {
  final parts = westernDigits(raw).split(':');
  if (parts.length != 2) return null;
  final s = int.tryParse(parts.first.trim()) ?? 0,
      a = int.tryParse(parts.last.trim()) ?? 0;
  if (s < 1 || s > 114 || a < 1 || a > Quran.getSurah(s).verseCount) {
    return null;
  }
  return (s, a);
}

String arabicVerse(StudyRef v) =>
    Quran.getVerse(surahNumber: v.$1, verseNumber: v.$2).text;

/// The reader keeps only the currently selected text. Searching a different
/// translation must not evict the Mushaf's active language from its shared cache.
class StudyText {
  StudyText._(this.language, this._verses);
  final QuranLanguage language;
  final Map<int, Map<int, Verse>>? _verses;
  static Future<StudyText> open(QuranLanguage language) async {
    if (language == QuranLanguage.english ||
        language == QuranLanguage.amharic) {
      await Quran.loadTranslation(language);
      return StudyText._(language, null);
    }
    return StudyText._(
      language,
      await AssetLoader.loadQuranText(quranLanguage: language),
    );
  }

  String? meaning(StudyRef v) {
    if (_verses == null) return bundledMeaning(language, v.$1, v.$2);
    if (isQuarantined(language.value, v.$1, v.$2)) return null;
    final text = _verses[v.$1]?[v.$2]?.text;
    return text == null || text.trim().isEmpty ? null : text;
  }
}

enum Lookup { any, arabic, exact, translated, notes }

// Keep Unicode letters and vowel signs in translations. Handle the Arabic
// orthographic marks once per ayah instead of running a Unicode property
// expression over every character of every translation.
bool _mark(int c) =>
    c == 0x640 ||
    (c >= 0x64b && c <= 0x65f) ||
    c == 0x670 ||
    (c >= 0x6d6 && c <= 0x6ed);
bool _space(int c) =>
    c < 48 ||
    (c > 57 && c < 65) ||
    (c > 90 && c < 97) ||
    (c > 122 && c <= 160) ||
    c == 0x60c ||
    c == 0x61b ||
    c == 0x61f ||
    c == 0x6d4 ||
    (c >= 0x1360 && c <= 0x1368) ||
    (c >= 0x2000 && c <= 0x206f) ||
    (c >= 0x3000 && c <= 0x303f) ||
    c == 0xff0c ||
    c == 0xff01 ||
    c == 0xff1f;
String _fold(String input, {bool exact = false}) {
  final text = input.toLowerCase();
  final out = StringBuffer();
  bool gap = false;
  for (int i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (_mark(c)) continue;
    if (_space(c)) {
      gap = out.isNotEmpty;
      continue;
    }
    if (gap) {
      out.write(' ');
      gap = false;
    }
    out.writeCharCode(
      c == 0x671 || (!exact && (c == 0x622 || c == 0x623 || c == 0x625))
          ? 0x627
          : c,
    );
  }
  return out.toString();
}

class QuranHit {
  const QuranHit(
    this.ref,
    this.text,
    this.query,
    this.kind, {
    this.possible = false,
  });
  final StudyRef ref;
  final String text, query;
  final Lookup kind;
  final bool possible;
  bool get arabic => kind == Lookup.arabic || kind == Lookup.exact;

  // Map normalized tokens back onto the untouched text, including vowel marks.
  (int, int)? get span {
    if (query.isEmpty) return null;
    final exact = kind == Lookup.exact;
    final pattern = _fold(query, exact: exact);
    if (pattern.isEmpty) return null;
    final body = _fold(text, exact: exact);
    final start = exact
        ? ' $body '.indexOf(' $pattern ')
        : body.indexOf(pattern);
    if (start < 0) return null;
    int cursor = 0;
    int? from;
    for (int i = 0; i < text.length;) {
      if (_space(text.codeUnitAt(i))) {
        i++;
        continue;
      }
      final begin = i;
      while (i < text.length && !_space(text.codeUnitAt(i))) {
        i++;
      }
      final clean = _fold(text.substring(begin, i), exact: exact);
      if (clean.isEmpty) continue;
      final end = cursor + clean.length;
      if (start < end && from == null) from = begin;
      if (from != null && start + pattern.length <= end) return (from, i);
      cursor = end + 1;
    }
    return null;
  }
}

class _Line {
  _Line(this.ref, this.arabic, this.meaning)
    : loose = _fold(arabic),
      strict = _fold(arabic, exact: true),
      translation = _fold(meaning);
  final StudyRef ref;
  final String arabic, meaning, loose, strict, translation;
}

class QuranFinder {
  QuranFinder._(this.text, this._rows);
  final StudyText text;
  final List<_Line> _rows;
  // The cache lives only as long as its reader's selected edition.
  static final _completed = Expando<QuranFinder>();

  static Future<QuranFinder?> build(
    StudyText text, {
    bool Function()? cancelled,
  }) async {
    final cached = _completed[text];
    if (cached != null) return cached;
    final rows = <_Line>[];
    for (final chapter in Quran.getQuranVerses().entries) {
      for (final v in chapter.value.entries) {
        final ref = (chapter.key, v.key);
        rows.add(_Line(ref, v.value.text, text.meaning(ref) ?? ''));
        if (rows.length % 128 == 0) {
          await Future<void>.delayed(Duration.zero);
          if (cancelled?.call() == true) return null;
        }
      }
    }
    if (rows.length != Quran.verseCount) {
      throw const FormatException('Incomplete index');
    }
    return _completed[text] = QuranFinder._(text, rows);
  }

  List<QuranHit> find(
    String raw,
    Lookup kind, {
    String? Function(String)? note,
  }) {
    if (raw.contains(':')) {
      final ref = studyReference(raw);
      if (ref != null) {
        return [QuranHit(ref, arabicVerse(ref), '', Lookup.arabic)];
      }
      if (RegExp(r'^[0-9\s:]+$').hasMatch(westernDigits(raw))) return [];
    }
    final query = _fold(raw, exact: kind == Lookup.exact);
    if (query.isEmpty) return [];
    final hits = <QuranHit>[];
    for (final line in _rows) {
      if (kind == Lookup.exact) {
        if (' ${line.strict} '.contains(' $query ')) {
          hits.add(QuranHit(line.ref, line.arabic, query, kind));
        }
      } else if ((kind == Lookup.any || kind == Lookup.arabic) &&
          line.loose.contains(query)) {
        hits.add(QuranHit(line.ref, line.arabic, query, Lookup.arabic));
      } else if ((kind == Lookup.any || kind == Lookup.translated) &&
          line.translation.contains(query)) {
        hits.add(QuranHit(line.ref, line.meaning, query, Lookup.translated));
      } else if (kind == Lookup.notes || kind == Lookup.any) {
        final value = note?.call(address(line.ref));
        if (value != null && _fold(value).contains(query)) {
          hits.add(QuranHit(line.ref, value, query, Lookup.notes));
        }
      }
    }
    return hits;
  }

  /// Prefer a full Arabic phrase from any speech alternative. If that fails,
  /// return only consecutive matching runs, labelled as possible matches.
  List<QuranHit> recited(List<String> alternatives) {
    final choices = alternatives
        .take(5)
        .map((s) => _fold(s))
        .where((s) => s.isNotEmpty && RegExp('[ء-ي]').hasMatch(s))
        .map((s) => s.split(' ').take(36).toList())
        .toList();
    if (choices.isEmpty) return [];
    final ranked = <(int, int, QuranHit)>[];
    final longest = choices
        .map((q) => q.length)
        .reduce((a, b) => a > b ? a : b);
    for (int i = 0; i < _rows.length; i++) {
      final line = _rows[i];
      final tokens = line.loose.split(' ');
      final count = tokens.length;
      for (
        int j = i + 1;
        j < _rows.length &&
            _rows[j].ref.$1 == line.ref.$1 &&
            tokens.length < count + longest - 1;
        j++
      ) {
        tokens.addAll(_rows[j].loose.split(' '));
      }
      int best = 0;
      QuranHit? hit;
      for (final q in choices) {
        for (int t = 0; t < count; t++) {
          for (int k = 0; k < q.length; k++) {
            if (tokens[t] != q[k]) continue;
            int run = 1;
            while (k + run < q.length &&
                t + run < tokens.length &&
                tokens[t + run] == q[k + run]) {
              run++;
            }
            final full = run == q.length;
            if (!full && (run < 2 || run * 2 < q.length)) continue;
            final score = (full ? 100 : 0) + run;
            if (score <= best) continue;
            best = score;
            final phrase = tokens
                .sublist(t, (t + run).clamp(0, count))
                .join(' ');
            hit = QuranHit(
              line.ref,
              line.arabic,
              phrase,
              Lookup.arabic,
              possible: !full,
            );
          }
        }
      }
      if (hit != null) ranked.add((best, i, hit));
    }
    final complete = ranked.any((r) => r.$1 > 100);
    if (complete) ranked.removeWhere((r) => r.$1 <= 100);
    ranked.sort(
      (a, b) => a.$1 == b.$1 ? a.$2.compareTo(b.$2) : b.$1.compareTo(a.$1),
    );
    return ranked.map((r) => r.$3).toList();
  }
}
