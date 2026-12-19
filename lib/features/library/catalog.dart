import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';

import '../../services/content_store.dart';
import '../../services/resource_manifest.dart';
import 'subjects.dart';

/// How a published work may be described to a reader. A selected story or a
/// short account is never labelled as a complete biography.
enum LibraryFormat {
  lesson('Lessons'),
  detailed('Detailed biography'),
  short('Short biography'),
  stories('Selected stories');

  const LibraryFormat(this.label);
  final String label;
}

enum LibraryLevel {
  essential('Essential knowledge'),
  practical('Practical knowledge'),
  further('Further learning');

  const LibraryLevel(this.label);
  final String label;
}

/// Each use needs its own recorded permission. Text reuse never implies audio,
/// artwork, quizzes or search indexing.
enum LibraryUse {
  display,
  format,
  offline,
  chapters,
  search,
  audio,
  images,
  quiz;

  static const required = {display, format, offline};
}

final _id = RegExp(r'^[a-z0-9][a-z0-9.-]{0,39}$');
final _hash = RegExp(r'^[a-f0-9]{64}$');
final _language = RegExp(r'^[a-z]{2,3}$');

bool libraryId(Object? value) => value is String && _id.hasMatch(value);

Never _bad(String what) => throw FormatException('Invalid library $what');

String _text(Map data, String key) {
  final value = data[key];
  if (value is! String || value.trim().isEmpty) _bad(key);
  return value;
}

String? _optional(Map data, String key) {
  if (data[key] == null) return null;
  return _text(data, key);
}

String _ident(Map data, [String key = 'id']) {
  final value = data[key];
  if (!libraryId(value)) _bad(key);
  return value as String;
}

List _list(Map data, String key, {bool optional = true}) {
  final value = data[key];
  if (value == null && optional) return const [];
  if (value is! List) _bad(key);
  return value;
}

Uri _link(Map data, String key) {
  final uri = Uri.tryParse(_text(data, key));
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) _bad(key);
  return uri;
}

String _date(Map data, String key) {
  final value = _text(data, key);
  if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(value) ||
      DateTime.tryParse(
            '${value}T00:00:00Z',
          )?.toIso8601String().substring(0, 10) !=
          value) {
    _bad(key);
  }
  return value;
}

T _named<T extends Enum>(List<T> values, Object? name, String what) {
  for (final value in values) {
    if (value.name == name) return value;
  }
  _bad(what);
}

/// A completed review of one exact edition. The content and the language are
/// checked by different people.
class LibraryReview {
  LibraryReview(Map data)
    : content = _text(data, 'content'),
      language = _text(data, 'language'),
      date = _date(data, 'date'),
      scope = _text(data, 'scope') {
    if (content == language) _bad('review');
  }
  final String content, language, date, scope;
}

/// One immutable published file. Its name contains its checksum, so a new
/// revision can never overwrite the copy a reader already has.
class LibraryFile {
  LibraryFile._(this.path, this.bytes, this.hash);

  factory LibraryFile(Map data, String edition, String name, String type) {
    final bytes = data['bytes'], hash = data['sha256'];
    if (bytes is! int || bytes < 1 || bytes > 60000000) _bad('size');
    if (hash is! String || !_hash.hasMatch(hash)) _bad('checksum');
    return LibraryFile._(
      'library/$edition/${hash.substring(0, 12)}/$name.$type',
      bytes,
      hash,
    );
  }

  final String path, hash;
  final int bytes;

  ContentItem item(String group) => ContentItem(path, group, bytes, hash);
}

class LibraryAudio {
  const LibraryAudio(this.file, this.narrator, this.seconds);
  final LibraryFile file;
  final String narrator;
  final int seconds;
}

/// One published copy of a chapter. An earlier copy keeps its own title and
/// pictures, so it still opens after a correction changes them.
class LibraryRevision {
  const LibraryRevision(this.title, this.file, this.images);
  final String title;
  final LibraryFile file;
  final Map<String, LibraryFile> images;

