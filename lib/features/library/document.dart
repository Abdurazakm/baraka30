import 'dart:convert';

import 'package:quran_flutter/quran_flutter.dart';

import 'catalog.dart';

/// The kinds of passage a published chapter can contain. They describe how the
/// source set the text out. Baraka never adds a passage of its own.
enum PassageKind {
  heading,
  text,
  quote,
  step,
  example,
  mistake,

  /// A documented difference between scholars or schools.
  view,

  /// Detail the source separates from the main text.
  detail,
  image,
}

enum ReferenceRole {
  /// Printed by the author.
  cited,

  /// Found by a reviewer. Shown separately from the author's citations.
  related,
}

class LibraryReference {
  const LibraryReference._({
    required this.printed,
    required this.role,
    this.verses,
    this.hadith,
  });

  factory LibraryReference(Map data) {
    final printed = data['printed'];
    if (printed is! String || printed.trim().isEmpty) {
      throw const FormatException('Invalid reference');
    }
    final role = ReferenceRole.values
        .where((r) => r.name == (data['role'] ?? 'cited'))
        .firstOrNull;
    if (role == null) throw const FormatException('Invalid reference');
    (int, int, int)? verses;
    if (data['quran'] case final value?) {
      verses = verseRange(value);
      if (verses == null) throw const FormatException('Invalid verse');
    }
    String? hadith;
    if (data['hadith'] case final value?) {
      if (value is! String || !RegExp(r'^[0-3]:\d{1,5}$').hasMatch(value)) {
        throw const FormatException('Invalid Hadith');
      }
      hadith = value;
    }
    return LibraryReference._(
      printed: printed,
      role: role,
      verses: verses,
      hadith: hadith,
    );
  }

  /// The citation exactly as printed. Always shown, even with links off.
  final String printed;
  final ReferenceRole role;

  /// Surah, first verse and last verse in a checked range.
  final (int, int, int)? verses;

  /// The report in Baraka's Hadith library.
  final String? hadith;

  bool get opens => verses != null || hadith != null;

  /// Accepts 2:255 or 2:255-257 and only within a real surah.
  static (int, int, int)? verseRange(Object? value) {
    final match = value is String
        ? RegExp(r'^(\d{1,3}):(\d{1,3})(?:-(\d{1,3}))?$').firstMatch(value)
        : null;
    if (match == null) return null;
    final surah = int.parse(match[1]!), from = int.parse(match[2]!);
    final to = match[3] == null ? from : int.parse(match[3]!);
    if (surah < 1 || surah > 114 || from < 1 || to < from) return null;
    if (to > Quran.getSurah(surah).verseCount) return null;
    return (surah, from, to);
  }
}

class LibraryPassage {
  LibraryPassage._(
    this.id,
    this.kind,
    this.text,
    this.label,
    this.language,
    this.references,
    this.notes,
    this.image,
    this.credit,
  );

  final String id;
  final PassageKind kind;

  /// The published words. For an image, its description.
  final String text;

  /// A printed label, such as a step title or the school a view belongs to.
  final String? label;

  /// Set only when a passage is in a different language from the edition.
  final String? language;
  final List<LibraryReference> references;

  /// Footnote identifiers, in the order they are marked.
  final List<String> notes;
  final String? image, credit;
}

class LibraryFootnote {
  const LibraryFootnote(this.mark, this.text);
  final String mark, text;
}

class LibraryQuestion {
  const LibraryQuestion(
    this.id,
    this.text,
    this.options,
    this.answer,
    this.why,
  );
  final String id, text;
  final List<String> options;
  final int answer;
  final String? why;
}

class LibraryDocument {
  LibraryDocument._(this.copy, this.passages, this.footnotes, this.quiz);

