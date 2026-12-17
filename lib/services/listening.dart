import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'offline_quran_service.dart';
import 'recitation_downloads.dart';
import 'recitation_store.dart';
import 'resource_manifest.dart';

String reference(AudioVerse v) => '${v.$1}:${v.$2}';
String verseTitle(AudioVerse v) =>
    '${Quran.getSurah(v.$1).nameEnglish} · ${reference(v)}';
AudioVerse? readVerse(String? value) {
  final parts = value?.split(':');
  if (parts == null || parts.length != 2) return null;
  final s = int.tryParse(parts.first) ?? 0, a = int.tryParse(parts.last) ?? 0;
  return s >= 1 && s <= 114 && a >= 1 && a <= Quran.getSurah(s).verseCount
      ? (s, a)
      : null;
}

AudioVerse? adjacent(AudioVerse v, int delta) {
  final (s, a) = v;
  if (delta < 0) {
    return a > 1
        ? (s, a - 1)
        : s == 1
        ? null
        : (s - 1, Quran.getSurah(s - 1).verseCount);
  }
  return a < Quran.getSurah(s).verseCount
      ? (s, a + 1)
      : s == 114
      ? null
      : (s + 1, 1);
}

enum StopAt { off, page, surah, juz }

bool crosses(AudioVerse a, AudioVerse b, StopAt limit) {
  int unit(AudioVerse v) => switch (limit) {
    StopAt.off => 0,
    StopAt.surah => v.$1,
    StopAt.page => Quran.getPageNumber(surahNumber: v.$1, verseNumber: v.$2),
    StopAt.juz => Quran.getJuzNumber(surahNumber: v.$1, verseNumber: v.$2),
  };
  return unit(a) != unit(b);
}

class Listening extends ChangeNotifier {
  Listening(this.player, this.files, this.prefs, this.turn, this.failure) {
    edition = validEdition(prefs.getString('offline_reciter_key'));
    final storedSpeed = prefs.get('listen.speed');
    speed = storedSpeed is num && speeds.contains(storedSpeed)
        ? storedSpeed.toDouble()
        : 1;
    english = prefs.getBool('listen.english') ?? false;
    words = prefs.getBool('listen.words') ?? false;
    final language = prefs.get('listen.meaning');
    meaning = language == 'English' || language == 'Amharic'
        ? language as String
        : 'Off';
    follow = prefs.getBool('listen.follow') ?? true;
    subscriptions.addAll([
      player.onPositionChanged.listen((p) {
        if (current == null || busy || waiting) return;
        position.value = p.isNegative ? Duration.zero : p;
        if (p.inSeconds ~/ 3 != lastCheckpoint) {
          lastCheckpoint = p.inSeconds ~/ 3;
          checkpoint();
        }
      }, onError: _playerError),
      player.onDurationChanged.listen((d) {
        if (closed || current == null || waiting) return;
        duration.value = d.isNegative ? Duration.zero : d;
        if (!busy) publish();
      }, onError: _playerError),
      player.onPlayerComplete.listen((_) => complete(), onError: _playerError),
      player.onPlayerStateChanged.listen((state) {
        if (!busy &&
            current != null &&
            [PlayerState.paused, PlayerState.playing].contains(state)) {
          playing = state == PlayerState.playing;
          update();
          publish();
        }
      }, onError: _playerError),
    ]);
    MediaControls.registerQuran(
      this,
      () async {
        if (current != null) await stop();
      },
      (call) async {
        switch (call.method) {
          case 'pauseDownload':
            RecitationDownloads.shared.pause();
          case 'play':
            if (!playing) await toggle();
          case 'pause':
            if (waiting) {
              delay?.cancel();
            } else if (playing) {
              await toggle();
            }
          case 'stop':
            await stop();
          case 'previous':
            await skip(-1);
          case 'next':
            await skip(1);
          case 'seek':
            await seek(Duration(milliseconds: call.arguments as int));
        }
      },
    );
  }
  final AudioPlayer player;
  final OfflineQuranService files;
  final SharedPreferences prefs;
  final Future<void> Function(AudioVerse) turn;
  final void Function(Object) failure;
  final subscriptions = <StreamSubscription<dynamic>>[];
  final position = ValueNotifier(Duration.zero),
      duration = ValueNotifier(Duration.zero);
  late String edition, meaning;
  late bool english, words, follow;
  late double speed;
  bool browsing = false,
      translated = false,
      continuous = false,
      busy = false,
      playing = false,
      waiting = false,
      closed = false;
  static const personalKey = 'personal-recitation';
  bool get personal => sample == personalKey;
  String? sample;
  String get source => sample ?? (translated ? englishRecording : edition);
  String label(String key) => key == personalKey
      ? 'My recording'
      : OfflineQuranService.reciterOptions
            .firstWhere((r) => r.key == key)
            .label;
  String validEdition(String? key) =>
      OfflineQuranService.reciterOptions.any(
        (r) => r.key == key && key != englishRecording,
      )
      ? key!
      : OfflineQuranService.defaultReciterKey;
  // Do not change the reciter of a verse that is already playing.
  void syncReciter() {
    if (closed || current != null) return;
    final next = validEdition(prefs.getString('offline_reciter_key'));
    if (edition != next) {
      edition = next;
      update();
    }
  }

