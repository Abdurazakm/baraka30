import 'dart:convert';
import 'alafasy_sizes.g.dart';
import 'recitation_store.dart';
import 'alafasy_preview.g.dart';
import 'audio_chapter.dart';
import 'resource_manifest.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'download_integrity.dart';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

part 'recordings.g.dart';

const englishRecording = 'en-sahih-international-ibrahim-walk-192kbps';
final _chapters = <(String, int), Uint8List>{};
Uint8List? _record(String key, AudioVerse v) {
  final rows = _records[key];
  if (rows == null || v.$1 < 1 || v.$1 > rows.length || v.$2 < 1) return null;
  final chapter = _chapters.putIfAbsent((
    key,
    v.$1,
  ), () => base64Decode(rows[v.$1 - 1]));
  if (v.$2 > chapter.length ~/ 36) return null;
  return Uint8List.sublistView(chapter, (v.$2 - 1) * 36, v.$2 * 36);
}

int recordingSize(String key, AudioVerse v) {
  if (key == OfflineQuranService.defaultReciterKey) {
    return alafasySizes[v.$1]![v.$2 - 1];
  }
  return ByteData.sublistView(_record(key, v)!).getUint32(0);
}

class TranslationOption {
  const TranslationOption({required this.key, required this.label});

  final String key;
  final String label;
}

class ReciterOption {
  const ReciterOption({
    required this.key,
    required this.label,
    required this.baseUrl,
  });

  final String key;
  final String label;
  final String baseUrl;
}

// The internal Android flavor uses the same per-verse integrity catalog as
// debug, including in AOT builds. Production still requires reviewed hashes.
bool internalRecitationCatalog({
  required bool debug,
  required String? flavor,
}) => debug || flavor == 'qa';

class OfflineQuranService {
  static final previewAudio = internalRecitationCatalog(
    debug: kDebugMode,
    flavor: appFlavor,
  );
  static bool get hasRecitations =>
      previewAudio ||
      approvedDigests.keys.any(
        (id) => id.startsWith('audio/') && resourceAvailable(id),
      );

  static bool hasEdition(String key) =>
      previewAudio ||
      approvedDigests.keys.any(
        (id) => id.startsWith('audio/$key/') && resourceAvailable(id),
      );

  static const String defaultTranslationKey = 'english_saheeh';
  static const String defaultReciterKey = 'alafasy_128kbps';

  static const List<TranslationOption> translationOptions = [
    TranslationOption(
      key: 'english_saheeh',
      label: 'English - Saheeh International',
    ),
    TranslationOption(key: 'english_qaribullah', label: 'English - Qaribullah'),
    TranslationOption(key: 'urdu_junagarhi', label: 'Urdu - Junagarhi'),
    TranslationOption(key: 'french_hamidullah', label: 'French - Hamidullah'),
    TranslationOption(key: 'somali_abdallah', label: 'Somali - Abdallah'),
  ];

  static const List<ReciterOption> reciterOptions = [
    ReciterOption(
      key: 'alafasy_128kbps',
      label: 'Mishary Rashid Alafasy (128 kbps)',
      baseUrl: 'https://everyayah.com/data/Alafasy_128kbps',
    ),
    ..._editions,
  ];

  static const String _quranEncBaseUrl =
      'https://quranenc.com/api/v1/translation/sura';
  static const String _rootFolder = 'offline_quran';

  Future<void> Function()? beforeDownload;
  final http.Client _client;
  void close() => _client.close();

  final RecitationStore _store;
  OfflineQuranService({http.Client? client, Directory? audioDirectory})
    : _client = client ?? http.Client(),
      _store = RecitationStore(directory: audioDirectory);

  Future<Directory> _baseDir() async {
    if (kIsWeb) {
      throw UnsupportedError('Offline downloads are not supported on web.');
    }
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/$_rootFolder');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  void _validateKey(String key, bool audio) {
    final valid = audio
        ? reciterOptions.any((r) => r.key == key)
        : translationOptions.any((t) => t.key == key);
    if (!valid) throw ArgumentError('Unknown resource');
  }

