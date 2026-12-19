import 'dart:convert';

import '../streak/records.dart' show streakDate;
import 'catalog.dart';
import 'subjects.dart';

const _limit = 5000000;

/// Passage identifiers used as keys in a reader's own record.
String passageKey(String chapter, String passage) => '$chapter/$passage';

bool _key(Object? value) {
  final parts = value is String ? value.split('/') : const <String>[];
  return parts.length == 2 && parts.every(libraryId);
}

Never _bad() => throw const FormatException('Invalid library record');

int _time(Object? value) => value is int && value >= 0 ? value : _bad();
String _date(Object? value) =>
    value is String && streakDate(value) ? value : _bad();

Map<String, T> _map<T>(
  Object? value,
  bool Function(Object?) key,
  T Function(Object?) read,
) {
  if (value == null) return {};
  if (value is! Map) _bad();
  return {
    for (final e in value.entries)
      key(e.key) ? e.key as String : _bad(): read(e.value),
  };
}

/// Where a reader stopped in one chapter. The anchor is a passage and a
/// fraction of its height, so changing the text size keeps the same place.
class LibraryPlace {
  const LibraryPlace(this.passage, this.fraction, this.at);
  factory LibraryPlace.fromJson(Object? value) {
    if (value is! List || value.length != 3 || !libraryId(value[0])) _bad();
    final part = value[1];
    if (part is! int || part < 0 || part > 1000) _bad();
    return LibraryPlace(value[0], part / 1000, _time(value[2]));
  }
  final String passage;
  final double fraction;
  final int at;
  List<Object> toJson() => [
    passage,
    (fraction.clamp(0.0, 1.0) * 1000).round(),
    at,
  ];
}

/// A private mark on published text. The words are kept so the mark can be
/// found again if an approved correction changes the passage.
class LibraryHighlight {
  const LibraryHighlight(this.start, this.text, this.at);
  factory LibraryHighlight.fromJson(Object? value) {
    if (value is! List ||
        value.length != 3 ||
        value[0] is! int ||
        value[0] < 0 ||
        value[1] is! String ||
        (value[1] as String).isEmpty) {
      _bad();
    }
    return LibraryHighlight(value[0], value[1], _time(value[2]));
  }
  final int start;
  final String text;
  final int at;
  int get end => start + text.length;
  List<Object> toJson() => [start, text, at];

  /// The current range, or null when these words are no longer in the passage.
  (int, int)? within(String passage) {
    if (end <= passage.length && passage.substring(start, end) == text) {
      return (start, end);
    }
    final moved = passage.indexOf(text);
    return moved < 0 ? null : (moved, moved + text.length);
  }
}

class LibraryNote {
  const LibraryNote(this.text, this.at);
  factory LibraryNote.fromJson(Object? value) {
    if (value is! List || value.length != 2 || value[0] is! String) _bad();
    return LibraryNote(value[0], _time(value[1]));
  }
  final String text;
  final int at;
  List<Object> toJson() => [text, at];
}

class LibraryScore {
  const LibraryScore(this.correct, this.total, this.at);
  factory LibraryScore.fromJson(Object? value) {
    if (value is! List ||
        value.length != 3 ||
        value[0] is! int ||
        value[1] is! int ||
        value[0] < 0 ||
        value[0] > value[1]) {
      _bad();
    }
    return LibraryScore(value[0], value[1], _time(value[2]));
  }
  final int correct, total, at;
  List<Object> toJson() => [correct, total, at];
}

/// Everything a reader has done in one exact edition. It is kept apart from
/// the published files, so removing or replacing them leaves it intact.
class LibraryRecord {
  const LibraryRecord({
    this.places = const {},
    this.done = const {},
    this.bookmarks = const {},
    this.highlights = const {},
    this.notes = const {},
    this.scores = const {},
  });

  static const prefix = 'shelf.v1.';
  static String keyFor(String edition) => '$prefix$edition';

  final Map<String, LibraryPlace> places;

  /// Chapters the reader has finished, with the local date of the latest time.
  /// A date stays the same after travel, so a correction finds its own day.
  final Map<String, String> done;
  final Map<String, int> bookmarks;
  final Map<String, List<LibraryHighlight>> highlights;
  final Map<String, LibraryNote> notes;
  final Map<String, LibraryScore> scores;

