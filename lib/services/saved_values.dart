import 'package:shared_preferences/shared_preferences.dart';

import 'app_errors.dart';

/// SharedPreferences shows a new value before it reaches storage and keeps
/// showing it after a failed write. Records that must never look saved too
/// early are read and written here instead.
class SavedValues {
  SavedValues(this.prefs);
  final SharedPreferences prefs;

  /// What storage still holds for a key that is being written or was refused.
  final _held = <String, Object?>{};

  Object? read(String key) =>
      _held.containsKey(key) ? _held[key] : prefs.get(key);

  String? text(String key) {
    final value = read(key);
    if (value is String?) return value;
    throw const FormatException('Unexpected saved value');
  }

  /// Save [value], or remove the key when it is null.
  Future<void> write(String key, Object? value) async {
    _held[key] = read(key);
    final saved = await switch (value) {
      null => prefs.remove(key),
      final String text => prefs.setString(key, text),
      final List<String> list => prefs.setStringList(key, list),
      _ => throw ArgumentError.value(value),
    };
    if (!saved) throw const SaveFailure();
    _held.remove(key);
  }

  /// Another part of the app has saved [key], or a restore has replaced
  /// everything.
  void refresh([String? key]) =>
      key == null ? _held.clear() : _held.remove(key);
}