  /// What a reader needs to read this copy offline. Audio is separate.
  List<LibraryFile> get reading => [file, ...images.values];
}

class LibraryChapter {
  LibraryChapter._(
    this.id,
    this.volume,
    this.current,
    this.previous,
    this.audio,
    this.subjects,
    this.level,
    this.words,
  );

  final String id;

  /// Position of the volume in the work, from zero.
  final int volume;
  final LibraryRevision current;

  /// Earlier revisions that remain approved, newest first. They stay readable
  /// until the current one has been verified.
  final List<LibraryRevision> previous;
  final LibraryAudio? audio;
  final Set<String> subjects;
  final LibraryLevel? level;
  final int words;

  String get title => current.title;
  LibraryFile get file => current.file;
  List<LibraryFile> get reading => current.reading;

  /// Files that only earlier revisions use. A restored wording or an unchanged
  /// picture is still in use, so it is never listed here.
  late final List<LibraryFile> retired = () {
    final kept = {for (final file in reading) file.path};
    return [
      for (final copy in previous)
        for (final file in copy.reading)
          if (kept.add(file.path)) file,
    ];
  }();

  /// An unhurried estimate. Shown as approximate.
  int get minutes => (words / 180).ceil().clamp(1, 100000);
}

class LibraryVolume {
  const LibraryVolume(this.title, this.chapters);
  final String? title;
  final List<LibraryChapter> chapters;
}

class LibraryEdition {
  LibraryEdition._(this.data, this._withdrawn)
    : id = _ident(data),
      area = _named(LibraryArea.values, data['area'], 'area'),
      format = _named(LibraryFormat.values, data['format'], 'format'),
      language = _text(data, 'language'),
      work = _ident(data, 'work'),
      title = _text(data, 'title'),
      original = _optional(data, 'original'),
      author = _text(data, 'author'),
      translator = _optional(data, 'translator'),
      publisher = _text(data, 'publisher'),
      edition = _text(data, 'edition'),
      published = _optional(data, 'published'),
      rights = _text(data, 'rights'),
      license = _text(data, 'license'),
      source = _link(data, 'source'),
      school = _optional(data, 'school'),
      limits = _optional(data, 'limits'),
      review = LibraryReview(
        data['review'] is Map ? data['review'] as Map : _bad('review'),
      ),
      uses = {
        for (final use in _list(data, 'uses'))
          _named(LibraryUse.values, use, 'permission'),
      } {
    if (!_language.hasMatch(language)) _bad('language');
    if (!uses.containsAll(LibraryUse.required)) _bad('permission');
    if ((area == LibraryArea.essentials) != (format == LibraryFormat.lesson)) {
      _bad('format');
    }
    final seen = <String>{};
    final parts = _list(data, 'volumes', optional: false);
    if (parts.isEmpty) _bad('volumes');
    volumes = [
      for (final (i, part) in parts.indexed)
        LibraryVolume(part is Map ? _optional(part, 'title') : _bad('volume'), [
          for (final row in _list(part, 'chapters', optional: false))
            _chapter(row, i, seen),
        ]),
    ];
    if (volumes.any((v) => v.chapters.isEmpty)) _bad('chapters');
  }

