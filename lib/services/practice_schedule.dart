import 'package:shared_preferences/shared_preferences.dart';
import 'progress_reset_service.dart';

/// Personal review dates follow the local calendar even across clock changes.
class PracticeSchedule {
  final SharedPreferences prefs;
  PracticeSchedule(this.prefs);
  String? due(String ref) {
    final raw = prefs.get('review.date.$ref');
    if (raw is! String) return null;
    final day = DateTime.tryParse(raw);
    if (day == null || ProgressResetService.formatDate(day) != raw) return null;
    return raw;
  }

  Future<bool> schedule(String ref, DateTime now, int days) {
    if (![0, 1, 3, 7].contains(days)) throw ArgumentError.value(days);
    if (days == 0) return prefs.remove('review.date.$ref');
    final date = DateTime.utc(now.year, now.month, now.day + days);
    return prefs.setString(
      'review.date.$ref',
      ProgressResetService.formatDate(date),
    );
  }

  List<String> ordered(Set<String> valid, DateTime now) {
    final today = ProgressResetService.formatDate(now);
    final queue = (prefs.getStringList('review.queue') ?? [])
        .where(valid.contains)
        .toSet();
    final ready = <String>[], later = <String>[];
    for (final ref in queue) {
      final date = due(ref);
      (date == null || date.compareTo(today) <= 0 ? ready : later).add(ref);
    }
    later.sort((a, b) => due(a)!.compareTo(due(b)!));
    return [...ready, ...later];
  }
}
