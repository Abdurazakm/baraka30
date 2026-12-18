import 'dart:typed_data' show BytesBuilder;
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'download_integrity.dart';
import 'resource_manifest.dart';

const compactEdition = bool.fromEnvironment('BARAKA_COMPACT');

class ContentItem {
  const ContentItem(this.key, this.group, this.length, this.hash);
  final String key, group, hash;
  final int length;
  String get path => key.replaceFirst(RegExp(r'^packages/'), 'third_party/');
}

class ContentStore {
  ContentStore(this.root, this.client, this.revision, this.items);

  final Directory root;
  final http.Client client;
  final String revision;
  final Map<String, ContentItem> items;
  final _loading = <String, Future<Uint8List>>{};
  static late ContentStore instance;
  static Future<void> initialize() async {
    final data =
        jsonDecode(await rootBundle.loadString('assets/data/downloads.json'))
            as Map;
    final files = data['files'] as Map;
    instance = ContentStore(
      await getApplicationSupportDirectory(),
      http.Client(),
      data['revision'],
      {
        for (final String key in files.keys)
          key: ContentItem(key, files[key][0], files[key][1], files[key][2]),
      },
    );
  }

  static Future<ByteData> load(String key) async {
    if (!compactEdition || !instance.items.containsKey(key)) {
      return rootBundle.load(key);
    }
    return ByteData.sublistView(await instance.read(key));
  }

  static Future<String> text(String key) async {
    if (!compactEdition || !instance.items.containsKey(key)) {
      return rootBundle.loadString(key);
    }
    return utf8.decode(await instance.read(key));
  }

  static Future<void> azan(String id) async {
    if (compactEdition && !id.startsWith('content://')) {
      await instance.read('android/app/src/main/res/raw/azan_$id.mp3');
    }
  }

  List<ContentItem> group(String name) =>
      items.values.where((e) => e.group == name).toList();
  File file(ContentItem item) => File('${root.path}/library/${item.key}');
  Future<Uint8List> read(String key) => _loading.putIfAbsent(
    key,
    () => _read(items[key]!).whenComplete(() {
      // Returning the removed future would make it wait for itself.
      _loading.remove(key);
    }),
  );

  static String _hash(Uint8List bytes) => sha256.convert(bytes).toString();
  Future<bool> valid(ContentItem item, Uint8List bytes) async =>
      bytes.length == item.length &&
      !withdrawnDigests.contains(item.hash) &&
      (bytes.length > 500000 ? await compute(_hash, bytes) : _hash(bytes)) ==
          item.hash;

  Future<Uint8List> _read(ContentItem item) async {
    final target = file(item);
    if (await target.exists() && await target.length() == item.length) {
      final bytes = await target.readAsBytes();
      if (await valid(item, bytes)) return bytes;
    }
    final uri = Uri.https(
      'raw.githubusercontent.com',
      '/Abdurazakm/baraka30/$revision/${item.path}',
    );
    final request = http.Request('GET', uri)..followRedirects = false;
    const timeout = Duration(seconds: 25);
    final response = await client.send(request).timeout(timeout);
    if (response.statusCode != 200 ||
        (response.contentLength ?? 0) > item.length) {
      await response.stream.listen(null).cancel();
      throw const HttpException('Download unavailable');
    }
    final buffer = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(timeout)) {
      if (buffer.length + chunk.length > item.length) {
        throw const FormatException('Unexpected size');
      }
      buffer.add(chunk);
    }
    final bytes = buffer.takeBytes();
    if (!await valid(item, bytes)) {
      throw const FormatException('Unexpected content');
    }
    await target.parent.create(recursive: true);
    await stageDownload(target, bytes, (_) {});
    return bytes;
  }

  Future<int> saved(List<ContentItem> files) async {
    var total = 0;
    for (final item in files) {
      final f = file(item);
      if (await f.exists() && await f.length() == item.length) {
        total += item.length;
      }
    }
    return total;
  }

  Future<void> transfer(
    List<ContentItem> files, {
    required bool remove,
    required bool Function() stopped,
    required ValueChanged<int> progress,
  }) async {
    var count = 0, done = 0, failed = false;
    Future<void> worker() async {
      while (!failed && !stopped() && count < files.length) {
        final item = files[count++];
        try {
          if (remove) {
            final f = file(item);
            if (await f.exists()) await f.delete();
          } else {
            await read(item.key);
          }
          done += item.length;
          progress(done);
        } catch (_) {
          failed = true;
          rethrow;
        }
      }
    }

    await Future.wait(List.generate(3, (_) => worker()));
  }
}
