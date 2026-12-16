import 'package:shared_preferences/shared_preferences.dart';
import 'seerah_progress.dart';

/// The series has separate IDs. Reading a companion entry alone must never
/// mark the chapter or either of its traditional source studies as complete.
class SeerahSeries {
  SeerahSeries(this.prefs, {this.chapters = 36, DateTime Function()? clock})
    : clock = clock ?? DateTime.now,
      progress = SeerahProgress(prefs, clock: clock);
  final SharedPreferences prefs;
  final DateTime Function() clock;
  final SeerahProgress progress;
  final int chapters;
  static const finishedKey = 'seerah.episodes';
  static const starredKey = 'seerah.stars';
  static const positionKey = 'seerah.episode';
  static const paceKey = 'seerah.pace';
  static const todayKey = 'seerah.session';
  int get length => chapters * 3;
  String get date => studyDay(clock());
  int get current =>
      (prefs.getInt(positionKey) ?? 3 * (prefs.getInt('seerah.last') ?? 0))
          .clamp(0, length - 1);
  int get pace => switch (prefs.getInt(paceKey)) {
    1 => 1,
    9 => 9,
    _ => 6,
  };
  Set<int> ids(String key) => (prefs.getStringList(key) ?? [])
      .map(int.tryParse)
      .whereType<int>()
      .where((v) => v >= 0 && v < length)
      .toSet();
  Set<int> get finished => ids(finishedKey);
  Set<int> get stars => ids(starredKey);
  Set<int> get today {
    final session = prefs.getStringList(todayKey) ?? [];
    if (session.isEmpty || session.first != date) return {};
    return session
        .skip(1)
        .map(int.tryParse)
        .whereType<int>()
        .where((v) => v >= 0 && v < length)
        .toSet();
  }

  Future<void> _save(String key, Set<int> values) async {
    if (!await prefs.setStringList(key, values.map((v) => '$v').toList())) {
      throw StateError('Could not save progress');
    }
  }

  Future<void> move(int id) async {
    RangeError.checkValidIndex(id, this, 'id', length);
    if (!await prefs.setInt(positionKey, id)) {
      throw StateError('Could not save episode');
    }
  }

  Future<void> star(int id) async {
    RangeError.checkValidIndex(id, this, 'id', length);
    final all = stars;
    if (!all.add(id)) all.remove(id);
    await _save(starredKey, all);
  }

  Future<void> complete(int id) async {
    RangeError.checkValidIndex(id, this, 'id', length);
    final day = date;
    final done = today..add(id);
    if (id % 3 == 0) {
      await progress.finish(id ~/ 3);
    } else {
      await progress.mark(id ~/ 3, 5 + id % 3);
    }
    await _save(finishedKey, finished..add(id));
    if (!await prefs.setStringList(todayKey, [day, ...done.map((i) => '$i')])) {
      throw StateError('Could not save session');
    }
    if (id + 1 < length) await move(id + 1);
  }
}