  LibraryRecord copy({
    Map<String, LibraryPlace>? places,
    Map<String, String>? done,
    Map<String, int>? bookmarks,
    Map<String, List<LibraryHighlight>>? highlights,
    Map<String, LibraryNote>? notes,
    Map<String, LibraryScore>? scores,
  }) => LibraryRecord(
    places: places ?? this.places,
    done: done ?? this.done,
    bookmarks: bookmarks ?? this.bookmarks,
    highlights: highlights ?? this.highlights,
    notes: notes ?? this.notes,
    scores: scores ?? this.scores,
  );

  /// The chapter read most recently, optionally among [chapters] only.
  String? latest([Iterable<String>? chapters]) {
    final allowed = chapters?.toSet();
    String? best;
    for (final e in places.entries) {
      if (allowed != null && !allowed.contains(e.key)) continue;
      if (best == null || e.value.at > places[best]!.at) best = e.key;
    }
    return best;
  }

  int get readAt => places.values.fold(0, (a, p) => p.at > a ? p.at : a);

  String encode() => jsonEncode({
    'version': 1,
    'places': {for (final e in places.entries) e.key: e.value.toJson()},
    'done': done,
    'bookmarks': bookmarks,
    'highlights': {
      for (final e in highlights.entries)
        e.key: [for (final h in e.value) h.toJson()],
    },
    'notes': {for (final e in notes.entries) e.key: e.value.toJson()},
    'scores': {for (final e in scores.entries) e.key: e.value.toJson()},
  });

  factory LibraryRecord.decode(String? raw) {
    if (raw == null) return const LibraryRecord();
    if (raw.length > _limit) _bad();
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1) _bad();
    return LibraryRecord(
      places: _map(data['places'], libraryId, LibraryPlace.fromJson),
      done: _map(data['done'], libraryId, _date),
      bookmarks: _map(data['bookmarks'], _key, _time),
      highlights: _map(
        data['highlights'],
        _key,
        (v) => [
          for (final h in v is List ? v : _bad()) LibraryHighlight.fromJson(h),
        ],
      ),
      notes: _map(data['notes'], _key, LibraryNote.fromJson),
      scores: _map(data['scores'], libraryId, LibraryScore.fromJson),
    );
  }

  /// Combine two copies of one record. Nothing private is dropped, and the
  /// most recent place, note or score is kept.
  LibraryRecord merge(LibraryRecord other) {
    Map<String, T> newest<T>(
      Map<String, T> a,
      Map<String, T> b,
      Comparable<Object> Function(T) at,
    ) {
      final result = {...a};
      for (final e in b.entries) {
        final old = result[e.key];
        if (old == null || at(e.value).compareTo(at(old)) > 0) {
          result[e.key] = e.value;
        }
      }
      return result;
    }

    final marks = {
      for (final e in highlights.entries) e.key: [...e.value],
    };
    for (final e in other.highlights.entries) {
      final list = marks[e.key] ??= [];
      for (final mark in e.value) {
        if (!list.any((m) => m.start == mark.start && m.text == mark.text)) {
          list.add(mark);
        }
      }
    }
    return LibraryRecord(
      places: newest(places, other.places, (p) => p.at),
      done: newest(done, other.done, (d) => d),
      bookmarks: {...other.bookmarks, ...bookmarks},
      highlights: marks,
      notes: newest(notes, other.notes, (n) => n.at),
      scores: newest(scores, other.scores, (s) => s.at),
    );
  }
}

/// Text and layout choices shared by every book in the library.
class LibraryType {
  const LibraryType({
    this.size = 0,
    this.spacing = 1,
    this.margin = 1,
    this.paper = LibraryPaper.app,
  });
  static const sizes = (-2, 6);

  /// Steps of two points from the normal reading size.
  final int size;
  final int spacing, margin;
  final LibraryPaper paper;
  double get leading => const [1.45, 1.7, 1.95, 2.25][spacing];
  double get inset => const [14.0, 22.0, 34.0][margin];
  bool get valid =>
      size >= sizes.$1 &&
      size <= sizes.$2 &&
      spacing >= 0 &&
      spacing < 4 &&
      margin >= 0 &&
      margin < 3;

