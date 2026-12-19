import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/daily_checklist.dart';
import '../../services/reading_archive.dart';
import '../../services/reading_privacy.dart';
import '../../services/saved_values.dart';
import '../khatmah/plan.dart' show dayId;
import '../khatmah/store.dart';
import 'alerts.dart';
import 'records.dart';
import 'summary.dart';

/// Shown once, after the first completion of a local day.
class StreakMoment {
  const StreakMoment(this.streak, this.badge);
  final int streak;

  /// The badge reached today, or null.
  final int? badge;
}

/// Badges and the day already celebrated. Restoring a backup or repeating an
/// activity must not show the same message again.
class StreakCelebrated {
  const StreakCelebrated({this.day, this.badges = const {}});
  static const key = 'streak.celebrated.v1';
  final String? day;
  final Set<int> badges;

  StreakCelebrated merge(StreakCelebrated other) => StreakCelebrated(
    day: switch ((day, other.day)) {
      (null, final b) => b,
      (final a, null) => a,
      (final String a, final String b) => a.compareTo(b) > 0 ? a : b,
    },
    badges: {...badges, ...other.badges},
  );

  String encode() => jsonEncode({
    'version': 1,
    'day': ?day,
    'badges': badges.toList()..sort(),
  });
  factory StreakCelebrated.decode(String? raw) {
    if (raw == null) return const StreakCelebrated();
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1 || data['badges'] is! List) {
      throw const FormatException('Invalid milestones');
    }
    final day = data['day'];
    final badges = data['badges'] as List;
    if ((day != null && (day is! String || !streakDate(day))) ||
        !badges.every(streakMilestones.containsKey)) {
      throw const FormatException('Invalid milestones');
    }
    return StreakCelebrated(day: day, badges: badges.cast<int>().toSet());
  }
}

/// Reads completions that other features have already saved. It never marks a
/// prayer, page, session or lesson, and it never changes a Khatmah plan.
class StreakStore extends ChangeNotifier {
  static final _instances = Expando<StreakStore>();
  factory StreakStore(SharedPreferences prefs) =>
      _instances[prefs] ??= StreakStore._(prefs);
  StreakStore._(this.prefs);

  final SharedPreferences prefs;

  /// Replaced only by tests.
  static DateTime Function() clock = DateTime.now;

  static String get today => dayId(clock());

  /// The most recent message to show. Cleared by the app shell once shown.
  final moment = ValueNotifier<StreakMoment?>(null);

  /// True when the last save did not reach storage.
  bool failed = false;

  bool _running = false;
  bool get running => _running;

  // --- Saved state -------------------------------------------------------

  /// A completion that did not reach storage must never look saved.
  late final _values = SavedValues(prefs);

  String? _settingsRaw;
  StreakSettings? _settings;
  StreakSettings get settings {
    final raw = _values.text(StreakSettings.key);
    final cached = _settings;
    if (cached != null && raw == _settingsRaw) return cached;
    final parsed = StreakSettings.decode(raw);
    _settingsRaw = raw;
    return _settings = parsed;
  }

  final _months = <String, (String, StreakMonth)>{};

  /// Parse from the saved text each time it changes, so a restore can never
  /// be overwritten by an older copy held in memory.
  StreakMonth _month(String date) {
    final key = StreakMonth.keyFor(date);
    final raw = _values.text(key);
    if (raw == null) {
      _months.remove(key);
      return const StreakMonth({});
    }
    final cached = _months[key];
    if (cached != null && cached.$1 == raw) return cached.$2;
    final parsed = StreakMonth.decode(raw, date.substring(0, 7));
    _months[key] = (raw, parsed);
    return parsed;
  }

  StreakDay day(String date) => _month(date).days[date] ?? const StreakDay();

  bool get tracking => settings.tracking.on(today);
  bool get hidden => settings.hidden;

  /// The display choice, even while a damaged record is being recovered.
  bool get shown {
    try {
      return !hidden;
    } on Exception {
      return true;
    }
  }

  bool get protection => settings.protection.on(today);

  bool _tracks(String date) {
    final s = settings;
    final since = s.since;
    return since != null && date.compareTo(since) >= 0 && s.tracking.on(date);
  }

  StreakSummary get summary {
    final s = settings;
    final now = today;
    return StreakSummary.replay(
      today: now,
      since: s.since,
      active: (date) => day(date).active,
      protection: s.protection.on,
      // Only a whole day without tracking has no record.
      tracking: (date) =>
          date == now ? s.tracking.on(date) : s.tracking.within(date),
    );
  }

