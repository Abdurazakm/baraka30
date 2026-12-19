import '../../services/language_catalog.dart';
import '../../services/quran_finder.dart' show searchForm, westernDigits;
import 'catalog.dart';
import 'files.dart';
import 'subjects.dart';

/// Everyday words that say nothing about the topic of a question.
const _common = {
  ...{'i', 'my', 'me', 'the', 'a', 'an', 'to', 'for', 'in', 'on', 'of', 'is'},
  ...{'am', 'are', 'was', 'do', 'did', 'does', 'how', 'what', 'when', 'where'},
  ...{'can', 'should', 'if', 'and', 'or', 'it', 'that', 'this', 'with', 'next'},
};

String _plain(String text) =>
    searchForm(westernDigits(text)).replaceAll(RegExp("['’ʼ‘`ʿʾ]"), '');

/// The words worth matching, or every word when all of them are common.
List<String> searchWords(String query) {
  final all = _plain(query)
      .split(RegExp(r'[\s\p{P}]+', unicode: true))
      .where((w) => w.isNotEmpty)
      .toSet()
      .toList();
  final useful = [
    for (final w in all)
      if (!_common.contains(w)) w,
  ];
  return useful.isEmpty ? all : useful;
}

/// How much of the query a subject covers, from 0 to 1.
double _cover(List<String> words, String text) {
  if (words.isEmpty) return 0;
  final plain = _plain(text);
  return words.where(plain.contains).length / words.length;
}

/// Search titles and synonyms in the reader's language and in English.
List<T> _ranked<T>(
  Iterable<T> items,
  String query,
  String Function(T) text,
  double least,
) {
  final words = searchWords(query);
  final found = [
    for (final (i, item) in items.indexed)
      if (_cover(words, text(item)) case final score when score >= least)
        (item, score, i),
  ]..sort((a, b) => a.$2 == b.$2 ? a.$3.compareTo(b.$3) : b.$2.compareTo(a.$2));
  return [for (final row in found) row.$1];
}

String subjectText(LibrarySubject s, AppLanguage language) => [
  s.title,
  language.localize(s.title),
  s.arabic ?? '',
  if (s.detail case final detail?) ...[detail, language.localize(detail)],
  s.keywords,
].join(' ');

List<LibrarySubject> findSubjects(
  Iterable<LibrarySubject> subjects,
  String query,
  AppLanguage language, {
  double least = .5,
}) => _ranked(subjects, query, (s) => subjectText(s, language), least);

List<LibraryPerson> findPeople(Iterable<LibraryPerson> people, String query) =>
    _ranked(
      people,
      query,
      (p) => [...p.names.values, ...p.variants].join(' '),
      1,
    );

/// Published chapters in one language whose title or subject matches.
List<(LibraryEdition, LibraryChapter)> findChapters(
  LibraryCatalog catalog,
  LibraryArea area,
  String language,
  String query,
  AppLanguage interface,
) => _ranked(
  [
    for (final e in catalog.choices(area, language))
      for (final c in e.chapters) (e, c),
  ],
  query,
  (row) => [
    row.$2.title,
    for (final s in areaSubjects(area))
      if (row.$2.subjects.contains(s.id)) subjectText(s, interface),
  ].join(' '),
  .6,
);

class BookHit {
  const BookHit(
    this.chapter,
    this.passage,
    this.before,
    this.match,
    this.after,
  );
  final LibraryChapter chapter;

  /// Null when the title matched.
  final String? passage;
  final String before, match, after;
}

class BookSearch {
  const BookSearch(
    this.hits,
    this.searched,
    this.total,
    this.more, {
    this.indexed = true,
  });
  final List<BookHit> hits;

  /// Chapters whose full text was searched, out of the whole work.
  final int searched, total;
  final bool more;

  /// False when the edition's permission covers chapter titles only.
  final bool indexed;
  bool get complete => searched == total;
}

/// Search one edition. Only chapters saved on this device can be searched in
/// full, and the result says how many that was.
Future<BookSearch> searchBook(
  LibraryFiles files,
  LibraryEdition edition,
  String query, {
  int limit = 100,
  bool Function()? cancelled,
}) async {
  final words = searchWords(query);
  final hits = <BookHit>[];
  var searched = 0, more = false;
  final indexed = edition.uses.contains(LibraryUse.search);
  if (words.isEmpty) {
    return BookSearch(
      hits,
      0,
      edition.chapters.length,
      false,
      indexed: indexed,
    );
  }
  for (final chapter in edition.chapters) {
    if (cancelled?.call() == true) break;
    if (words.every(_plain(chapter.title).contains)) {
      hits.add(BookHit(chapter, null, '', chapter.title, ''));
    }
    if (!indexed) continue;
    try {
      final document = await files.chapter(edition, chapter, savedOnly: true);
      searched++;
      for (final p in document.passages) {
        final text = [
          p.text,
          for (final n in p.notes) ?document.footnotes[n]?.text,
        ].join('\n');
        if (!words.every(_plain(text).contains)) continue;
        if (hits.length >= limit) {
          more = true;
          break;
        }
        hits.add(_excerpt(chapter, p.id, text, words.first));
      }
    } on Exception {
      // A chapter that is missing or damaged is not counted as searched.
      continue;
    }
  }
  return BookSearch(
    hits,
    searched,
    edition.chapters.length,
    more,
    indexed: indexed,
  );
}

BookHit _excerpt(
  LibraryChapter chapter,
  String passage,
  String text,
  String word,
) {
  final exact = text.toLowerCase().indexOf(word);
  // Vowel marks can separate the search form from the printed words. Then the
  // excerpt starts at the beginning of the passage.
  final at = exact < 0 ? 0 : exact;
  final end = exact < 0 ? 0 : at + word.length;
  var from = at - 60 < 0 ? 0 : at - 60;
  while (from > 0 && from < at && text[from] != ' ') {
    from++;
  }
  final to = end + 120 > text.length ? text.length : end + 120;
  return BookHit(
    chapter,
    passage,
    '${from > 0 ? '…' : ''}${text.substring(from, at)}',
    text.substring(at, end),
    '${text.substring(end, to)}${to < text.length ? '…' : ''}',
  );
}