  Future<File> _translationFile(String key, int surah) async {
    _validateKey(key, false);
    final dir = Directory('${(await _baseDir()).path}/translations/$key');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File('${dir.path}/surah_$surah.json');
  }

  Future<AudioChapter> _chapter(String key, int surah) async {
    _validateKey(key, true);
    return AudioChapter(
      Directory('${(await _baseDir()).path}/audio/$key/surah_$surah'),
    );
  }

  void _checkAudio(String key, int surah, int verse, List<int> bytes) {
    checkResource('audio/$key/$surah/$verse', bytes);
    if (!audioHeader(bytes)) throw const FormatException('Unexpected audio');
  }

  Future<void> downloadTranslationSurah({
    required String key,
    required int surah,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Offline downloads are not supported on web.');
    }
    _validateKey(key, false);
    final count = Quran.getSurah(surah).verseCount;
    requireAvailable('translation/$key/$surah');
    final bytes = await fetchResource(
      _client,
      Uri.parse('$_quranEncBaseUrl/$key/$surah'),
      audio: false,
    );
    await stageDownload(await _translationFile(key, surah), bytes, (data) {
      checkResource('translation/$key/$surah', data);
      decodeChapter(data, surah, count);
    });
  }

  Future<void> downloadAudioSurah({
    required String reciterKey,
    required int surah,
    required int verseCount,
    ValueChanged<double>? onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Offline downloads are not supported on web.');
    }
    final reciter = reciterOptions.firstWhere((r) => r.key == reciterKey);
    if (verseCount != Quran.getSurah(surah).verseCount) {
      throw const FormatException('Incomplete chapter');
    }
    if (previewAudio && !resourceAvailable('audio/$reciterKey/$surah/1')) {
      for (var verse = 1; verse <= verseCount; verse++) {
        await playbackAudio(reciterKey, surah, verse, requireSaved: true);
        onProgress?.call(verse / verseCount);
      }
      return;
    }
    for (var verse = 1; verse <= verseCount; verse++) {
      requireAvailable('audio/$reciterKey/$surah/$verse');
    }
    final chapter = await _chapter(reciterKey, surah);
    await chapter.install(
      verseCount,
      (verse) async {
        final url = _audioUrl(reciter, surah, verse);
        return fetchResource(_client, url, audio: true);
      },
      (verse, data) => _checkAudio(reciterKey, surah, verse, data),
      progress: onProgress,
    );
  }

  Uri _audioUrl(ReciterOption reciter, int chapter, int verse) {
    if (verse < 1 || verse > Quran.getSurah(chapter).verseCount) {
      throw const FormatException('Invalid verse');
    }
    final code =
        chapter.toString().padLeft(3, '0') + verse.toString().padLeft(3, '0');
    return Uri.parse('${reciter.baseUrl}/$code.mp3');
  }

  Future<Map<int, String>> loadTranslationMap({
    required String key,
    required int surah,
  }) async {
    if (kIsWeb) {
      return <int, String>{};
    }
    final file = await _translationFile(key, surah);
    if (!await file.exists()) {
      return <int, String>{};
    }

    try {
      if (await file.length() > 4000000) return {};
      final bytes = await file.readAsBytes();
      checkResource('translation/$key/$surah', bytes);
      return decodeChapter(bytes, surah, Quran.getSurah(surah).verseCount);
    } on FormatException {
      return {};
    } on FileSystemException {
      return {};
    }
  }

  Future<Uint8List?> offlineAudio({
    required String reciterKey,
    required int surah,
    required int ayah,
  }) async {
    final digest = pin(reciterKey, (surah, ayah));
    if (kIsWeb || digest == null) return null;
    final local = await _store.read(reciterKey, (surah, ayah), digest);
    if (local != null || !resourceAvailable('audio/$reciterKey/$surah/$ayah')) {
      return local;
    }
    final chapter = await _chapter(reciterKey, surah);
    return chapter.read(
      ayah,
      (bytes) => _checkAudio(reciterKey, surah, ayah, bytes),
    );
  }

