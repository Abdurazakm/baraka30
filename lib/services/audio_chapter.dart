import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'download_integrity.dart';

// Only a complete generation is visible. Unreferenced staging directories are
// never used, even if the process died while writing the last verse.
class AudioChapter {
  final Directory directory;
  AudioChapter(this.directory);

  File get _pointer => File('${directory.path}/active');
  static final _valid = RegExp(r'^pack-[a-zA-Z0-9_-]+$');

  Future<String?> _active() async {
    if (!await _pointer.exists()) return null;
    if (await _pointer.length() > 128) {
      throw const FormatException('Bad audio pointer');
    }
    final name = await _pointer.readAsString();
    if (!_valid.hasMatch(name)) {
      throw const FormatException('Bad audio pointer');
    }
    return name;
  }

  Future<Uint8List?> read(int verse, void Function(List<int>) verify) async {
    try {
      final current = await _active();
      // Legacy files can only be used before the first pack activation.
      final base = current == null
          ? directory.path
          : '${directory.path}/$current';
      final file = File('$base/ayah_$verse.mp3');
      if (!await file.exists() || await file.length() > 16000000) return null;
      final bytes = await file.readAsBytes();
      verify(bytes);
      return bytes;
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<void> install(
    int count,
    Future<List<int>> Function(int) fetch,
    void Function(int, List<int>) verify, {
    void Function(double)? progress,
  }) async {
    if (count < 1 || count > 286) throw ArgumentError.value(count);
    await directory.create(recursive: true);
    final previous = await _active();
    final pending = await directory.createTemp('pack-');
    final name = pending.uri.pathSegments.where((s) => s.isNotEmpty).last;
    var committed = false;
    try {
      for (var n = 1; n <= count; n++) {
        final bytes = await fetch(n);
        await stageDownload(
          File('${pending.path}/ayah_$n.mp3'),
          bytes,
          (data) => verify(n, data),
        );
        if (n < count) progress?.call(n / count);
      }
      await stageDownload(_pointer, utf8.encode(name), (data) {
        if (!_valid.hasMatch(utf8.decode(data))) {
          throw const FormatException('Bad audio pointer');
        }
      });
      committed = true;
    } finally {
      if (!committed && await pending.exists()) {
        await pending.delete(recursive: true);
      }
    }
    if (previous != null && previous != name) {
      try {
        await Directory('${directory.path}/$previous').delete(recursive: true);
      } on FileSystemException {
        // A reader might still have the old file open. Keep the new pack active.
      }
    }
    progress?.call(1);
  }
}