  LibraryChapter _chapter(Object? row, int volume, Set<String> seen) {
    if (row is! Map) _bad('chapter');
    final id = _ident(row);
    if (!seen.add(id)) _bad('chapter');
    final words = row['words'];
    if (words is! int || words < 1) _bad('words');
    final sound = row['audio'];
    if (sound != null && (sound is! Map || !uses.contains(LibraryUse.audio))) {
      _bad('media');
    }
    final current = _revision(row, id);
    final subjects = {
      for (final subject in _list(row, 'subjects', optional: false))
        libraryId(subject) ? subject as String : _bad('subject'),
    };
    if (subjects.isEmpty) _bad('subjects');
    return LibraryChapter._(
      id,
      volume,
      current,
      [
        for (final old in _list(row, 'previous'))
          if (_revision(old is Map ? old : _bad('revision'), id) case final copy
              when copy.file.hash != current.file.hash &&
                  !copy.reading.any((f) => _withdrawn.contains(f.hash)))
            copy,
      ],
      sound is Map && !_withdrawn.contains(sound['sha256'])
          ? LibraryAudio(
              LibraryFile(sound, this.id, id, 'mp3'),
              _text(sound, 'narrator'),
              sound['seconds'] is int ? sound['seconds'] as int : _bad('audio'),
            )
          : null,
      subjects,
      row['level'] == null
          ? null
          : _named(LibraryLevel.values, row['level'], 'level'),
      words,
    );
  }

  LibraryRevision _revision(Map row, String chapter) {
    final images = row['images'] ?? const {};
    if (images is! Map ||
        images.isNotEmpty && !uses.contains(LibraryUse.images)) {
      _bad('media');
    }
    return LibraryRevision(
      _text(row, 'title'),
      LibraryFile(row, id, chapter, 'json'),
      {
        for (final e in images.entries)
          libraryId(e.key) ? e.key as String : _bad('image'): LibraryFile(
            e.value is Map ? e.value as Map : _bad('image'),
            id,
            '$chapter-${e.key}',
            _named(_ImageType.values, (e.value as Map)['type'], 'image').name,
          ),
      },
    );
  }

  final Map data;
  final Set<String> _withdrawn;
  final String id, language, work, title, author, publisher, edition;
  final String rights, license;
  final String? original, translator, published, school;

  /// The publisher's or reviewer's note about gaps in this account.
  final String? limits;
  final LibraryArea area;
  final LibraryFormat format;
  final Uri source;
  final LibraryReview review;
  final Set<LibraryUse> uses;
  late final List<LibraryVolume> volumes;

  late final List<LibraryChapter> chapters = [
    for (final volume in volumes) ...volume.chapters,
  ];

  late final Set<String> subjects = {for (final c in chapters) ...c.subjects};

  LibraryChapter? chapter(String? id) =>
      chapters.where((c) => c.id == id).firstOrNull;

  Iterable<LibraryChapter> about(String? subject) => subject == null
      ? chapters
      : chapters.where((c) => c.subjects.contains(subject));

  /// Withdrawn text or pictures remove the whole edition. A reader must never
  /// be left with a chapter that looks complete but is not.
  bool get _whole => chapters.every(
    (c) => c.reading.every((file) => !_withdrawn.contains(file.hash)),
  );
}

enum _ImageType { png, jpg, webp }

/// A labelled link to a reviewed original. It is never a saved lesson.
class LibraryLink {
  LibraryLink(Map data)
    : id = _ident(data),
      area = _named(LibraryArea.values, data['area'], 'area'),
      subjects = {
        for (final s in _list(data, 'subjects', optional: false))
          libraryId(s) ? s as String : _bad('subject'),
      },
      language = _text(data, 'language'),
      title = _text(data, 'title'),
      provider = _text(data, 'provider'),
      url = _link(data, 'url'),
      review = LibraryReview(
        data['review'] is Map ? data['review'] as Map : _bad('review'),
      );
  final String id, language, title, provider;
  final LibraryArea area;
  final Set<String> subjects;
  final Uri url;
  final LibraryReview review;
}

/// A reviewed name, with its verified spellings and collections.
class LibraryPerson {
  LibraryPerson(Map data)
    : id = _ident(data),
      names = {
        for (final e
            in (data['names'] is Map ? data['names'] as Map : _bad('names'))
                .entries)
          e.key as String: e.value as String,
      },
      variants = [
        for (final v in _list(data, 'variants')) v is String ? v : _bad('name'),
      ],
      collections = {
        for (final c in _list(data, 'collections'))
          _named(CompanionGroup.values, c, 'collection'),
      } {
    if (names['ar'] == null ||
        names['en'] == null ||
        names.values.any((n) => n.trim().isEmpty)) {
      _bad('name');
    }
  }
  final String id;
  final Map<String, String> names;
  final List<String> variants;
  final Set<CompanionGroup> collections;
}

