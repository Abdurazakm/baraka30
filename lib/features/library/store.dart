import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/saved_values.dart';
import '../streak/records.dart';
import '../streak/store.dart';
import 'catalog.dart';
import 'record.dart';
import 'subjects.dart';

/// A reader's own records: places, bookmarks, highlights, notes and choices.
/// One instance per preferences store, shared by every route into a book.
class LibraryShelf extends ChangeNotifier {
  static final _instances = Expando<LibraryShelf>();
  factory LibraryShelf(SharedPreferences prefs) =>
      _instances[prefs] ??= LibraryShelf._(prefs);
  LibraryShelf._(this.prefs);

  final SharedPreferences prefs;

  /// Replaced only by tests.
  static DateTime Function() clock = DateTime.now;
  static int get _now => clock().millisecondsSinceEpoch;

  /// A note or place that did not reach storage must never look saved.
  late final _values = SavedValues(prefs);
  final _parsed = <String, (String, Object)>{};

  /// Parse from the saved text whenever it changes. A restore or another
  /// screen can never be overwritten by an older copy in memory.
  T _load<T extends Object>(String key, T Function(String?) decode) {
    final raw = _values.text(key);
    if (raw == null) return decode(null);
    final cached = _parsed[key];
    if (cached != null && cached.$1 == raw) return cached.$2 as T;
    final value = decode(raw);
    _parsed[key] = (raw, value);
    return value;
  }

  /// Text choices hold nothing private. When they cannot be read, the usual
  /// ones are used and the next change repairs them.
  LibrarySettings get settings {
    try {
      return _load(LibrarySettings.key, LibrarySettings.decode);
    } on Exception {
      return const LibrarySettings();
    }
  }

  LibraryRecord record(String edition) =>
      _load(LibraryRecord.keyFor(edition), LibraryRecord.decode);

  Future<void> _tail = Future.value();
  Future<void> _queue(Future<void> Function() action) {
    final job = _tail.then((_) => action());
    _tail = job.then<void>((_) {}, onError: (Object _) {});
    return job;
  }

  Future<void> _write(String key, String value) async {
    try {
      await _values.write(key, value);
    } finally {
      notifyListeners();
    }
  }

  Future<void> _change(
    String edition,
    LibraryRecord Function(LibraryRecord) change,
  ) => _queue(
    () =>
        _write(LibraryRecord.keyFor(edition), change(record(edition)).encode()),
  );

  Future<void> configure(LibrarySettings Function(LibrarySettings) change) =>
      _queue(() => _write(LibrarySettings.key, change(settings).encode()));

  // --- Reading -----------------------------------------------------------

  Future<void> remember(
    String edition,
    String chapter,
    String passage,
    double fraction,
  ) => _change(
    edition,
    (r) => r.copy(
      places: {...r.places, chapter: LibraryPlace(passage, fraction, _now)},
    ),
  );

  /// Mark a chapter finished and report it to the private streak. Reading it
  /// again on another day counts that day too.
  Future<void> finish(LibraryEdition edition, String chapter) async {
    final date = StreakStore.today;
    await _change(edition.id, (r) => r.copy(done: {...r.done, chapter: date}));
    await StreakStore(
      prefs,
    ).credit(activity(edition.area), streakRef(edition.id, chapter));
  }

  /// Correct the latest completion, including its credit on that day.
  Future<void> unfinish(LibraryEdition edition, String chapter) async {
    final date = record(edition.id).done[chapter];
    if (date == null) return;
    await _change(
      edition.id,
      (r) => r.copy(done: {...r.done}..remove(chapter)),
    );
    await StreakStore(prefs).credit(
      activity(edition.area),
      streakRef(edition.id, chapter),
      removedFrom: date,
    );
  }

  /// A reading session the reader has chosen to finish partway through. The
  /// chapter itself stays open.
  Future<void> session(LibraryEdition edition, String chapter) => StreakStore(
    prefs,
  ).complete(activity(edition.area), streakRef(edition.id, chapter));

  bool sessionDone(LibraryEdition edition, String chapter) {
    try {
      return StreakStore(
        prefs,
      ).finished(activity(edition.area), streakRef(edition.id, chapter));
    } on Exception {
      return false;
    }
  }

  /// Whether finishing a session would be recorded at all.
  bool get counts {
    try {
      return StreakStore(prefs).tracking;
    } on Exception {
      return false;
    }
  }

  static StreakActivity activity(LibraryArea area) => switch (area) {
    LibraryArea.essentials => StreakActivity.essentials,
    LibraryArea.prophets => StreakActivity.prophets,
    LibraryArea.sahaba => StreakActivity.sahaba,
    LibraryArea.seerah => StreakActivity.seerah,
  };

