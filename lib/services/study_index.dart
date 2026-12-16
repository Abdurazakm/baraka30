import 'dart:math' as math;
import '../screens/study_screen.dart' show searchForm;

/// An on-device inverted index. Only documents explicitly supplied by the
/// public library are indexed. No queries or private notes are persisted.
class StudyIndex {
  static final _tokens = RegExp(r'[\p{L}\p{N}]+', unicode: true);
  static const _stop = {
    'an',
    'the',
    'is',
    'of',
    'and',
    'or',
    'to',
    'in',
    'does',
    'do',
    'when',
    'what',
    'how',
    'who',
    'where',
    'why',
    'say',
    'says',
    'about',
    'i',
    'me',
    'my',
    'are',
    'for',
    'can',
    'a',
    'it',
    'there',
    'on',
    'with',
    'teach',
    'quran',
    'hadith',
    'islam',
    'tell',
    'you',
    'should',
    'which',
    'be',
    'by',
    'please',
    'from',
    'that',
    'this',
    'we',
    'our',
    'as',
    'من',
    'ما',
    'هل',
    'في',
    'على',
    'عن',
    'كيف',
    'ماذا',
    'القران',
    'የ',
    'ምን',
    'እንዴት',
  };
  static const _related = {
    'patience': ['patient', 'steadfast', 'patience'],
    'patient': ['patience', 'patient'],
    'prayer': ['prayers', 'pray', 'prayer'],
    'pray': ['prayer', 'pray', 'prayers'],
    'thankfulness': ['thankful', 'grateful', 'gratitude'],
    'gratitude': ['thankful', 'grateful', 'gratitude', 'thanks'],
    'forgiveness': ['forgive', 'forgiving', 'forgiveness'],
    'mercy': ['merciful', 'mercy'],
    'parents': ['parent', 'parents', 'mother', 'father'],
    'giving': ['charity', 'giving'],
    'fast': ['fast', 'fasting'],
  };
  static Iterable<String> tokens(String text) => _tokens
      .allMatches(searchForm(text))
      .map((m) => m[0]!)
      .where((w) => !_stop.contains(w));
  final _documents = <int, int>{};
  final _terms = <String, Map<int, int>>{};
  int _total = 0;

  void insert(int id, String text) {
    if (_documents.containsKey(id)) return;
    int count = 0;
    for (final term in tokens(text)) {
      final row = _terms.putIfAbsent(term, () => {});
      row[id] = (row[id] ?? 0) + 1;
      count++;
    }
    _documents[id] = count;
    _total += count;
  }

  // BM25, with one contribution per synonym group.
  List<int> find(String question, {int limit = 24}) {
    if (_total == 0) return [];
    final ranks = <int, double>{};
    final hits = <int, int>{};
    final terms = tokens(question).toSet().take(10);
    final n = _documents.length;
    final average = _total / n;
    for (final term in terms) {
      final best = <int, double>{};
      for (final word in _related[term] ?? [term]) {
        final postings = _terms[word];
        if (postings == null) continue;
        final weight =
            math.log(1 + (n - postings.length + .5) / (postings.length + .5)) *
            (term == word ? 1 : .72);
        for (final e in postings.entries) {
          final score =
              weight *
              2.2 *
              e.value /
              (e.value + 1.2 * (.25 + .75 * _documents[e.key]! / average));
          best[e.key] = math.max(best[e.key] ?? 0, score);
        }
      }
      for (final e in best.entries) {
        ranks[e.key] = (ranks[e.key] ?? 0) + e.value;
        hits[e.key] = (hits[e.key] ?? 0) + 1;
      }
    }
    final ids = ranks.keys
        .where((id) => hits[id]! >= (terms.length / 2).ceil())
        .toList();
    ids.sort((a, b) {
      final match = hits[b]!.compareTo(hits[a]!);
      return match == 0 ? ranks[b]!.compareTo(ranks[a]!) : match;
    });
    return ids.take(limit).toList();
  }
}