enum Certainty {
  established('Established'),
  approximate('Approximate'),
  disputed('Scholars differ'),
  unknown('Not known');

  const Certainty(this.label);
  final String label;
}

/// A reviewed event, relationship or place. Each one carries its source and
/// how certain it is. Nothing is inferred from the order of records.
class HistoryRecord {
  HistoryRecord(Map data, this.kind)
    : id = _ident(data),
      area = _named(LibraryArea.values, data['area'], 'area'),
      certainty = _named(Certainty.values, data['certainty'], 'certainty'),
      source = _text(data, 'source'),
      titles = _strings(data['titles']),
      notes = data['notes'] == null ? const {} : _strings(data['notes']),
      dates = data['dates'] == null ? const {} : _strings(data['dates']),
      subjects = {
        for (final s in _list(data, 'subjects'))
          libraryId(s) ? s as String : _bad('subject'),
      },
      from = kind == HistoryKind.relation ? _ident(data, 'from') : null,
      to = kind == HistoryKind.relation ? _ident(data, 'to') : null,
      names = {
        for (final e
            in (data['names'] is Map?
                    ? data['names'] as Map? ?? const {}
                    : _bad('names'))
                .entries)
          libraryId(e.key) ? e.key as String : _bad('names'): _strings(e.value),
      },
      passage = data['passage'] == null
          ? null
          : LibraryPassageRef.parse(data['passage']),
      latitude = _degrees(data['latitude'], 90),
      longitude = _degrees(data['longitude'], 180) {
    if ((latitude == null) != (longitude == null)) _bad('place');
    // An uncertain site is described in words. It never gets a marker.
    if (latitude != null &&
        certainty != Certainty.established &&
        certainty != Certainty.approximate) {
      _bad('place');
    }
  }

  static Map<String, String> _strings(Object? value) {
    if (value is! Map || value['en'] is! String) _bad('text');
    return {
      for (final e in value.entries)
        e.key as String: e.value is String && (e.value as String).trim() != ''
            ? e.value as String
            : _bad('text'),
    };
  }

  /// Stored in thousandths of a degree, which is about 100 metres.
  static double? _degrees(Object? value, int limit) {
    if (value == null) return null;
    if (value is! int || value.abs() > limit * 1000) _bad('place');
    return value / 1000;
  }

  final HistoryKind kind;
  final String id, source;
  final LibraryArea area;
  final Certainty certainty;
  final Map<String, String> titles, notes, dates;
  final Set<String> subjects;
  final String? from, to;

  /// Reviewed names for relatives who have no page of their own.
  final Map<String, Map<String, String>> names;
  final LibraryPassageRef? passage;
  final double? latitude, longitude;
}

enum HistoryKind { event, relation, place }

class LibraryPassageRef {
  const LibraryPassageRef(this.edition, this.chapter, this.passage);
  factory LibraryPassageRef.parse(Object? value) {
    final parts = value is String ? value.split('/') : const <String>[];
    if (parts.length != 3 || !parts.every(libraryId)) _bad('passage');
    return LibraryPassageRef(parts[0], parts[1], parts[2]);
  }
  final String edition, chapter, passage;
}

/// The published catalog. Every record must match a pinned approval before it
/// exists for the rest of the app, and a withdrawal removes it again.
class LibraryCatalog {
  LibraryCatalog._({
    required this.revision,
    required this.editions,
    required this.links,
    required this.people,
    required this.history,
    required this.withheld,
  });