  Future<void> chooseReciter(String key) async {
    if (closed || busy || key != validEdition(key)) return;
    final verse = current;
    if (verse != null) checkpoint();
    edition = key;
    await prefs.setString('offline_reciter_key', key);
    if (closed) return;
    if (verse != null && current == verse && !personal) {
      sample = null;
      await play(verse);
    } else {
      update();
    }
  }

  AudioVerse? current, start, end;
  AudioVerse? get last => readVerse(prefs.getString('reader.listened'));
  bool get timed =>
      kDebugMode &&
      source == OfflineQuranService.defaultReciterKey &&
      current != null &&
      !approvedDigests.containsKey(
        'audio/$source/${current!.$1}/${current!.$2}',
      );
  int session = 0,
      lastCheckpoint = -1,
      repeats = 1,
      pass = 1,
      gap = 0,
      sleep = 0,
      hints = 0;
  bool hidden = false;
  StopAt limit = StopAt.off;
  Timer? timer, delay, ticker;
  List<AudioVerse> queue = [];
  int index = 0;
  String? error;
  String get today => DateTime.now().toIso8601String().substring(0, 10);
  int get seconds => prefs.getInt('listen.day.$today') ?? 0;
  static const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  static const goals = [5, 10, 15, 20, 30, 45, 60];
  int get goal {
    final stored = prefs.get('listen.goal');
    return stored is int && goals.contains(stored) ? stored : 10;
  }

  List<String> list(String name) => prefs.getStringList('listen.$name') ?? [];
  void toggleItem(String name, String item) {
    final entries = list(name);
    if (!entries.remove(item)) entries.add(item);
    prefs.setStringList('listen.$name', entries);
    update();
  }

  void update() {
    if (!closed) notifyListeners();
  }

  void checkpoint() {
    if (sample == null && current != null && !busy && !waiting) {
      prefs.setStringList('listen.offset', [
        reference(current!),
        source,
        position.value.inMilliseconds.toString(),
      ]);
    }
  }

  Future<bool> publish() =>
      MediaControls.hasAdhkar || (current != null && (busy || closed))
      ? Future.value(false)
      : androidAudio(
          'media',
          current == null
              ? {'stop': true}
              : {
                  'title': personal ? 'My recording' : verseTitle(current!),
                  'artist': personal ? 'Baraka' : label(source),
                  'playing': playing,
                  'position': position.value.inMilliseconds,
                  'duration': duration.value.inMilliseconds,
                  'speed': (speed * 1000).round(),
                },
        );
  void setTimer(int minutes) {
    timer?.cancel();
    sleep = minutes;
    if (minutes > 0) timer = Timer(Duration(minutes: minutes), stop);
    update();
  }

  // The platform broadcasts the same decoder failure on several streams.
  // Clear the current verse synchronously so only the first error is reported.
  Future<void> _playerError(Object cause) async {
    if (closed || current == null) return;
    final localFailure = personal;
    error = localFailure
        ? 'Could not play this file. Choose another recording.'
        : cause is FormatException
        ? 'Recording unavailable or unverified'
        : 'Audio unavailable · Check connection or downloads';
    busy = true;
    final failedSession = session;
    await stop();
    if (!localFailure && !closed && session == failedSession + 1) {
      failure(cause);
    }
  }

  Future<void> guard(Future<void> Function() fn) async {
    try {
      await fn();
    } on Exception catch (e) {
      if (!closed) {
        error = 'Playback control unavailable';
        failure(e);
        update();
      }
    }
  }

  Future<void> seek(Duration d) => guard(() async {
    if (current == null || busy || waiting) return;
    final target = Duration(
      milliseconds: d.inMilliseconds.clamp(0, duration.value.inMilliseconds),
    );
    final token = session;
    await player.seek(target);
    if (closed || session != token) return;
    position.value = target;
    checkpoint();
    publish();
  });
  Future<void> rate(double value) => guard(() async {
    if (!speeds.contains(value)) return;
    if (current != null && !waiting && !busy) {
      await player.setPlaybackRate(value);
    }
    speed = value;
    prefs.setDouble('listen.speed', speed);
    update();
    publish();
  });
  Future<void> toggle() => guard(() async {
    if (busy || current == null) return;
    if (waiting) {
      delay?.cancel();
      await advance();
      return;
    }
    if (playing) {
      checkpoint();
      await player.pause();
    } else {
      await player.resume();
    }
  });
  Future<void> stop() async {
    checkpoint();
    session++;
    delay?.cancel();
    timer?.cancel();
    ticker?.cancel();
    ticker = null;
    sleep = 0;
    waiting = busy = playing = continuous = translated = false;
    current = null;
    if (!closed) position.value = duration.value = Duration.zero;
    sample = null;
    queue = [];
    start = end = null;
    pass = 1;
    repeats = 1;
    limit = StopAt.off;
    if (!closed) edition = validEdition(prefs.getString('offline_reciter_key'));
    update();
    publish();
    await guard(player.stop);
  }

