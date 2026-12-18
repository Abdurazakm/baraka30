import 'dart:convert';
import 'dart:io';
import 'package:baraka30/services/content_store.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bytes = utf8.encode('one');
  ContentItem item(String name) =>
      ContentItem(name, 'Test', bytes.length, sha256.convert(bytes).toString());
  late Directory temp;
  late ContentStore store;
  late int calls;
  late String body;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('baraka-test');
    calls = 0;
    body = 'one';
    store = ContentStore(
      temp,
      MockClient((req) async {
        expect(req.url.host, 'raw.githubusercontent.com');
        expect(req.url.scheme, 'https');
        expect(req.followRedirects, isFalse);
        calls++;
        return http.Response(body, 200);
      }),
      'revision',
      {for (int i = 0; i < 8; i++) '$i': item('$i')},
    );
  });
  tearDown(() async {
    store.client.close();
    await temp.delete(recursive: true);
  });
  test(
    'Integrity checks reject changed and oversized content and allow retry',
    () async {
      for (body in ['two', 'extra', '']) {
        await expectLater(store.read('0'), throwsA(isA<Exception>()));
        expect(await store.saved(store.group('Test')), 0);
      }
      body = 'one';
      await Future.wait([store.read('0'), store.read('0')]);
      expect(calls, 4);
      await store.file(item('0')).writeAsString('bad');
      expect(await store.read('0'), bytes);
      expect(calls, 5);
    },
  );
  test(
    'A paused collection resumes, reopens offline and can be removed',
    () async {
      var stop = false;
      final files = store.group('Test');
      await store.transfer(
        files,
        remove: false,
        stopped: () => stop,
        progress: (_) => stop = true,
      );
      expect(calls, lessThan(8));
      expect(calls, greaterThan(0));
      await store.transfer(
        files,
        remove: false,
        stopped: () => false,
        progress: (_) {},
      );
      expect(calls, 8);
      expect(await store.saved(files), 24);
      final offline = ContentStore(
        temp,
        MockClient((_) async => fail('Network request')),
        'revision',
        store.items,
      );
      addTearDown(offline.client.close);
      expect(await offline.read('4'), bytes);
      await offline.transfer(
        files,
        remove: true,
        stopped: () => false,
        progress: (_) {},
      );
      expect(await store.saved(files), 0);
    },
  );
  test(
    'Downloads map to the pinned repository and keep core translations',
    () {
      final files =
          jsonDecode(
                File('assets/data/downloads.json').readAsStringSync(),
              )['files']
              as Map;
      expect(files.length, 904);
      for (final key in files.keys.cast<String>()) {
        expect(key, isNot(contains('..')));
        final data = File(item(key).path).readAsBytesSync();
        expect(files[key][1], data.length, reason: key);
        expect(files[key][2], sha256.convert(data).toString(), reason: key);
      }
      for (final key in ['amharic', 'english']) {
        expect(
          files.containsKey(
            'packages/quran_flutter/assets/translations/$key.txt',
          ),
          false,
        );
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
