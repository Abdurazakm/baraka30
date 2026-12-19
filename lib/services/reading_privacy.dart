import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'reading_archive.dart';
import 'app_errors.dart';

const studyChannel = MethodChannel('baraka30/study');

/// Keep the existing in-memory API, protecting journal values at the disk boundary.
/// Each ciphertext is authenticated against its own preference name.
class PrivateStore extends SharedPreferencesStorePlatform {
  PrivateStore(this.disk, {this.encrypt = true});
  final bool encrypt;
  final SharedPreferencesStorePlatform disk;
  static const marker = 'b30.secure.v1:';
  static bool protects(String key) => const [
    'user_lat',
    'user_lng',
    'prayer.city',
    'qibla.rooms.',
    'personal.azkar.',
    'journal.',
    'reflection.',
    'local.v1.',
    'circle.',
    'note.',
    'seerah.note.',
    'seerah.group',
    'reading.restore.',
    'snapshot.',
    'correction.',
    'streak.',
    'shelf.',
  ].any((prefix) => key.startsWith('flutter.$prefix'));
  static void install() {
    if (SharedPreferencesStorePlatform.instance is! PrivateStore) {
      SharedPreferencesStorePlatform.instance = PrivateStore(
        SharedPreferencesStorePlatform.instance,
        encrypt: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      );
    }
  }

  @override
  Future<bool> clear() => _checked(() => _enqueue(disk.clear));

  // Many callers await a write without inspecting the plugin's boolean result.
  // A rejected write must never lead to a success message.
  Future<bool> _checked(Future<bool> Function() write) async {
    try {
      if (await write()) return true;
    } on Exception catch (_, stack) {
      Error.throwWithStackTrace(const SaveFailure(), stack);
    }
    throw const SaveFailure();
  }

  Future<bool> _enqueue(Future<bool> Function() work) {
    final job = _writes.then((_) => work());
    _writes = job.then<void>((_) {}, onError: (Object _) {});
    return job;
  }

  /// Told the preference name after a change has reached storage. The streak
  /// follows saved completions here without altering the features it reads.
  static ValueChanged<String>? written;
  Future<bool> _announced(String key, Future<bool> save) async {
    final saved = await save;
    if (key.startsWith('flutter.')) written?.call(key.substring(8));
    return saved;
  }

  @override
  Future<bool> remove(String key) => _announced(
    key,
    _checked(
      () => encrypt && protects(key)
          ? _enqueue(() => disk.remove(key))
          : disk.remove(key),
    ),
  );

  Future<void> _writes = Future.value();
  @override
  Future<bool> setValue(String type, String key, Object value) => _announced(
    key,
    _checked(() {
      if (!encrypt || !protects(key)) return disk.setValue(type, key, value);
      return _enqueue(() async {
        final encoded = await studyChannel.invokeMethod<String>('seal', {
          'name': key,
          'text': jsonEncode(value),
        });
        if (encoded == null || encoded.isEmpty) {
          throw const SaveFailure();
        }
        return disk.setValue('String', key, '$marker$encoded');
      });
    }),
  );

  @override
  Future<Map<String, Object>> getAll() async {
    if (!encrypt) return disk.getAll();
    await _writes;
    final data = Map<String, Object>.of(await disk.getAll());
    for (final k in data.keys.where(protects).toList()) {
      final v = data[k]!;
      if (v is String && v.startsWith(marker)) {
        final plain = await studyChannel.invokeMethod<String>('open', {
          'name': k,
          'text': v.substring(marker.length),
        });
        final raw = jsonDecode(plain!);
        data[k] = raw is List ? raw.cast<String>().toList() : raw as Object;
      } else if (!await setValue('', k, v)) {
        throw StateError('Private storage unavailable');
      }
    }
    return data;
  }
}

class ReadingSnapshots with WidgetsBindingObserver {
  ReadingSnapshots(this.prefs);
  final SharedPreferences prefs;
  static bool busy = false;
  static List<String> history(SharedPreferences p) =>
      p
          .getKeys()
          .where((k) => RegExp(r'^snapshot\.\d{13}$').hasMatch(k))
          .toList()
        ..sort((a, b) => b.compareTo(a));
  void start() {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    WidgetsBinding.instance.addObserver(this);
    save(prefs);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.resumed) {
      save(prefs);
    }
  }

  static Future<bool> save(SharedPreferences p, {bool force = false}) async {
    if (busy ||
        p.containsKey(ReadingArchive.pending) ||
        (!force && p.getBool('backup.auto') != true)) {
      return false;
    }
    busy = true;
    try {
      final previous = history(p);
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!force &&
          previous.isNotEmpty &&
          now - int.parse(previous.first.split('.').last) < 86400000) {
        return false;
      }
      final records = ReadingArchive.snapshot(p);
      if (records.isEmpty) return false;
      final raw = ReadingArchive.encode(records);
      if (utf8.encode(raw).length > 8 * 1024 * 1024 ||
          !await p.setString('snapshot.$now', raw)) {
        throw StateError('Snapshot failed');
      }
      for (final k in history(p).skip(3)) {
        await p.remove(k);
      }
      await p.remove('backup.failed');
      return true;
    } catch (_) {
      await p.setBool('backup.failed', true);
      return false;
    } finally {
      busy = false;
    }
  }
}