  LibraryType copy({
    int? size,
    int? spacing,
    int? margin,
    LibraryPaper? paper,
  }) => LibraryType(
    size: size ?? this.size,
    spacing: spacing ?? this.spacing,
    margin: margin ?? this.margin,
    paper: paper ?? this.paper,
  );
}

enum LibraryPaper {
  app('Match the app'),
  light('Light'),
  parchment('Parchment'),
  sepia('Sepia'),
  dark('Dark');

  const LibraryPaper(this.label);
  final String label;
}

class LibrarySettings {
  const LibrarySettings({
    this.languages = const {},
    this.choices = const {},
    this.type = const LibraryType(),
    this.links = true,
  });
  static const key = 'shelf.settings.v1';

  /// The content language chosen for each area.
  final Map<LibraryArea, String> languages;

  /// The exact edition a reader chose, by area, subject and language.
  final Map<String, String> choices;
  final LibraryType type;

  /// Interactive reference links. Printed citations stay visible either way.
  final bool links;

  static String choiceKey(LibraryArea area, String? subject, String language) =>
      '${area.name}/${subject ?? 'all'}/$language';

  LibrarySettings copy({
    Map<LibraryArea, String>? languages,
    Map<String, String>? choices,
    LibraryType? type,
    bool? links,
  }) => LibrarySettings(
    languages: languages ?? this.languages,
    choices: choices ?? this.choices,
    type: type ?? this.type,
    links: links ?? this.links,
  );

  String encode() => jsonEncode({
    'version': 1,
    'languages': {for (final e in languages.entries) e.key.name: e.value},
    'choices': choices,
    'type': [type.size, type.spacing, type.margin, type.paper.name],
    'links': links,
  });

  factory LibrarySettings.decode(String? raw) {
    if (raw == null) return const LibrarySettings();
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1 || data['links'] is! bool) _bad();
    final type = data['type'];
    if (type is! List ||
        type.length != 4 ||
        !type.take(3).every((v) => v is int)) {
      _bad();
    }
    final look = LibraryType(
      size: type[0],
      spacing: type[1],
      margin: type[2],
      paper:
          LibraryPaper.values.where((p) => p.name == type[3]).firstOrNull ??
          _bad(),
    );
    if (!look.valid) _bad();
    final areas = LibraryArea.values.asNameMap();
    final code = RegExp(r'^[a-z]{2,3}$');
    String language(Object? v) => v is String && code.hasMatch(v) ? v : _bad();
    return LibrarySettings(
      languages: {
        for (final e in _map(
          data['languages'],
          areas.containsKey,
          language,
        ).entries)
          areas[e.key]!: e.value,
      },
      choices: _map(data['choices'], (k) {
        final parts = k is String ? k.split('/') : const <String>[];
        return parts.length == 3 &&
            areas.containsKey(parts[0]) &&
            libraryId(parts[1]) &&
            code.hasMatch(parts[2]);
      }, (v) => libraryId(v) ? v as String : _bad()),
      type: look,
      links: data['links'],
    );
  }

  LibrarySettings merge(LibrarySettings other) => copy(
    languages: {...other.languages, ...languages},
    choices: {...other.choices, ...choices},
  );
}

/// Backup rules. Published files and reminder delivery are never included.
class LibraryArchive {
  static bool owns(String key) =>
      key == LibrarySettings.key ||
      key.startsWith(LibraryRecord.prefix) &&
          libraryId(key.substring(LibraryRecord.prefix.length));

  static bool valid(String key, Object? value) {
    if (value is! String || value.length > _limit) return false;
    try {
      _read(key, value);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Object _read(String key, String raw) => key == LibrarySettings.key
      ? LibrarySettings.decode(raw)
      : LibraryRecord.decode(raw);

  static String combine(
    String key,
    Object? local,
    String incoming, {
    required bool replace,
  }) {
    final next = _read(key, incoming);
    Object? old;
    try {
      old = local is String ? _read(key, local) : null;
    } catch (_) {
      return incoming;
    }
    return switch ((old, next)) {
      (final LibraryRecord a, final LibraryRecord b) =>
        (replace ? b.merge(a) : a.merge(b)).encode(),
      (final LibrarySettings a, final LibrarySettings b) =>
        (replace ? b.merge(a) : a.merge(b)).encode(),
      _ => incoming,
    };
  }
}
