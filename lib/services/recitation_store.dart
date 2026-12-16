import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import 'download_integrity.dart';

typedef AudioVerse = (int, int);

/// The durable store is separate from legacy files and whole-chapter packs.
/// Each filename is bound to the expected edition digest. Only validated
/// bytes are published, and a file is checked again before playback.
class RecitationStore {
  RecitationStore({Directory? directory}) : _directory = directory;
  Directory? _directory;
  Future<Directory> get _root async => _directory ??= Directory(
    '${(await getApplicationSupportDirectory()).path}/recitations/v1',
  );

  Future<File> _file(String key, AudioVerse verse, String digest) async {
    final (chapter, ayah) = verse;
    return File('${(await _root).path}/$key/$chapter/$ayah-$digest.mp3');
  }

  static void verify(String digest, List<int> bytes) {
    if (!audioHeader(bytes) || sha256.convert(bytes).toString() != digest) {
      throw const FormatException('Recording integrity check failed');
    }
  }

  Future<Uint8List?> read(String key, AudioVerse verse, String digest) async {
    try {
      final file = await _file(key, verse, digest);
      if (!await file.exists() || await file.length() > 16000000) return null;
      final bytes = await file.readAsBytes();
      verify(digest, bytes);
      return bytes;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(
    String key,
    AudioVerse verse,
    String digest,
    Uint8List bytes,
  ) async {
    final file = await _file(key, verse, digest);
    await file.parent.create(recursive: true);
    _verified.remove(file.path);
    await stageDownload(file, bytes, (data) => verify(digest, data));
  }

  Future<void> remove(String key, AudioVerse verse, String digest) async {
    final file = await _file(key, verse, digest);
    _verified.remove(file.path);
    if (await file.exists()) await file.delete();
  }

  // Avoid hashing a complete library on every visit. Only reuse a verified
  // result while the file metadata is unchanged. Playback always rechecks.
  final _verified = <String, (int, DateTime, DateTime)>{};
  Future<Map<AudioVerse, int>> inventory(
    String key,
    String? Function(AudioVerse) pin,
  ) async {
    final folder = Directory('${(await _root).path}/$key');
    final result = <AudioVerse, int>{};
    if (!await folder.exists()) return result;
    final name = RegExp(r'^(\d+)-([a-f0-9]{64})\.mp3$');
    await for (final entity in folder.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final match = name.firstMatch(entity.uri.pathSegments.last);
      final chapter = int.tryParse(
        entity.parent.uri.pathSegments.where((s) => s.isNotEmpty).last,
      );
      if (match == null || chapter == null) continue;
      final ayah = int.tryParse(match[1]!);
      if (ayah == null || chapter < 1 || chapter > 114 || ayah < 1) continue;
      final verse = (chapter, ayah);
      final digest = pin(verse);
      if (digest == null ||
          digest != match[2] ||
          (await _file(key, verse, digest)).absolute.uri !=
              entity.absolute.uri) {
        continue;
      }
      final stat = await entity.stat();
      if (stat.type != FileSystemEntityType.file ||
          stat.size <= 128 ||
          stat.size > 16000000) {
        continue;
      }
      final stamp = (stat.size, stat.modified, stat.changed);
      if (_verified[entity.path] != stamp) {
        if (await read(key, verse, digest) == null) continue;
        _verified[entity.path] = stamp;
      }
      result[verse] = stat.size;
    }
    return result;
  }
}
