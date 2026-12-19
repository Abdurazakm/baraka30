import 'records.dart';
import 'store.dart' show StreakCelebrated;

/// Backup rules for the streak. Reminder delivery is a device choice and is
/// deliberately absent.
class StreakArchive {
  static bool owns(String key) =>
      key == StreakSettings.key ||
      key == StreakCelebrated.key ||
      StreakMonth.keyPattern.hasMatch(key);

  static bool valid(String key, Object? value) {
    if (value is! String || value.length > 2000000) return false;
    try {
      _read(key, value);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Object _read(String key, String raw) {
    if (key == StreakSettings.key) return StreakSettings.decode(raw);
    if (key == StreakCelebrated.key) return StreakCelebrated.decode(raw);
    return StreakMonth.decode(raw, key.substring(StreakMonth.prefix.length));
  }

  /// Combine by date. A completion recorded on either device always remains.
  /// With [replace], the backup's settings win.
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
      // A backup is the way to recover from an unreadable record.
      return incoming;
    }
    return switch ((old, next)) {
      (final StreakMonth a, final StreakMonth b) => a.merge(b).encode(),
      (final StreakSettings a, final StreakSettings b) =>
        (replace ? b.merge(a).copy(hidden: b.hidden) : a.merge(b)).encode(),
      (final StreakCelebrated a, final StreakCelebrated b) =>
        a.merge(b).encode(),
      _ => incoming,
    };
  }
}