  /// Null when a saved record cannot be read. It is left untouched.
  StreakSummary? get readable {
    try {
      return summary;
    } on Exception {
      return null;
    }
  }

  bool finished(StreakActivity activity, String ref, [String? date]) =>
      day(date ?? today).refs(activity).contains(ref);

  // --- Lifecycle ---------------------------------------------------------

  KhatmahStore? _plan;
  Map<String, int> _log = const {};
  Set<int> _folios = const {};
  int _generation = 0;

  Map<String, int> _readingLog() {
    final plan = _plan ?? KhatmahStore(prefs);
    final counts = <String, int>{};
    for (final p in [plan.plan, ...plan.archives]) {
      p.log.forEach((date, n) => counts[date] = (counts[date] ?? 0) + n);
    }
    return counts;
  }

  void start() {
    if (_running) return;
    final plan = KhatmahStore(prefs);
    _running = true;
    PrivateStore.written = _written;
    _plan = plan..addListener(_planChanged);
    _readPlan();
  }

  void _readPlan() {
    _log = _readingLog();
    _folios = _plan!.plan.folios;
    _generation = _plan!.generation;
  }

  @visibleForTesting
  void stop() {
    if (!_running) return;
    _running = false;
    PrivateStore.written = null;
    _plan?.removeListener(_planChanged);
    _plan = null;
  }

  Future<void> _tail = Future.value();
  Future<T> _queue<T>(Future<T> Function() action) {
    final job = _tail.then((_) => action());
    _tail = job.then<void>((_) {}, onError: (Object _) {});
    return job;
  }

  /// Wait for saves that an earlier event started.
  Future<void> get settled => _tail;

  /// Changes that did not reach storage, by what they record. Trying again
  /// saves each one on the date it happened.
  final _waiting = <Object, Future<void> Function()>{};

  /// Run [save] now, and keep it for the next attempt when it fails.
  Future<T> _attempt<T>(Object item, Future<T> Function() save) async {
    try {
      final result = await save();
      _waiting.remove(item);
      return result;
    } catch (_) {
      _waiting[item] = save;
      failed = true;
      notifyListeners();
      rethrow;
    }
  }

  /// Process closed dates and pick up completions saved just before the app
  /// was closed. Safe to repeat at startup, on resume and at midnight.
  Future<void> refresh() => _queue(() async {
    try {
      await _catchUp();
    } finally {
      notifyListeners();
    }
  }).whenComplete(syncAlerts);

  Future<void> _catchUp() async {
    if (prefs.containsKey(ReadingArchive.pending)) return;
    try {
      for (final item in _waiting.keys.toList()) {
        await _waiting[item]!();
        _waiting.remove(item);
      }
      await _readRecent();
      failed = false;
    } catch (_) {
      failed = true;
      rethrow;
    }
  }

  Future<void> _readRecent() async {
    await _begin();
    final now = today;
    for (int back = 7; back >= 0; back--) {
      final date = streakDayAfter(now, -back);
      // Only an explicit correction removes credit. A plan edit, a new time
      // zone or a source that keeps one date must not erase an earlier one.
      await _sync(date, StreakActivity.values, keep: true, quiet: true);
    }
    try {
      await _acknowledge();
    } on Exception {
      // Only a note of what was shown. The completions above are saved.
      debugPrint('Streak milestones not updated');
    }
  }

  Future<void> _begin() async {
    final now = today;
    // A device that has lost its clock must not backdate the history.
    if (clock().year < 2025) return;
    final s = settings;
    if (!s.tracking.on(now)) return;
    if (s.since != null && s.since!.compareTo(now) <= 0) return;
    await _saveSettings(s.copy(since: now));
  }

  Future<void> _saveSettings(StreakSettings next) =>
      _values.write(StreakSettings.key, next.encode());

  // --- Completions -------------------------------------------------------

  /// Record an explicit completion, such as Finish reading. Repeating the
  /// same reference on one date changes nothing. Returns whether it was new.
  Future<bool> complete(StreakActivity activity, String ref, {String? date}) {
    if (!streakReference(ref)) throw ArgumentError.value(ref, 'ref');
    final on = date ?? today;
    return _queue(
      () => _attempt((on, activity, ref), () async {
        await _begin();
        if (!_tracks(on)) return false;
        final record = day(on);
        final refs = record.refs(activity);
        if (refs.contains(ref)) return false;
        await _save(on, record.replace(activity, {...refs, ref}));
        return true;
      }),
    );
  }

