import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../services/download_integrity.dart';
import '../services/resource_manifest.dart';
import 'models.dart';

Object? _decodeStudyBytes((Uint8List, bool, String) input) {
  final (bytes, plain, id) = input;
  if (!kDebugMode || approvedDigests.containsKey(id)) {
    checkResource(id, bytes);
  }
  if (withdrawnDigests.isNotEmpty &&
      withdrawnDigests.contains(sha256.convert(bytes).toString())) {
    throw const FormatException('Withdrawn');
  }
  final raw = utf8.decode(bytes);
  return plain ? raw : jsonDecode(raw);
}

class TafsirRepository {
  TafsirRepository({http.Client? client, Directory? directory})
    : _client = client ?? http.Client(),
      _directory = directory;
  final http.Client _client;
  final Directory? _directory;
  static const version = 'v1.2.3';
  static const _base = 'spa5k/tafsir_api@$version/tafsir';
  static const _hadith =
      'fawazahmed0/hadith-api@df57907be35291c91ad6a6691180e22ca9920784/editions/eng-bukhari/sections/65.json';
  static const _timeout = Duration(seconds: 12);
  static const _limit = 2000000;
  final Map<String, Map<int, String>> _chapters = {};
  // Another route can save, replace or remove a chapter using its own
  // repository. Never cache a miss or reuse text from an obsolete revision.
  static final _chapterRevision = <String, int>{};
  final _seenRevision = <String, int>{};
  static bool get catalogAvailable =>
      kDebugMode || resourceAvailable('study/$_base/editions.json');
  String _chapterPath(Edition edition, int surah) =>
      '$_base/${edition.slug}/$surah.json';
  Future<Map<int, String>?> chapter(
    Edition edition,
    int surah, {
    bool fetch = false,
  }) => _loadChapter(edition, surah, fetch: fetch);
  Future<Map<int, String>?> refreshChapter(Edition edition, int surah) =>
      _loadChapter(edition, surah, fetch: true, refresh: true);
  Future<Map<int, String>?> _loadChapter(
    Edition edition,
    int surah, {
    bool fetch = false,
    bool refresh = false,
  }) async {
    final path = _chapterPath(edition, surah);
    final revision = _chapterRevision[path] ?? 0;
    if (!refresh &&
        _seenRevision[path] == revision &&
        _chapters.containsKey(path)) {
      return _chapters[path];
    }
    final result = await _get(
      path,
      (json) =>
          decodeStudyChapter(json, surah, Quran.getSurah(surah).verseCount),
      cacheOnly: !fetch,
      refresh: refresh,
      limit: 24000000,
    );
    if (result == null) return null;
    if (!result.$2) throw const FileSystemException('Could not save chapter');
    if (fetch) _chapterRevision[path] = (_chapterRevision[path] ?? 0) + 1;
    _seenRevision[path] = fetch ? _chapterRevision[path]! : revision;
    if (_chapters.length >= 2) _chapters.remove(_chapters.keys.first);
    return _chapters[path] = result.$1;
  }

  Future<File> _chapterFile(Edition edition, int n) async {
    final dir = _directory ?? await getApplicationSupportDirectory();
    final hash = sha256.convert(
      utf8.encode('study/${_chapterPath(edition, n)}'),
    );
    return File('${dir.path}/study/$hash.json');
  }

  static bool canDownload(Edition ed, int? chapter) {
    if (kDebugMode) return true;
    if (chapter == null) {
      return List.generate(114, (i) => i + 1).every((n) => canDownload(ed, n));
    }
    return resourceAvailable('study/$_base/${ed.slug}/$chapter.json');
  }

  // User-selected chapters are kept in a different directory and never
  // treated as a reviewed publisher edition, even after an app update.
  Future<File> _personalFile(Edition edition, int chapter) async {
    RangeError.checkValueInInterval(chapter, 1, 114);
    final dir = _directory ?? await getApplicationSupportDirectory();
    final hash = sha256.convert(utf8.encode(_chapterPath(edition, chapter)));
    return File('${dir.path}/study/personal/$hash.json');
  }

  static Map<int, String> _privateChapter((String, int, int) args) {
    final data = jsonDecode(args.$1);
    return decodeStudyChapter(data, args.$2, args.$3);
  }

