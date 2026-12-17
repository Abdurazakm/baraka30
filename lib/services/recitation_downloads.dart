import 'app_errors.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'offline_quran_service.dart';
import 'recitation_store.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const listeningChannel = MethodChannel('baraka30/listening');
Future<bool> androidAudio(String method, [Map<String, Object>? args]) async {
  if (kIsWeb || !Platform.isAndroid) return false;
  try {
    return await listeningChannel.invokeMethod<bool>(method, args) ?? false;
  } on Exception {
    return false;
  }
}

// One Android MediaSession can have only one active transport.
class MediaControls {
  static Object? _reader, _adhkar;
  static Future<void> Function(MethodCall)? _quranCommand, _adhkarCommand;
  static Future<void> Function()? _stopReader;

  static void _connect() {
    listeningChannel.setMethodCallHandler((call) async {
      if (call.method == 'pauseDownload') {
        RecitationDownloads.shared.pause();
        return;
      }
      final action = _adhkarCommand ?? _quranCommand;
      if (action != null) await action(call);
    });
  }

  static void registerQuran(
    Object owner,
    Future<void> Function() stop,
    Future<void> Function(MethodCall) command,
  ) {
    _reader = owner;
    _stopReader = stop;
    _quranCommand = command;
    _connect();
  }

  static void detachQuran(Object owner) {
    if (_reader != owner) return;
    _reader = null;
    _quranCommand = null;
    _stopReader = null;
  }

  static bool get hasAdhkar => _adhkar != null;
  static Future<void> startQuran() async {
    final action = _adhkarCommand;
    if (action != null) await action(const MethodCall('stop'));
  }

  static Future<void> stopForLocalPreview() async {
    await startQuran();
    await _stopReader?.call();
  }

  static Future<void> takeAdhkar(
    Object owner,
    Future<void> Function(MethodCall) command,
  ) async {
    if (_adhkar == owner) return;
    await startQuran();
    await _stopReader?.call();
    _adhkar = owner;
    _adhkarCommand = command;
    _connect();
  }

  static void releaseAdhkar(Object owner) {
    if (_adhkar != owner) return;
    _adhkar = null;
    _adhkarCommand = null;
    androidAudio('media', {'stop': true});
  }
}

enum AudioScope { surah, juz, all, page }

class RecitationGroup {
  final AudioScope scope;
  final int number;
  const RecitationGroup(this.scope, this.number);
  List<AudioVerse> get verses {
    if (scope == AudioScope.page) {
      return [
        for (final s in Quran.getSurahVersesInPageAsList(number))
          for (final a in s.verses.keys) (s.surahNumber, a),
      ];
    }
    if (scope == AudioScope.juz) {
      return [
        for (final s in Quran.getSurahVersesInJuzAsList(number))
          for (int v = s.startVerseNumber; v <= s.endVerseNumber; v++)
            (s.surahNumber, v),
      ];
    }
    return [
      for (final s in Quran.getSurahAsList())
        if (scope == AudioScope.all || s.number == number)
          for (int v = 1; v <= s.verseCount; v++) (s.number, v),
    ];
  }

  int remainingBytes(
    Map<AudioVerse, int> saved, [
    String key = OfflineQuranService.defaultReciterKey,
  ]) => verses.fold<int>(
    0,
    (sum, v) => sum + (saved.containsKey(v) ? 0 : recordingSize(key, v)),
  );
}

enum DownloadProblem { connection, storage, integrity, wifi }

/// One in-app queue survives switching between the reader and downloads.
/// Each completed verse is committed separately, so retry survives restarts.
class RecitationDownloads extends ChangeNotifier {
  RecitationDownloads(this.service);
  static final shared = RecitationDownloads(OfflineQuranService());
  String reciter = OfflineQuranService.defaultReciterKey;
  SharedPreferences? prefs;
  bool wifiOnly = false;
  bool foreground = false;
  void setWifi(bool value) {
    wifiOnly = value;
    prefs?.setBool('listen.wifi', value);
    notifyListeners();
  }

  Future<void> restore(SharedPreferences p) async {
    if (prefs != null) return;
    prefs = p;
    wifiOnly = p.getBool('listen.wifi') ?? false;
    service.beforeDownload = () async {
      if (wifiOnly && !await androidAudio('wifi')) throw const WifiRequired();
    };
    final job = p.getStringList('listen.job');
    if (job == null || job.length != 3 || busy) return;
    final scope = AudioScope.values.where((v) => v.name == job[1]).firstOrNull;
    final n = int.tryParse(job.last);
    if (scope == null ||
        n == null ||
        n < 0 ||
        n > 604 ||
        !OfflineQuranService.reciterOptions.any((r) => r.key == job.first)) {
      return;
    }
    if (n >
            (switch (scope) {
              AudioScope.page => 604,
              AudioScope.surah => 114,
              AudioScope.juz => 30,
              AudioScope.all => 0,
            }) ||
        (n == 0 && scope != AudioScope.all)) {
      return;
    }
    await select(job.first);
    if (!busy && reciter == job.first) await run(RecitationGroup(scope, n));
  }

