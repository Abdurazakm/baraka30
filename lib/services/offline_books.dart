import 'package:baraka30/services/content_store.dart';
import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'download_integrity.dart';
import 'book_pins.dart';

/// Bundled originals remain available even with no space for a working copy.
class OfflineBooks {
  static const groups = ['Mushaf pages', 'Hadith', 'Seerah & Islamic history'];
  static List<String> files(int i) => switch (i) {
    0 => [for (int n = 1; n <= 604; n++) 'assets/madani/$n.png'],
    1 => bookPins.keys.where((p) => p.endsWith('.json')).toList(),
    _ => ['assets/data/seerah.txt'],
  };
  static Directory? _dir;
  static Future<Directory> get folder async => _dir ??= Directory(
    '${(await getApplicationSupportDirectory()).path}/offline-books',
  );
  static Future<File> file(String key) async =>
      File('${(await folder).path}/${key.split("/").last}');
  static Future<int> bytes(int i) async {
    final dir = await folder;
    if (!await dir.exists()) return 0;
    final names = files(i).map((e) => e.split('/').last).toSet();
    var total = 0;
    await for (final entry in dir.list(followLinks: false)) {
      if (entry is File && names.contains(entry.uri.pathSegments.last)) {
        total += await entry.length();
      }
    }
    return total;
  }

  static String digest(Uint8List bytes) => sha256.convert(bytes).toString();
  static Future<ByteData> load(String key, {String? pageHash}) async {
    try {
      final local = await file(key);
      if (await local.exists() && await local.length() <= 13000000) {
        final data = await local.readAsBytes();
        final hash = pageHash != null || data.length > 400000
            ? await compute(digest, data)
            : digest(data);
        if (hash == (pageHash ?? bookPins[key])) {
          return ByteData.sublistView(data);
        }
      }
    } catch (_) {
      /* Storage is optional, including during plugin startup. */
    }
    final bytes = await ContentStore.load(key);
    // Verify each scan just once, off the UI isolate while a page is sliding.
    if (pageHash != null &&
        await compute(digest, Uint8List.sublistView(bytes)) != pageHash) {
      throw const FormatException('Page integrity check failed');
    }
    return bytes;
  }

  static Future<void> install(
    int group,
    bool remove,
    void Function(double) update,
    bool Function() stop,
  ) async {
    final keys = files(group);
    final pages = group == 0 && !remove
        ? jsonDecode(
            await rootBundle.loadString('assets/madani/index.json'),
          )['pages']
        : null;
    for (final (i, key) in keys.indexed) {
      if (stop()) return;
      final local = await file(key);
      if (remove) {
        if (await local.exists()) await local.delete();
      } else {
        await local.parent.create(recursive: true);
        final expected = group == 0 ? pages['${i + 1}'][2] : bookPins[key];
        final data = Uint8List.sublistView(await ContentStore.load(key));
        final hash = data.length > 400000
            ? await compute(digest, data)
            : digest(data);
        if (hash != expected) throw const FormatException('Book integrity');
        await stageDownload(local, data, (copy) {
          if (copy.length != data.length) throw const FormatException();
        });
      }
      update((i + 1) / keys.length);
    }
  }
}