  Future<Map<int, String>> _parsePersonal(String raw, int chapter) async {
    if (raw.isEmpty || raw.length > 8388608) {
      throw const FormatException('Size');
    }
    final args = (raw, chapter, Quran.getSurah(chapter).verseCount);
    return raw.length > 100000
        ? compute(_privateChapter, args)
        : _privateChapter(args);
  }

  Future<void> importPersonal(Edition ed, int chapter, String raw) async {
    final file = await _personalFile(ed, chapter);
    await _parsePersonal(raw, chapter);
    final bytes = utf8.encode(raw);
    if (bytes.length > 8388608 ||
        withdrawnDigests.contains(sha256.convert(bytes).toString())) {
      throw const FormatException('File not supported');
    }
    await file.parent.create(recursive: true);
    await stageDownload(file, bytes, (_) {});
  }

  Future<Map<int, String>?> personalChapter(Edition ed, int chapter) async {
    try {
      final file = await _personalFile(ed, chapter);
      if (!await file.exists() || await file.length() > 8388608) return null;
      final bytes = await file.readAsBytes();
      if (withdrawnDigests.isNotEmpty &&
          withdrawnDigests.contains(sha256.convert(bytes).toString())) {
        return null;
      }
      return await _parsePersonal(utf8.decode(bytes), chapter);
    } on Exception {
      return null;
    }
  }

  final _coverage = <(String, int, bool), int>{};

  int? coverage(Edition edition, int surah, {bool personal = false}) =>
      _coverage[(edition.slug, surah, personal)];

  Future<Map<int, int>> personalSizes(Edition ed) async {
    final sizes = <int, int>{};
    for (int n = 1; n <= 114; n++) {
      final file = await _personalFile(ed, n);
      _coverage.remove((ed.slug, n, true));
      if (!await file.exists()) continue;
      final book = await personalChapter(ed, n);
      if (book != null) {
        _coverage[(ed.slug, n, true)] = book.length;
        sizes[n] = await file.length();
      }
    }
    return sizes;
  }

  Future<void> removePersonal(Edition ed, int n) async {
    final file = await _personalFile(ed, n);
    if (await file.exists()) await file.delete();
    _coverage.remove((ed.slug, n, true));
  }

  Future<Map<int, int>> sizes(Edition ed) async {
    final sizes = <int, int>{};
    for (int n = 1; n <= 114; n++) {
      final file = await _chapterFile(ed, n);
      _coverage.remove((ed.slug, n, false));
      if (!await file.exists()) continue;
      // Validate what is actually on disk, including after a failed write.
      _chapters.remove(_chapterPath(ed, n));
      final book = await chapter(ed, n);
      if (book != null) {
        _coverage[(ed.slug, n, false)] = book.length;
        sizes[n] = await file.length();
      }
    }
    return sizes;
  }

  Future<void> removeChapter(Edition ed, int n) async {
    final file = await _chapterFile(ed, n);
    if (await file.exists()) await file.delete();
    _coverage.remove((ed.slug, n, false));
    _chapters.remove(_chapterPath(ed, n));
    final path = _chapterPath(ed, n);
    _chapterRevision[path] = (_chapterRevision[path] ?? 0) + 1;
    _seenRevision.remove(path);
  }

  void close() => _client.close();

  Future<Uint8List?> _download(String path, int limit) async {
    final url = path.startsWith('translation/aya/')
        ? Uri.https('quranenc.com', '/api/v1/$path')
        : path.startsWith('verses/')
        ? Uri.https('api.quran.com', '/api/v4/$path', {
            'words': 'true',
            'word_fields': 'text_uthmani',
            'language': 'en',
          })
        : Uri.https('cdn.jsdelivr.net', '/gh/$path');
    final request = http.Request('GET', url)..followRedirects = false;
    final response = await _client.send(request).timeout(_timeout);
    if (response.statusCode != 200 || (response.contentLength ?? 0) > limit) {
      await response.stream.listen(null).cancel();
      if (response.statusCode == 404) return null;
      throw HttpException('HTTP ${response.statusCode}');
    }
    final out = BytesBuilder(copy: false);
    await for (final chunk in response.stream.timeout(_timeout)) {
      if (out.length + chunk.length > limit) {
        throw const FormatException('Resource too large');
      }
      out.add(chunk);
    }
    if (response.contentLength != null &&
        response.headers['content-encoding'] == null &&
        response.contentLength != out.length) {
      throw const FormatException('Incomplete resource');
    }
    return out.takeBytes();
  }