  /// Correct a completion on the date it was recorded.
  Future<void> undo(StreakActivity activity, String ref, {String? date}) {
    final on = date ?? today;
    return _queue(
      () => _attempt((on, activity, ref), () async {
        final record = day(on);
        await _save(
          on,
          record.replace(activity, {...record.refs(activity)}..remove(ref)),
        );
      }),
    );
  }

  /// Follow an activity that is already saved elsewhere. A streak problem is
  /// shown on the streak card, never as a failure of the activity itself.
  Future<void> credit(
    StreakActivity activity,
    String ref, {
    String? removedFrom,
  }) async {
    try {
      await (removedFrom == null
          ? complete(activity, ref)
          : undo(activity, ref, date: removedFrom));
    } catch (_) {
      // Kept for the next attempt. Home offers a retry.
    }
  }

  /// Offer independent page credit only when no reading counts yet today.
  bool get wantsPage {
    if (!_running) return false;
    try {
      return tracking && day(today).refs(StreakActivity.quran).isEmpty;
    } on Exception {
      return false;
    }
  }

  void _planChanged() {
    final plan = _plan!;
    final next = _readingLog();
    final before = _log;
    final folios = _folios;
    final edited = plan.generation != _generation;
    _readPlan();
    if (prefs.containsKey(ReadingArchive.pending)) return;
    final now = today;
    final dates = {
      if (!edited) ...[
        for (final date in before.keys)
          if (!next.containsKey(date)) date,
        for (final date in next.keys)
          if (next[date]! > (before[date] ?? 0)) date,
        // An Indo-Pak page can be complete before the plan's own page is.
        if (_folios.length != folios.length) now,
      ] else if (next.containsKey(now))
        now,
    };
    final folio = edited ? null : _folios.difference(folios).lastOrNull;
    for (final date in dates) {
      _follow(
        date,
        const [StreakActivity.quran],
        keep: edited,
        folio: date == now ? folio : null,
      );
    }
  }

  void _follow(
    String date,
    List<StreakActivity> activities, {
    bool keep = false,
    bool unnamed = false,
    int? folio,
  }) {
    unawaited(
      _queue(() async {
        await _attempt((date, activities.map((a) => a.name).join()), () async {
          await _begin();
          await _sync(
            date,
            activities,
            keep: keep,
            unnamed: unnamed,
            folio: folio,
          );
        });
        if (!failed) return;
        await _catchUp();
        notifyListeners();
      }).catchError((Object _) {
        // The activity itself is saved. Home offers a retry.
      }),
    );
  }

  /// Runs after another feature has successfully saved [key].
  void _written(String key) {
    _values.refresh(key);
    if (prefs.containsKey(ReadingArchive.pending)) return;
    try {
      final source = sourceOf(key);
      if (source == null) return;
      _follow(source.$1, source.$2, unnamed: _clearing);
    } on Exception {
      // An unreadable streak record must never affect the original save.
      failed = true;
    }
  }

  bool _clearing = false;

  /// Run [delete], which clears private details rather than correcting them.
  /// Days already counted stay counted, without the names of the prayers.
  Future<void> clearingDetails(Future<void> Function() delete) async {
    _clearing = true;
    try {
      await delete();
    } finally {
      _clearing = false;
    }
  }

  static final _dated = RegExp(
    r'^(checklist\.v1|journal|listen\.day|azkar)\.(\d{4}-\d\d-\d\d)(\.([01])\.done)?$',
  );

  @visibleForTesting
  (String, List<StreakActivity>)? sourceOf(String key) {
    if (key == 'seerah.routine' || key == 'seerah.read') {
      return (today, const [StreakActivity.seerah]);
    }
    if (key == 'adhkar.done.0' || key == 'adhkar.done.1') {
      final saved = prefs.get(key);
      return (
        saved is String && streakDate(saved) ? saved : today,
        [key.endsWith('0') ? StreakActivity.morning : StreakActivity.evening],
      );
    }
    final match = _dated.firstMatch(key);
    if (match == null) return null;
    final date = match[2]!;
    switch (match[1]) {
      case 'azkar' when match[4] != null:
        return (
          date,
          [match[4] == '0' ? StreakActivity.morning : StreakActivity.evening],
        );
      case 'checklist.v1' when match[3] == null:
        return (date, const [StreakActivity.salah, StreakActivity.night]);
      case 'journal' when match[3] == null:
        return (date, const [StreakActivity.salah]);
      case 'listen.day' when match[3] == null:
        // Playback saves every second. Follow it once it qualifies, then
        // once a minute to keep the private listening total current.
        final seconds = _listened(date);
        final saved = day(date);
        final counted = saved.refs(StreakActivity.listening).isNotEmpty;
        if (seconds < streakListeningSeconds ||
            (counted && seconds - saved.listened < 60)) {
          return null;
        }
        return (date, const [StreakActivity.listening]);
    }
    return null;
  }

