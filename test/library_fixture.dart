import 'dart:convert';
import 'dart:io';

import 'package:baraka30/features/library/catalog.dart';
import 'package:baraka30/features/library/files.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Neutral placeholder text for checking the reader. It contains no religious
/// teaching, and none of it can reach the app: the shipped catalog is empty
/// and these approvals exist only inside the tests.
class SampleLibrary {
  SampleLibrary();

  static const revision = '0123456789abcdef0123456789abcdef01234567';

  final editions = <Map<String, Object?>>[];
  final links = <Map<String, Object?>>[];
  final people = <Map<String, Object?>>[];
  final events = <Map<String, Object?>>[];
  final relations = <Map<String, Object?>>[];
  final places = <Map<String, Object?>>[];
  final withdrawn = <String>{};

  /// Published bytes by their path in the repository.
  final files = <String, List<int>>{};

  static const review = {
    'content': 'Sample content reviewer',
    'language': 'Sample language reviewer',
    'date': '2026-01-02',
    'scope': 'Sample scope',
  };

  Map<String, Object?> file(
    String edition,
    String name,
    String type,
    List<int> bytes,
  ) {
    final hash = sha256.convert(bytes).toString();
    files['library/$edition/${hash.substring(0, 12)}/$name.$type'] = bytes;
    return {'bytes': bytes.length, 'sha256': hash};
  }

  List<int> chapterBytes(
    String edition,
    String chapter,
    String title, {
    List<Map<String, Object?>>? passages,
    Map<String, Object?> footnotes = const {},
    List<Map<String, Object?>> quiz = const [],
    String marker = '',
  }) => utf8.encode(
    jsonEncode({
      'version': 1,
      'edition': edition,
      'chapter': chapter,
      'title': title,
      'passages':
          passages ??
          [
            for (int i = 1; i <= 12; i++)
              {
                'id': 'p$i',
                'kind': i == 1 ? 'heading' : 'text',
                'text': i == 1
                    ? 'Sample heading $chapter$marker'
                    : 'Sample passage $i of $chapter. ${'Placeholder words for layout. ' * 6}',
              },
          ],
      'footnotes': footnotes,
      'quiz': quiz,
    }),
  );

  Map<String, Object?> chapter(
    String edition,
    String id, {
    String? title,
    List<String> subjects = const ['nuh'],
    int words = 360,
    String? level,
    List<Map<String, Object?>>? passages,
    Map<String, Object?> footnotes = const {},
    List<Map<String, Object?>> quiz = const [],
    Map<String, Object?> images = const {},
    Map<String, Object?>? audio,
    List<Map<String, Object?>> previous = const [],
    String marker = '',
  }) {
    final name = title ?? 'Sample chapter $id';
    return {
      'id': id,
      'title': name,
      'subjects': subjects,
      'level': ?level,
      'words': words,
      ...file(
        edition,
        id,
        'json',
        chapterBytes(
          edition,
          id,
          name,
          passages: passages,
          footnotes: footnotes,
          quiz: quiz,
          marker: marker,
        ),
      ),
      if (images.isNotEmpty) 'images': images,
      'audio': ?audio,
      if (previous.isNotEmpty) 'previous': previous,
    };
  }

  /// A chapter as it is kept after a newer revision replaces it.
  static Map<String, Object?> earlier(Map<String, Object?> chapter) => {
    for (final key in const ['title', 'bytes', 'sha256', 'images'])
      if (chapter[key] != null) key: chapter[key],
  };

  /// One neutral grey pixel.
  static final picture = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNoaGgAAAMEAYFL09IQAAAAAElFTkSuQmCC',
  );

  Map<String, Object?> edition(
    String id, {
    String area = 'prophets',
    String format = 'detailed',
    String language = 'en',
    String? title,
    String work = 'sample-work',
    List<String> uses = const [
      'display',
      'format',
      'offline',
      'chapters',
      'search',
    ],
    List<Map<String, Object?>>? chapters,
    List<Map<String, Object?>>? volumes,
    Map<String, Object?> extra = const {},
  }) {
    final record = <String, Object?>{
      'id': id,
      'area': area,
      'format': format,
      'language': language,
      'work': work,
      'title': title ?? 'Sample book $id',
      'author': 'Sample author',
      'translator': 'Sample translator',
      'publisher': 'Sample publisher',
      'edition': 'Sample edition 1',
      'rights': 'Sample permission, reference 1',
      'license': 'Sample terms',
      'source': 'https://example.org/$id',
      'review': review,
      'uses': uses,
      'volumes':
          volumes ??
          [
            {
              'chapters':
                  chapters ??
                  [
                    for (final c in const ['c1', 'c2', 'c3']) chapter(id, c),
                  ],
            },
          ],
      ...extra,
    };
    editions.add(record);
    return record;
  }

  String get catalogJson => jsonEncode({
    'version': 1,
    'revision': revision,
    'editions': editions,
    'links': links,
    'people': people,
    'events': events,
    'relations': relations,
    'places': places,
  });

  /// Approvals exactly as a release would pin them.
  Map<String, String> get manifest => {
    for (final (prefix, rows) in [
      ('library', editions),
      ('library-link', links),
      ('library-person', people),
      ('library-history', events),
      ('library-history', relations),
      ('library-history', places),
    ])
      for (final row in rows)
        '$prefix/${row['id']}': LibraryCatalog.digest(row),
  };

  LibraryCatalog catalog({Map<String, String>? approvals}) =>
      LibraryCatalog.parse(
        catalogJson,
        manifest: approvals ?? manifest,
        withdrawn: withdrawn,
      );

  /// Requests served, by repository path.
  final requests = <String>[];
  bool offline = false;

  /// Lets a test decide when a file arrives.
  Future<void> Function(String path)? hold;

  http.Client get client => MockClient((request) async {
    const prefix = '/Abdurazakm/baraka30/$revision/';
    if (offline) throw const SocketException('offline');
    if (!request.url.path.startsWith(prefix)) return http.Response('', 404);
    final path = request.url.path.substring(prefix.length);
    requests.add(path);
    await hold?.call(path);
    final bytes = files[path];
    return bytes == null
        ? http.Response('', 404)
        : http.Response.bytes(bytes, 200);
  });

  LibraryFiles open(Directory root) => LibraryFiles(catalog(), root, client);
}