  Future<(T, bool)?> _get<T>(
    String path,
    T Function(Object?) parse, {
    bool cacheOnly = false,
    int limit = _limit,
    bool plain = false,
    bool refresh = false,
  }) async {
    final id = 'study/$path';
    if (cacheOnly && !kDebugMode && !resourceAvailable(id)) return null;
    if (!kDebugMode) requireAvailable(id);
    Future<T> validate(Uint8List bytes) async {
      final input = (bytes, plain, id);
      final decoded = bytes.length > 160000
          ? await compute(_decodeStudyBytes, input)
          : _decodeStudyBytes(input);
      return parse(decoded);
    }

    File? file;
    try {
      final dir = _directory ?? await getApplicationSupportDirectory();
      file = File('${dir.path}/study/${sha256.convert(utf8.encode(id))}.json');
      if (!refresh && await file.exists() && await file.length() <= limit) {
        return (await validate(await file.readAsBytes()), true);
      }
    } on Exception {
      // A damaged file can be replaced only by a validated response.
    }
    if (cacheOnly) return null;
    final bytes = await _download(
      path,
      limit,
    ).timeout(limit == _limit ? _timeout : const Duration(seconds: 90));
    if (bytes == null) return null;
    final result = await validate(bytes);
    if (file != null) {
      try {
        await file.parent.create(recursive: true);
        // Already decoded and validated above. stageDownload also compares every byte.
        await stageDownload(file, bytes, (copy) {
          if (copy.length != bytes.length) {
            throw const FormatException('Truncated resource');
          }
        });
        return (result, true);
      } on FileSystemException {
        // The study session remains usable when storage is full.
      }
    }
    return (result, false);
  }

  Future<List<Edition>> catalog() async {
    final response = await _get('$_base/editions.json', Edition.catalog);
    if (response == null || response.$1.isEmpty) {
      throw const FormatException('Catalog missing');
    }
    return response.$1;
  }

  Future<Reading?> read(Edition edition, Ayah ayah) =>
      _read(edition, ayah, cacheOnly: false);

  Future<Reading?> savedReading(Edition edition, Ayah ayah) =>
      _read(edition, ayah, cacheOnly: true);

  Future<Reading?> _read(
    Edition edition,
    Ayah ayah, {
    required bool cacheOnly,
  }) async {
    final personal = await personalChapter(edition, ayah.surah);
    if (personal != null && personal.containsKey(ayah.verse)) {
      return Reading(
        edition,
        personal[ayah.verse]!,
        true,
        personal: true,
        range: sharedRange(personal, ayah.verse),
      );
    }
    final book = await chapter(edition, ayah.surah);
    // A partial chapter must not shadow a separately saved verse.
    if (book != null && book.containsKey(ayah.verse)) {
      return Reading(
        edition,
        book[ayah.verse]!,
        true,
        range: sharedRange(book, ayah.verse),
      );
    }
    final response = await _get(
      '$_base/${edition.slug}/${ayah.surah}/${ayah.verse}.json',
      (value) {
        if (value case {'surah': int s, 'ayah': int a, 'text': String text}) {
          if (s == ayah.surah &&
              a == ayah.verse &&
              text.trim().isNotEmpty &&
              !text.contains('�')) {
            return text.trim();
          }
        }
        throw const FormatException('Invalid commentary');
      },
      cacheOnly: cacheOnly,
    );
    return response == null ? null : Reading(edition, response.$1, response.$2);
  }

  String? _morphology;
  Future<List<String>> grammar(Ayah key) async {
    const path =
        'mustafa0x/quran-morphology@8f38b39016824284f9ed16ae15069ff9102c4acf/quran-morphology.txt';
    _morphology ??= (await _get(
      path,
      (data) {
        if (data is String &&
            data.startsWith('1:1:1:1\t') &&
            data.contains('\n114:6:3:3\t')) {
          return data;
        }
        throw const FormatException('Invalid morphology');
      },
      plain: true,
      limit: 8000000,
    ))?.$1;
    final source = _morphology;
    if (source == null) throw const FormatException('Missing morphology');
    final prefix = '${key.surah}:${key.verse}:';
    final start = source.startsWith(prefix)
        ? 0
        : source.indexOf('\n$prefix') + 1;
    if (!source.startsWith(prefix, start)) {
      throw const FormatException('Missing morphology');
    }
    final lines = <String>[];
    var i = start;
    while (source.startsWith(prefix, i)) {
      final next = source.indexOf('\n', i);
      lines.add(source.substring(i, next < 0 ? source.length : next).trim());
      if (next < 0) break;
      i = next + 1;
    }
    return lines;
  }

