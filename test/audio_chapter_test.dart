import 'dart:io';
import 'package:baraka30/services/audio_chapter.dart';
import 'package:baraka30/services/resource_manifest.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late AudioChapter chapter;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('audio-test-');
    chapter = AudioChapter(dir);
  });
  tearDown(() async => dir.delete(recursive: true));

  void validate(int verse, List<int> data) {
    if (data.length != 2 || data.first != verse) throw const FormatException();
  }

  Future<List<int>?> read(int verse) =>
      chapter.read(verse, (data) => validate(verse, data));

  test(
    'a partial chapter and an invalid final verse cannot replace an active pack',
    () async {
      await chapter.install(3, (n) async => [n, 1], validate);
      for (final broken in [true, false]) {
        await expectLater(
          chapter.install(3, (n) async {
            if (n < 3) return [n, 2];
            expect(await read(1), [1, 1]);
            if (broken) throw const HttpException('Interrupted');
            return [1, 2];
          }, validate),
          throwsA(broken ? isA<HttpException>() : isA<FormatException>()),
        );
        for (var n = 1; n <= 3; n++) {
          expect(await read(n), [n, 1]);
        }
        expect(dir.listSync().whereType<Directory>(), hasLength(1));
      }
      final progress = <double>[];
      await chapter.install(
        3,
        (n) async => [n, 2],
        validate,
        progress: progress.add,
      );
      expect(progress.last, 1);
      for (var n = 1; n <= 3; n++) {
        expect(await read(n), [n, 2]);
      }
      expect(dir.listSync().whereType<Directory>(), hasLength(1));
    },
  );

  test(
    'legacy audio remains intact and cannot override missing or corrupt active audio',
    () async {
      final legacy = File('${dir.path}/ayah_1.mp3');
      await legacy.writeAsBytes([1, 1]);
      expect(await read(1), [1, 1]);
      await chapter.install(1, (n) async => [n, 2], validate);
      final pointer = File('${dir.path}/active');
      final active = File(
        '${dir.path}/${await pointer.readAsString()}/ayah_1.mp3',
      );
      await active.writeAsBytes([0]);
      expect(await read(1), isNull);
      await active.delete();
      expect(await read(1), isNull);
      await pointer.writeAsString('../other');
      expect(await read(1), isNull);
      expect(await legacy.readAsBytes(), [1, 1]);
    },
  );

  test('withdrawal overrides a matching pin', () {
    const hash =
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';
    expect(
      matchesReview(
        'a',
        'abc'.codeUnits,
        manifest: const {'a': hash},
        withdrawn: const {hash},
      ),
      isFalse,
    );
  });
}