  Future<void> begin(
    AudioVerse v, {
    bool onward = true,
    bool resume = false,
    String? preview,
    List<AudioVerse> playlist = const [],
  }) async {
    browsing = false;
    continuous = onward;
    queue = playlist;
    index = 0;
    pass = 1;
    start = end = null;
    sample = preview;
    if (preview != null) {
      checkpoint();
      repeats = 1;
    }
    final saved = resume ? prefs.getStringList('listen.offset') : null;
    final match =
        saved != null &&
        saved.length == 3 &&
        saved.first == reference(v) &&
        (saved[1] == edition || english && saved[1] == englishRecording);
    await play(
      v,
      translation: match && saved[1] == englishRecording,
      offset: match ? int.tryParse(saved.last) ?? 0 : 0,
    );
  }

  // A file selected by the listener has no verified verse mapping. Keep
  // it out of reciter downloads, follow mode, progress and verse history.
  Future<void> playPersonal(AudioVerse anchor, String path) async {
    if (closed || path.isEmpty) return;
    checkpoint();
    sample = personalKey;
    continuous = false;
    queue = [];
    start = end = null;
    await play(anchor, personalPath: path);
  }

  Future<void> play(
    AudioVerse v, {
    bool translation = false,
    int offset = 0,
    String? personalPath,
  }) async {
    if (closed) return;
    final token = ++session;
    if (offset < 0) offset = 0;
    if (MediaControls.hasAdhkar) {
      await MediaControls.startQuran();
      if (token != session) return;
    }
    delay?.cancel();
    waiting = false;
    busy = true;
    playing = false;
    translated = translation;
    current = v;
    hints = 0;
    error = null;
    position.value = duration.value = Duration.zero;
    lastCheckpoint = -1;
    update();
    try {
      await player.stop();
      if (token != session) return;
      // Only start the media service once a verified recording is playing.
      final Source recording = personalPath == null
          ? BytesSource(
              await files.playbackAudio(source, v.$1, v.$2),
              mimeType: 'audio/mpeg',
            )
          : DeviceFileSource(personalPath);
      if (token != session) return;
      if (follow && !browsing && sample == null) {
        // A covered reader may have muted tickers. Page movement must never
        // block the next verse or end the audio session.
        unawaited(
          Future<void>.sync(() => turn(v)).catchError((Object _) {
            debugPrint('Could not follow the playing verse');
          }),
        );
      }
      if (token != session) return;
      await player.play(
        recording,
        position: offset > 0 ? Duration(milliseconds: offset) : null,
      );
      if (token != session) return;
      if (speed != 1) await player.setPlaybackRate(speed);
      if (token != session) return;
      busy = false;
      playing = true;
      position.value = Duration(milliseconds: offset);
      if (sample == null) {
        final ref = reference(v);
        prefs.setString('reader.listened', ref);
        checkpoint();
        final history = list('history')..remove(ref);
        prefs.setStringList('listen.history', [ref, ...history.take(49)]);
      }
      ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (!playing || sample != null || busy) return;
        prefs.setInt('listen.day.$today', seconds + 1);
        prefs.setInt('listen.total', (prefs.getInt('listen.total') ?? 0) + 1);
        if (seconds % 15 == 0) update();
      });
      publish();
      update();
    } catch (e) {
      if (token != session) return;
      await _playerError(e);
    }
  }

  Future<void> skip(int delta) async {
    final v = current;
    if (v == null || busy || personal) return;
    final i = index + delta;
    final next = queue.isEmpty
        ? adjacent(v, delta)
        : i >= 0 && i < queue.length
        ? queue[i]
        : null;
    if (next == null) return;
    index = i;
    pass = 1;
    start = end = null;
    sample = null;
    await play(next);
  }

  Future<void> complete() async {
    if (current == null || busy || waiting) return;
    playing = false;
    if (sample != null) {
      await stop();
      return;
    }
    prefs.remove('listen.offset');
    if (english && !translated) {
      await play(current!, translation: true);
      return;
    }
    waiting = true;
    if (gap > 0) {
      publish();
      update();
      delay = Timer(Duration(seconds: gap), advance);
    } else {
      await advance();
    }
  }

  Future<void> advance() async {
    final v = current;
    if (v == null || !waiting) return;
    AudioVerse? next;
    if (end != null && v != end) {
      next = adjacent(v, 1);
    } else if (repeats == 0 || pass < repeats) {
      pass++;
      next = start ?? v;
    } else if (continuous && end == null) {
      pass = 1;
      if (queue.isNotEmpty) {
        if (++index < queue.length) next = queue[index];
      } else {
        next = adjacent(v, 1);
      }
    }
    if (next == null || crosses(v, next, limit)) {
      await stop();
      return;
    }
    await play(next);
  }

  @override
  void dispose() {
    checkpoint();
    closed = true;
    session++;
    MediaControls.detachQuran(this);
    delay?.cancel();
    ticker?.cancel();
    timer?.cancel();
    for (final sub in subscriptions) {
      sub.cancel();
    }
    if (current != null) {
      current = null;
      publish();
    }
    position.dispose();
    duration.dispose();
    super.dispose();
  }
}