  Future<Meaning> annotated(Ayah ayah, {required bool amharic}) async {
    final edition = amharic ? 'amharic_sadiq' : 'english_saheeh';
    final data = await _get(
      'translation/aya/$edition/${ayah.surah}/${ayah.verse}',
      (json) {
        if (json
            case {
              'result': {
                'sura': String chapter,
                'aya': String verse,
                'translation': String text,
                'footnotes': String notes,
              },
            }
            when chapter == '${ayah.surah}' &&
                verse == '${ayah.verse}' &&
                text.trim().isNotEmpty &&
                !text.contains('�')) {
          return (text: text, notes: notes);
        }
        throw const FormatException('Invalid annotated translation');
      },
    );
    if (data == null) throw const FormatException('Missing translation');
    return data.$1;
  }

  Future<List<WordDetail>> words(Ayah key) async {
    final result = await _get(
      'verses/by_key/${key.surah}:${key.verse}',
      (json) => decodeWords(json, key),
    );
    if (result == null) throw const FormatException('Missing words');
    return result.$1;
  }

  Stream<(Edition, int, Map<int, String>)> offlineChapters() async* {
    final catalog = await _get(
      '$_base/editions.json',
      Edition.catalog,
      cacheOnly: true,
    );
    if (catalog == null) return;
    final root = _directory ?? await getApplicationSupportDirectory();
    final folder = Directory('${root.path}/study');
    if (!await folder.exists()) return;
    final paths = await folder
        .list(followLinks: false)
        .where((x) => x is File)
        .map((x) => x.uri.pathSegments.last)
        .toSet();
    for (final ed in catalog.$1) {
      for (int n = 1; n <= 114; n++) {
        final name = sha256.convert(
          utf8.encode('study/${_chapterPath(ed, n)}'),
        );
        if (!paths.contains('$name.json')) continue;
        final content = await chapter(ed, n);
        if (content != null) yield (ed, n, content);
      }
      await Future<void>.delayed(Duration.zero);
    }
  }

  Future<List<Report>> muslim() async => (await collection(muslim: true))!;
  Future<List<Report>> reports() async => (await collection(muslim: false))!;
  Future<List<Report>?> collection({
    required bool muslim,
    bool cacheOnly = false,
  }) async {
    if (muslim) {
      final path = _hadith.replaceFirst(
        'eng-bukhari/sections/65',
        'eng-muslim/sections/56',
      );
      final result = await _get(path, (value) {
        if (value case {
          'metadata': {'name': 'Sahih Muslim', 'section': {'56': String _}},
          'hadiths': List rows,
        } when rows.length == 39) {
          return rows.map<Report>((row) {
            if (row case {
              'hadithnumber': int n,
              'text': String text,
              'reference': {'book': 56},
            } when n >= 7523 && n <= 7563 && text.trim().isNotEmpty) {
              return (number: n, text: text);
            }
            throw const FormatException('Invalid report');
          }).toList();
        }
        throw const FormatException('Invalid Muslim collection');
      }, cacheOnly: cacheOnly);
      if (result == null && cacheOnly) return null;
      if (result == null) throw const FormatException('Missing collection');
      return result.$1;
    }

    final result = await _get(_hadith, (value) {
      if (value case {
        'metadata': {'name': 'Sahih al Bukhari', 'section': {'65': String _}},
        'hadiths': List rows,
      }) {
        if (rows.length == 499) {
          return rows.map<Report>((row) {
            if (row case {
              'hadithnumber': num n,
              'text': String t,
            } when n >= 4474 && n <= 4977 && t.trim().isNotEmpty) {
              return (number: n, text: t);
            }
            throw const FormatException('Invalid report');
          }).toList();
        }
      }
      throw const FormatException('Invalid collection');
    }, cacheOnly: cacheOnly);
    if (result == null && cacheOnly) return null;
    if (result == null) throw const FormatException('Collection missing');
    return result.$1;
  }
}
