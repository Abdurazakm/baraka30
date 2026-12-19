import 'records.dart';
import 'store.dart';

/// Credits a completed counting target once, including when the reader steps
/// back from it. The count itself is saved by its own screen.
class StreakTarget {
  StreakTarget(this.store);
  final StreakStore store;

  /// Targets this visit completed, with the date of each.
  final _added = <String, String>{};

  /// Completed before this visit and stepped back. Adding the last count
  /// again repeats an earlier completion rather than making a new one.
  final _reopened = <String>{};

  /// Quick taps are applied in the order they were made.
  Future<void> _tail = Future.value();
  void _then(Future<void> Function() step) =>
      _tail = _tail.then((_) => step()).catchError((Object _) {
        // The streak keeps the change and offers a retry on Home.
      });

  void reached(String counter) {
    final ref = streakSafeReference(counter);
    final date = StreakStore.today;
    _then(() async {
      if (_reopened.contains(ref)) return;
      var added = true;
      try {
        added = await store.complete(StreakActivity.tasbih, ref, date: date);
      } finally {
        if (added) _added[ref] = date;
      }
    });
  }

  void steppedBack(String counter) {
    final ref = streakSafeReference(counter);
    _then(() async {
      final date = _added.remove(ref);
      if (date == null) {
        _reopened.add(ref);
      } else {
        await store.undo(StreakActivity.tasbih, ref, date: date);
      }
    });
  }

  /// A new round. The earlier one stays counted.
  void restarted(String counter) {
    final ref = streakSafeReference(counter);
    _then(() async {
      _added.remove(ref);
      _reopened.remove(ref);
    });
  }
}