  Future<void> select(String key, {bool remember = false}) async {
    if (busy || !OfflineQuranService.reciterOptions.any((r) => r.key == key)) {
      return;
    }
    if (reciter != key) {
      saved = {};
      paused = null;
    }
    reciter = key;
    final choice = remember && key != englishRecording
        ? prefs?.setString('offline_reciter_key', key)
        : null;
    await refresh();
    if (await choice == false) {
      problem = DownloadProblem.storage;
      notifyListeners();
    }
  }

  final _available = <(String, AudioScope, int), bool>{};
  bool canSave(RecitationGroup group) => _available.putIfAbsent(
    (reciter, group.scope, group.number),
    () =>
        OfflineQuranService.hasEdition(reciter) &&
        group.verses.every((v) => OfflineQuranService.pin(reciter, v) != null),
  );

  final OfflineQuranService service;
  Map<AudioVerse, int> saved = {};
  int get bytes => saved.values.fold(0, (a, b) => a + b);
  bool scanning = false, stopping = false, removing = false;
  RecitationGroup? active, failed, paused;
  DownloadProblem? problem;
  int done = 0, total = 0;
  bool get busy => active != null || scanning;

  Future<void> refresh() async {
    if (busy) return;
    problem = null;
    failed = null;
    scanning = true;
    notifyListeners();
    try {
      final entries = await service.savedVerses(reciter);
      saved = {
        for (final entry in entries.entries)
          if (entry.value == recordingSize(reciter, entry.key))
            entry.key: entry.value,
      };
    } on Exception {
      problem = DownloadProblem.storage;
    } finally {
      scanning = false;
      notifyListeners();
    }
  }

  Future<void> pause() async {
    if (active == null || stopping) return;
    stopping = true;
    notifyListeners();
    try {
      if (await prefs?.remove('listen.job') == false) throw const SaveFailure();
    } catch (_) {
      problem = DownloadProblem.storage;
      notifyListeners();
    }
  }

  Future<void> run(RecitationGroup group, {bool remove = false}) async {
    if (busy) return;
    final targets = group.verses;
    stopping = false;
    removing = remove;
    problem = null;
    failed = null;
    done = 0;
    total = targets.length;
    paused = null;
    active = group;
    notifyListeners();
    try {
      if (!remove && !canSave(group)) {
        throw const FormatException('Recording not reviewed');
      }
      if (!remove && prefs != null) {
        if (!await prefs!.setStringList('listen.job', [
          reciter,
          group.scope.name,
          group.number.toString(),
        ])) {
          throw const SaveFailure();
        }
        foreground = await androidAudio('download', {
          'title': 'Saving recitation',
          'artist': '0 / $total',
        });
      }
      for (final v in targets) {
        if (stopping) break;
        if (remove) {
          if (saved.containsKey(v)) {
            await service.removeSavedVerse(reciter, v);
            saved.remove(v);
          }
        } else {
          final bytes = await service.playbackAudio(
            reciter,
            v.$1,
            v.$2,
            requireSaved: true,
          );
          saved[v] = bytes.length;
        }
        done++;
        if (foreground && done % 10 == 0) {
          await androidAudio('download', {
            'title': 'Saving recitation',
            'artist': '$done / $total',
          });
        }
        notifyListeners();
      }
    } catch (error) {
      failed = group;
      problem = switch (error) {
        WifiRequired() => DownloadProblem.wifi,
        FileSystemException() || SaveFailure() => DownloadProblem.storage,
        FormatException() => DownloadProblem.integrity,
        _ => DownloadProblem.connection,
      };
    } finally {
      try {
        if (foreground) await androidAudio('download', {'stop': true});
        if (!remove &&
            (done == total ||
                stopping ||
                problem == DownloadProblem.integrity)) {
          if (await prefs?.remove('listen.job') == false) {
            throw const SaveFailure();
          }
        }
      } catch (_) {
        failed = group;
        problem = DownloadProblem.storage;
      } finally {
        foreground = false;
        if (stopping && !remove && done < total && problem == null) {
          paused = group;
        }
        active = null;
        notifyListeners();
      }
    }
  }
}

class WifiRequired implements Exception {
  const WifiRequired();
}
