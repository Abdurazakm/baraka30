import 'package:baraka30/services/reading_targets.dart';
import 'package:baraka30/services/resource_manifest.dart';
import 'dart:io';
import 'dart:convert';
import 'package:adhan/adhan.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:baraka30/screens/prayer_screen.dart';
import 'package:baraka30/screens/study_screen.dart';
import 'package:baraka30/services/download_integrity.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'city midnight and next Fajr use the selected calendar even on another clock',
    () {
      final instant = DateTime.utc(2026, 12, 31, 21, 5);
      for (final city in cities.keys) {
        final local = prayerClock(instant, city);
        expect(local, DateTime.utc(2027, 1, 1, 0, 5));
        final (lat, lng) = cities[city]!;
        final place = Coordinates(lat, lng);
        final times = calculate(place, local, false)!;
        expect(prayerClock(times.fajr, city).day, 1);
        expect(
          upcoming(times, instant, place, false, city: city)?.value,
          times.fajr,
        );
        final next = upcoming(times, times.isha, place, false, city: city)!;
        expect(prayerClock(next.value, city).day, 2);
        expect(next.value.isAfter(times.isha), isTrue);
      }
      expect(prayerClock(instant, null), instant.toLocal());
    },
  );
  test(
    'unlisted downloads and legacy cached files are blocked even in debug',
    () {
      for (final id in ['audio/unknown/1/1', 'translation/unknown/1']) {
        expect(() => requireAvailable(id), throwsFormatException);
        expect(() => checkResource(id, [1, 2, 3]), throwsFormatException);
      }
    },
  );
  test(
    'repeat readings retain legacy page ids and only advance at 604 unique pages',
    () {
      final records = [for (int i = 1; i < 604; i++) i.toString(), '1', 'bad'];
      expect(ReadingRound.fromRecords(records, 2).number, 1);
      records.add('604');
      final second = ReadingRound.fromRecords(records, 2);
      expect(second.pages, isEmpty);
      expect(second.record(1), '605');
      expect(ReadingRound.fromRecords([...records, '605'], 2).pages, {1});
      expect(ReadingRound.fromRecords(records, 1).pages.length, 604);
    },
  );

  test(
    'daily and prayer quotas conserve complete rounds across every month length',
    () {
      for (final start in [
        DateTime(2025, 2),
        DateTime(2024, 2),
        DateTime(2026, 4),
        DateTime(2026, 12),
      ]) {
        for (final rounds in [1, 2, 3]) {
          var total = 0;
          for (
            int day = 1;
            day <= DateTime(start.year, start.month + 1, 0).day;
            day++
          ) {
            final date = DateTime(start.year, start.month, day);
            final blocks = List.generate(
              5,
              (i) => prayerPagesFor(rounds, date, i),
            );
            final sum = blocks.reduce((a, b) => a + b);
            expect(sum, dailyPagesFor(rounds, date));
            expect(blocks.first - blocks.last, lessThanOrEqualTo(1));
            total += sum;
          }
          expect(total, 604 * rounds);
        }
      }
    },
  );

  test('review hashes bind bytes to one edition and passage', () {
    const pins = {
      'a': 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    };
    expect(matchesReview('a', utf8.encode('abc'), manifest: pins), isTrue);
    expect(matchesReview('b', utf8.encode('abc'), manifest: pins), isFalse);
    expect(matchesReview('a', utf8.encode('abd'), manifest: pins), isFalse);
  });
  test('every plan covers each page once in order', () {
    for (final n in [7, 15, 29, 30, 60, 90]) {
      for (final rounds in [1, 2, 3]) {
        var end = 0;
        for (var day = 1; day <= n; day++) {
          final range = pageRange(day, n, rounds);
          expect(range.$1, end + 1);
          end = range.$2;
        }
        expect(end, rounds * 604);
      }
    }
  });
  test('Arabic search strips marks only for comparison', () {
    expect(searchForm('  كِتَاب  '), 'كتاب');
    expect(searchForm('Words'), 'words');
  });
  test('after Isha the next prayer is tomorrow Fajr', () {
    final place = Coordinates(9.03, 38.74);
    final date = DateTime(2026, 12, 31);
    final times = calculate(place, date, false)!;
    final next = upcoming(times, times.isha, place, false)!;
    expect(next.key, Prayer.fajr);
    expect(next.value, calculate(place, DateTime(2027, 1, 1), false)!.fajr);
  });
  test('invalid chapter cannot replace previous bytes', () async {
    final dir = await Directory.systemTemp.createTemp('baraka-test-');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/chapter');
    final good = utf8.encode(
      '{"result":[{"sura":2,"aya":1,"translation":"fixture"}]}',
    );
    void check(List<int> bytes) {
      decodeChapter(bytes, 2, 1);
    }

    await stageDownload(file, good, check);
    for (final text in [
      '{"result":[]}',
      '{"result":[{"sura":1,"aya":1,"translation":"fixture"}]}',
      '{"result":[{"sura":2,"aya":1,"translation":"82"}]}',
      '{"result":[{"sura":2,"aya":2,"translation":"fixture"}]}',
      '{',
    ]) {
      await expectLater(
        stageDownload(file, utf8.encode(text), check),
        throwsFormatException,
      );
      expect(await file.readAsBytes(), good);
    }
  });
  test(
    'redirects, bad status and wrong origin never return download data',
    () async {
      for (final status in [302, 403, 500]) {
        final client = MockClient((r) async => http.Response('bad', status));
        await expectLater(
          fetchResource(client, Uri.https('quranenc.com', '/'), audio: false),
          throwsA(isA<HttpException>()),
        );
        await expectLater(
          fetchResource(client, Uri.https('example.com', '/'), audio: false),
          throwsFormatException,
        );
      }
    },
  );
}
