import 'folio_index.dart';

/// All starts are zero-based ordinals. Folio and plan IDs are one-based.
int pageForOrdinal(List<int> starts, int n) {
  RangeError.checkValueInInterval(n, 0, starts.last - 1);
  int low = 0, high = starts.length - 1;
  while (low + 1 < high) {
    final pivot = (low + high) ~/ 2;
    if (starts[pivot] <= n) {
      low = pivot;
    } else {
      high = pivot;
    }
  }
  return low + 1;
}

List<int> _overlaps(int id, List<int> source, List<int> dest) {
  final count = source.length - 1;
  final index = (id - 1) % count;
  final offset = ((id - 1) ~/ count) * (dest.length - 1);
  final first = pageForOrdinal(dest, source[index]);
  final last = pageForOrdinal(dest, source[index + 1] - 1);
  return [for (int i = first; i <= last; i++) offset + i];
}

List<int> foliosFor(int id) => _overlaps(id, madaniStarts, indoStarts);
List<int> pagesForFolio(int id) => _overlaps(id, indoStarts, madaniStarts);
(int, int) verseAt(int n) {
  for (int i = 0; i < chapters.length; i++) {
    if (n < chapters[i]) return (i + 1, n + 1);
    n -= chapters[i];
  }
  throw RangeError('Invalid verse');
}

int? ordinal(String? key) {
  if (key == null) return null;
  final parts = key.split(':');
  if (parts.length != 2) return null;
  final surah = int.tryParse(parts[0]) ?? 0,
      verse = int.tryParse(parts[1]) ?? 0;
  if (surah < 1 || surah > 114 || verse < 1 || verse > chapters[surah - 1]) {
    return null;
  }
  return chapters.take(surah - 1).fold<int>(0, (a, b) => a + b) + verse - 1;
}

String referenceAt(int n) {
  final v = verseAt(n);
  return '${v.$1}:${v.$2}';
}