  // Published builds require independent approval even on disk. A
  // withdrawal or replacement always wins over internal preview metadata.
  static String? pin(String key, AudioVerse verse) {
    final (chapter, ayah) = verse;
    if (key != defaultReciterKey && !_records.containsKey(key)) return null;
    final id = 'audio/$key/$chapter/$ayah';
    if (approvedDigests.containsKey(id)) {
      return resourceAvailable(id) ? approvedDigests[id] : null;
    }
    if (!previewAudio) return null;
    if (key != defaultReciterKey) {
      final data = _record(key, verse);
      if (data == null) return null;
      final hash = data
          .skip(4)
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      return withdrawnDigests.contains(hash) ? null : hash;
    }
    final hashes = alafasyPreviewHashes[chapter];
    if (hashes == null || ayah < 1 || ayah > hashes.length) return null;
    final digest = hashes[ayah - 1];
    return withdrawnDigests.contains(digest) ? null : digest;
  }

  Future<Map<AudioVerse, int>> savedVerses(String key) {
    _validateKey(key, true);
    return _store.inventory(key, (verse) => pin(key, verse));
  }

  Future<void> removeSavedVerse(String key, AudioVerse verse) async {
    final digest = pin(key, verse);
    if (digest != null) await _store.remove(key, verse, digest);
  }

  // Rapid taps on the same ayah share the transfer. A failed attempt is
  // never cached and every playback still checks the bytes against its pin.
  final _transfers = <(String, int, int), Future<Uint8List>>{};
  Future<Uint8List> _transfer(
    String key,
    int chapter,
    int verse,
    String digest,
  ) {
    final id = (key, chapter, verse);
    return _transfers.putIfAbsent(id, () {
      final reciter = reciterOptions.singleWhere((r) => r.key == key);
      return fetchResource(
            _client,
            _audioUrl(reciter, chapter, verse),
            audio: true,
          )
          .timeout(downloadTimeout)
          .then((bytes) {
            RecitationStore.verify(digest, bytes);
            return bytes;
          })
          .whenComplete(() {
            _transfers.remove(id);
          });
    });
  }

  Future<Uint8List> playbackAudio(
    String key,
    int chapter,
    int verse, {
    bool requireSaved = false,
  }) async {
    final ref = (chapter, verse);
    final digest = pin(key, ref);
    if (digest == null) throw const FormatException('Unavailable recording');
    final saved = await offlineAudio(
      reciterKey: key,
      surah: chapter,
      ayah: verse,
    );
    if (saved != null) return saved;
    if (requireSaved) await beforeDownload?.call();

    final bytes = await _transfer(key, chapter, verse, digest);
    if (!kIsWeb) {
      try {
        await _store.save(key, ref, digest, bytes);
      } on FileSystemException {
        // A failed save must not suppress playback or claim a download.
        if (requireSaved) rethrow;
      }
    }
    return bytes;
  }

  Future<Uint8List> reviewedAudio(String key, int chapter, int verse) async {
    final reciter = reciterOptions.firstWhere((r) => r.key == key);
    requireAvailable('audio/$key/$chapter/$verse');
    final bytes = await fetchResource(
      _client,
      _audioUrl(reciter, chapter, verse),
      audio: true,
    );
    _checkAudio(key, chapter, verse, bytes);
    return bytes;
  }

  Future<void> clearTranslations(String key) async {
    _validateKey(key, false);
    if (kIsWeb) {
      return;
    }
    final dir = Directory('${(await _baseDir()).path}/translations/$key');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  Future<void> clearAudio(String reciterKey) async {
    _validateKey(reciterKey, true);
    if (kIsWeb) {
      return;
    }
    for (final verse in (await savedVerses(reciterKey)).keys) {
      await removeSavedVerse(reciterKey, verse);
    }
    final dir = Directory('${(await _baseDir()).path}/audio/$reciterKey');
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }
}