  static String streakRef(String edition, String chapter) =>
      streakSafeReference('book:$edition:$chapter');

  // --- Annotations -------------------------------------------------------

  Future<void> bookmark(String edition, String key, bool on) =>
      _change(edition, (r) {
        final next = {...r.bookmarks};
        if (on) {
          next[key] = _now;
        } else {
          next.remove(key);
        }
        return r.copy(bookmarks: next);
      });

  Future<void> highlight(String edition, String key, int start, String text) =>
      _change(edition, (r) {
        final end = start + text.length;
        // A wider mark replaces the smaller ones inside it.
        final old = r.highlights[key] ?? const [];
        if (old.any((m) => m.start <= start && m.end >= end)) return r;
        return r.copy(
          highlights: {
            ...r.highlights,
            key: [
              for (final m in old)
                if (m.start < start || m.end > end) m,
              LibraryHighlight(start, text, _now),
            ]..sort((a, b) => a.start.compareTo(b.start)),
          },
        );
      });

  Future<void> removeHighlight(String edition, String key, int index) =>
      _change(edition, (r) {
        final rest = [...?r.highlights[key]];
        if (index < 0 || index >= rest.length) return r;
        rest.removeAt(index);
        final next = {...r.highlights};
        if (rest.isEmpty) {
          next.remove(key);
        } else {
          next[key] = rest;
        }
        return r.copy(highlights: next);
      });

  Future<void> note(String edition, String key, String text) =>
      _change(edition, (r) {
        final next = {...r.notes};
        if (text.trim().isEmpty) {
          next.remove(key);
        } else {
          next[key] = LibraryNote(text.trim(), _now);
        }
        return r.copy(notes: next);
      });

  Future<void> score(String edition, String chapter, int correct, int total) =>
      _change(
        edition,
        (r) => r.copy(
          scores: {...r.scores, chapter: LibraryScore(correct, total, _now)},
        ),
      );

  // --- Choosing an edition -----------------------------------------------

  /// The reader's explicit language for an area, otherwise the app language.
  String language(LibraryArea area, String interface) =>
      settings.languages[area] ?? interface;

  Future<void> setLanguage(LibraryArea area, String language) =>
      configure((s) => s.copy(languages: {...s.languages, area: language}));

  Future<void> choose(LibraryEdition edition, {String? subject}) => configure(
    (s) => s.copy(
      choices: {
        ...s.choices,
        LibrarySettings.choiceKey(edition.area, subject, edition.language):
            edition.id,
      },
    ),
  );

  /// The exact edition a reader chose, otherwise the detailed one.
  LibraryEdition? preferred(
    LibraryCatalog catalog,
    LibraryArea area,
    String language, {
    String? subject,
  }) {
    final options = catalog.choices(area, language, subject: subject);
    final saved =
        settings.choices[LibrarySettings.choiceKey(area, subject, language)];
    return options.where((e) => e.id == saved).firstOrNull ??
        options.firstOrNull;
  }

  /// Resume within [subject] when it has been opened, otherwise start there.
  /// After a finished chapter, continue with the next one still to read.
  LibraryChapter start(LibraryEdition edition, {String? subject}) {
    final chapters = edition.about(subject).toList();
    final options = chapters.isEmpty ? edition.chapters : chapters;
    final saved = record(edition.id);
    final last = edition.chapter(saved.latest(options.map((c) => c.id)));
    if (last == null) return options.first;
    if (!saved.done.containsKey(last.id)) return last;
    final at = options.indexOf(last);
    return [
          ...options.skip(at + 1),
          ...options.take(at),
        ].where((c) => !saved.done.containsKey(c.id)).firstOrNull ??
        last;
  }

  /// The edition read most recently, if it is still published.
  LibraryEdition? latest(LibraryCatalog catalog, [LibraryArea? area]) {
    LibraryEdition? best;
    var at = 0;
    for (final e in catalog.editions) {
      if (area != null && e.area != area) continue;
      final when = _readable(e.id)?.readAt ?? 0;
      if (when > at) {
        at = when;
        best = e;
      }
    }
    return best;
  }

  /// Null when one record cannot be read. Other books stay available.
  LibraryRecord? _readable(String edition) {
    try {
      return record(edition);
    } on Exception {
      return null;
    }
  }

  /// Share of words in finished chapters, so short chapters do not count the
  /// same as long ones.
  double progress(LibraryEdition edition, {String? subject}) {
    final done = record(edition.id).done;
    var read = 0, total = 0;
    for (final c in edition.about(subject)) {
      total += c.words;
      if (done.containsKey(c.id)) read += c.words;
    }
    return total == 0 ? 0 : read / total;
  }

  void reloadAfterRestore() {
    _values.refresh();
    _parsed.clear();
    notifyListeners();
  }
}