  /// Parses a verified chapter. The file must name the edition and chapter it
  /// was published for, so files can never be swapped.
  factory LibraryDocument.parse(
    List<int> bytes,
    LibraryEdition edition,
    LibraryChapter chapter, [
    LibraryRevision? revision,
  ]) {
    final copy = revision ?? chapter.current;
    Never bad(String what) => throw FormatException('Invalid chapter $what');
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map ||
        data['version'] != 1 ||
        data['edition'] != edition.id ||
        data['chapter'] != chapter.id ||
        data['title'] != copy.title) {
      bad('identity');
    }
    final footnotes = <String, LibraryFootnote>{};
    final notes = data['footnotes'] ?? const {};
    if (notes is! Map) bad('footnotes');
    for (final e in notes.entries) {
      if (!libraryId(e.key) ||
          e.value is! Map ||
          e.value['mark'] is! String ||
          e.value['text'] is! String) {
        bad('footnote');
      }
      footnotes[e.key] = LibraryFootnote(e.value['mark'], e.value['text']);
    }
    final rows = data['passages'];
    if (rows is! List || rows.isEmpty) bad('passages');
    final seen = <String>{};
    final passages = [
      for (final row in rows)
        if (row is Map)
          _passage(row, seen, footnotes, copy, bad)
        else
          bad('passage'),
    ];
    final questions = data['quiz'] ?? const [];
    if (questions is! List) bad('quiz');
    final asked = <String>{};
    return LibraryDocument._(
      copy,
      passages,
      footnotes,
      // A quiz needs its own permission. Without it, there is no quiz.
      !edition.uses.contains(LibraryUse.quiz)
          ? const []
          : [
              for (final q in questions)
                if (q is Map) _question(q, asked, bad) else bad('question'),
            ],
    );
  }

  static LibraryPassage _passage(
    Map row,
    Set<String> seen,
    Map<String, LibraryFootnote> footnotes,
    LibraryRevision copy,
    Never Function(String) bad,
  ) {
    final id = row['id'], text = row['text'];
    final kind = PassageKind.values
        .where((k) => k.name == row['kind'])
        .firstOrNull;
    if (!libraryId(id) || !seen.add(id as String) || kind == null) {
      bad('passage');
    }
    if (text is! String || text.trim().isEmpty) bad('text');
    String? optional(String key) {
      final value = row[key];
      if (value == null) return null;
      if (value is! String || value.trim().isEmpty) bad(key);
      return value;
    }

    final image = optional('image');
    if ((kind == PassageKind.image) != (image != null) ||
        image != null && !copy.images.containsKey(image)) {
      bad('image');
    }
    final references = row['references'] ?? const [];
    final notes = row['notes'] ?? const [];
    if (references is! List ||
        notes is! List ||
        !notes.every(footnotes.containsKey)) {
      bad('reference');
    }
    return LibraryPassage._(
      id,
      kind,
      text,
      optional('label'),
      optional('language'),
      [
        for (final r in references)
          if (r is Map) LibraryReference(r) else bad('reference'),
      ],
      notes.cast<String>(),
      image,
      optional('credit'),
    );
  }

  static LibraryQuestion _question(
    Map q,
    Set<String> seen,
    Never Function(String) bad,
  ) {
    final options = q['options'], answer = q['answer'];
    if (!libraryId(q['id']) ||
        !seen.add(q['id']) ||
        q['text'] is! String ||
        (q['text'] as String).trim().isEmpty ||
        options is! List ||
        options.length < 2 ||
        !options.every((o) => o is String && o.trim().isNotEmpty) ||
        answer is! int ||
        answer < 0 ||
        answer >= options.length ||
        q['why'] != null && q['why'] is! String) {
      bad('question');
    }
    return LibraryQuestion(
      q['id'],
      q['text'],
      options.cast<String>(),
      answer,
      q['why'],
    );
  }

  /// The exact copy these words came from.
  final LibraryRevision copy;
  final List<LibraryPassage> passages;
  final Map<String, LibraryFootnote> footnotes;
  final List<LibraryQuestion> quiz;

  LibraryPassage? passage(String? id) =>
      passages.where((p) => p.id == id).firstOrNull;
}