  int _listened(String date) {
    final value = prefs.get('listen.day.$date');
    return value is int ? value : 0;
  }

  static const _prayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

  List<String> _list(String key) {
    final value = prefs.get(key);
    return value is List ? value.whereType<String>().toList() : const [];
  }

  /// References that can be found again in records owned by other features.
  Set<String> _derived(StreakActivity activity, String date) =>
      switch (activity) {
        StreakActivity.quran => {if (_readingLog().containsKey(date)) 'plan'},
        StreakActivity.listening => {
          if (_listened(date) >= streakListeningSeconds) 'time',
        },
        StreakActivity.morning => {
          if (DailyChecklist.sessionDone(prefs, date, 0)) 'session',
        },
        StreakActivity.evening => {
          if (DailyChecklist.sessionDone(prefs, date, 1)) 'session',
        },
        StreakActivity.salah => {
          // The journal and the checklist can report the same prayer.
          for (final prayer in _prayers)
            if (DailyChecklist.checked(prefs, date, prayer) ||
                _list('journal.$date').contains(prayer))
              prayer,
        },
        StreakActivity.night => {
          if (DailyChecklist.checked(prefs, date, 'taraweeh')) 'night',
        },
        // Finishing a chapter or episode. Recall and notes are not reading.
        // A chapter marked unread again today is no longer finished.
        StreakActivity.seerah => {
          for (final row in _list('seerah.routine'))
            if (row.split('|') case [final day, final chapter, final action]
                when day == date &&
                    (const {'6', '7'}.contains(action) ||
                        action == '0' &&
                            _list('seerah.read').contains(chapter)))
              'episode:$chapter:$action',
        },
        _ => const {},
      };

  /// A completed prayer whose name was deleted with the private journal.
  static const _prayer = 'prayer:';

  /// An Indo-Pak page the plan has recorded, until the plan removes it.
  static const _folio = 'folio:';
  bool _undone(String ref) {
    if (!ref.startsWith(_folio)) return false;
    final plan = _plan ?? KhatmahStore(prefs);
    final folio = int.tryParse(ref.substring(_folio.length));
    return ![plan.plan, ...plan.archives].any((p) => p.folios.contains(folio));
  }

  static bool _isDerived(StreakActivity activity, String ref) =>
      switch (activity) {
        StreakActivity.quran => ref == 'plan',
        StreakActivity.seerah => ref.startsWith('episode:'),
        StreakActivity.salah => _prayers.contains(ref),
        StreakActivity.listening ||
        StreakActivity.morning ||
        StreakActivity.evening ||
        StreakActivity.night => true,
        _ => false,
      };

  /// [keep] retains earlier credit that its source no longer shows, because
  /// some sources remember only their latest date. [unnamed] keeps only the
  /// number of prayers. [folio] is an Indo-Pak page completed on [date].
  Future<void> _sync(
    String date,
    Iterable<StreakActivity> activities, {
    required bool keep,
    bool unnamed = false,
    int? folio,
    bool quiet = false,
  }) async {
    if (!_tracks(date)) return;
    final before = day(date);
    var next = before;
    for (final activity in activities) {
      final old = before.refs(activity);
      final found = _derived(activity, date);
      final refs = {
        ...found,
        for (final ref in old)
          if (keep || !_isDerived(activity, ref) && !_undone(ref)) ref,
      };
      if (activity == StreakActivity.quran && folio != null && refs.isEmpty) {
        refs.add('$_folio$folio');
      }
      if (activity == StreakActivity.salah) {
        refs.removeWhere((ref) => ref.startsWith(_prayer));
        // Marking a prayer again replaces one whose name was deleted, rather
        // than counting it twice.
        final nameless = old.where((ref) => ref.startsWith(_prayer)).length;
        final room = old.length - refs.length;
        final kept = unnamed ? room : min(nameless, room);
        for (int i = 1; i <= kept; i++) {
          refs.add('$_prayer$i');
        }
      }
      next = next.replace(activity, refs);
    }
    if (activities.contains(StreakActivity.listening)) {
      final seconds = _listened(date);
      if (seconds > next.listened) next = next.withListening(seconds);
    }
    await _save(date, next, quiet: quiet);
  }