  static const asset = 'assets/data/library.json';
  static LibraryCatalog? _shared;
  static Future<LibraryCatalog> load() async =>
      _shared ??= LibraryCatalog.parse(await rootBundle.loadString(asset));

  final String revision;
  final List<LibraryEdition> editions;
  final List<LibraryLink> links;
  final List<LibraryPerson> people;
  final List<HistoryRecord> history;

  /// Records that were present without a matching approval.
  final int withheld;

  /// The exact bytes an approval covers.
  static List<int> canonical(Object? record) => utf8.encode(jsonEncode(record));
  static String digest(Object? record) =>
      sha256.convert(canonical(record)).toString();

  factory LibraryCatalog.parse(
    String raw, {
    Map<String, String> manifest = approvedDigests,
    Set<String> withdrawn = withdrawnDigests,
  }) {
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1) _bad('catalog');
    final revision = data['revision'];
    if (revision is! String ||
        revision.isNotEmpty && !RegExp(r'^[a-f0-9]{40}$').hasMatch(revision)) {
      _bad('revision');
    }
    var withheld = 0;
    bool approved(String id, Object? record) {
      final ok = matchesReview(
        id,
        canonical(record),
        manifest: manifest,
        withdrawn: withdrawn,
      );
      if (!ok) withheld++;
      return ok;
    }

    List<T> each<T>(String key, String prefix, T Function(Map) make) {
      final seen = <Object?>{};
      return [
        for (final row in _list(data, key))
          if (row is Map &&
              approved('$prefix/${row['id']}', row) &&
              seen.add(row['id']))
            make(row),
      ];
    }

    final editions = [
      for (final edition in each(
        'editions',
        'library',
        (row) => LibraryEdition._(row, withdrawn),
      ))
        if (edition._whole) edition,
    ];
    if (editions.isNotEmpty && revision.isEmpty) _bad('revision');
    final people = each('people', 'library-person', LibraryPerson.new);
    final history = [
      for (final (key, kind) in const [
        ('events', HistoryKind.event),
        ('relations', HistoryKind.relation),
        ('places', HistoryKind.place),
      ])
        ...each(key, 'library-history', (row) => HistoryRecord(row, kind)),
    ];
    // A family link without both reviewed names would only mislead.
    bool named(HistoryRecord r, String id) =>
        r.names.containsKey(id) ||
        people.any((p) => p.id == id) ||
        areaSubjects(r.area).any((s) => s.id == id);
    final shown = [
      for (final r in history)
        if (r.kind != HistoryKind.relation ||
            named(r, r.from!) && named(r, r.to!))
          r,
    ];
    return LibraryCatalog._(
      revision: revision,
      editions: editions,
      links: each('links', 'library-link', LibraryLink.new),
      people: people,
      history: shown,
      withheld: withheld + history.length - shown.length,
    );
  }

  LibraryEdition? edition(String? id) =>
      editions.where((e) => e.id == id).firstOrNull;

  Iterable<LibraryEdition> inArea(LibraryArea area) =>
      editions.where((e) => e.area == area);

  /// Languages that actually have an approved edition, in catalog order.
  List<String> languages(LibraryArea area, [String? subject]) => {
    for (final e in inArea(area))
      if (subject == null || e.subjects.contains(subject)) e.language,
  }.toList();

  /// Detailed first, then short, then selected stories. The requested
  /// language only. Another language is never substituted.
  List<LibraryEdition> choices(
    LibraryArea area,
    String language, {
    String? subject,
  }) => [
    for (final e in inArea(area))
      if (e.language == language &&
          (subject == null || e.subjects.contains(subject)))
        e,
  ]..sort((a, b) => a.format.index.compareTo(b.format.index));

  Iterable<LibraryLink> linksFor(
    LibraryArea area,
    String subject,
    String language,
  ) => links.where(
    (l) =>
        l.area == area &&
        l.language == language &&
        l.subjects.contains(subject),
  );
}