  Future<void> _save(String date, StreakDay next, {bool quiet = false}) async {
    final month = _month(date);
    final key = StreakMonth.keyFor(date);
    final text = month.put(date, next).encode();
    if (text == month.encode()) return;
    final was = day(date).active;
    await _values.write(key, text);
    if (quiet) return;
    notifyListeners();
    if (was == next.active) return;
    unawaited(syncAlerts());
    if (date != today || was) return;
    try {
      await _celebrate();
    } on Exception {
      // The completion is saved. A message is never worth an error.
      debugPrint('Streak message unavailable');
    }
  }

  // --- Milestones --------------------------------------------------------

  StreakCelebrated get _celebrated {
    try {
      return StreakCelebrated.decode(_values.text(StreakCelebrated.key));
    } on Exception {
      // Only a note of what was shown. The daily records restore it.
      return StreakCelebrated(badges: summary.milestones.keys.toSet());
    }
  }

  Future<void> _remember(StreakCelebrated next) =>
      _values.write(StreakCelebrated.key, next.encode());

  Future<void> _celebrate() async {
    final seen = _celebrated;
    if (seen.day == today) return;
    final now = summary;
    final badge =
        now.milestones[now.current] == today &&
            !seen.badges.contains(now.current)
        ? now.current
        : null;
    await _remember(
      StreakCelebrated(day: today, badges: {...seen.badges, ?badge}),
    );
    if (!hidden) moment.value = StreakMoment(now.current, badge);
  }

  /// Treat everything already reached as seen, without showing a message.
  Future<void> _acknowledge() async {
    final seen = _celebrated;
    final now = summary;
    final next = StreakCelebrated(
      day: now.complete ? today : seen.day,
      badges: {...seen.badges, ...now.milestones.keys},
    );
    final saved =
        _values.read(StreakCelebrated.key) ?? const StreakCelebrated().encode();
    if (next.encode() != saved) await _remember(next);
  }

  // --- Settings ----------------------------------------------------------

  Future<void> _configure(StreakSettings Function(StreakSettings) change) =>
      _queue(() async {
        await _saveSettings(change(settings));
        notifyListeners();
      });

  Future<void> setHidden(bool value) =>
      _configure((s) => s.copy(hidden: value));

  Future<void> setProtection(bool value) =>
      _configure((s) => s.copy(protection: s.protection.set(today, value)));

  Future<void> setTracking(bool value) async {
    await _configure((s) => s.copy(tracking: s.tracking.set(today, value)));
    await (value ? refresh() : syncAlerts());
  }

  Future<void> setTime(StreakSlot slot, int value) async {
    if (!slot.valid(value)) throw ArgumentError.value(value);
    await _configure((s) => s.copy(times: {...s.times, slot: value}));
    await syncAlerts();
  }

  /// Delivery is a choice for this device and stays out of backups.
  static const remindersKey = 'streak.reminders';
  Set<StreakSlot> get reminders => {
    if (_values.read(remindersKey) case final List<Object?> names)
      for (final name in names)
        ?StreakSlot.values.where((s) => s.name == name).firstOrNull,
  };

  Future<void> setReminder(StreakSlot slot, bool enabled) async {
    if (enabled) await StreakAlerts.allow(prefs);
    await _remind(
      (slots) => enabled ? {...slots, slot} : ({...slots}..remove(slot)),
    );
  }

  Future<void> clearReminders() => _remind((_) => const {});

  Future<void> _remind(Set<StreakSlot> Function(Set<StreakSlot>) change) async {
    await _queue(() async {
      final next = change(reminders);
      await _values.write(
        remindersKey,
        next.isEmpty ? null : [for (final s in next) s.name],
      );
      notifyListeners();
    });
    if (!await syncAlerts()) throw StateError('Reminders unavailable');
  }

  /// Keep only reminders for dates that are still open. Returns false when
  /// the device could not update them.
  Future<bool> syncAlerts() => deliver(this);

  /// Replaced only by tests that do not exercise delivery.
  static Future<bool> Function(StreakStore) deliver = StreakAlerts.sync;

  Future<void> reloadAfterRestore() {
    _values.refresh();
    _settings = null;
    _months.clear();
    if (_plan != null) _readPlan();
    return refresh();
  }
}
