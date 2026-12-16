import 'dart:io';
import 'package:baraka30/services/seerah_catalog.dart';
import 'package:baraka30/services/seerah_pilots.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Five expanded stories keep the original anchors and related sources',
    () {
      final blocks = File(
        'assets/data/seerah.txt',
      ).readAsStringSync().trim().replaceAll('\r', '').split('\n\n');
      expect(seerahPilots.keys, [0, 4, 5, 8, 13]);
      for (final entry in seerahPilots.entries) {
        final raw = blocks[entry.key].split('\n');
        expect(entry.value.length, raw.length - 1);
        for (final (i, p) in entry.value.indexed) {
          expect(p.length, greaterThan(100));
          expect(
            passageSources(entry.key, raw.first.split('|').last, i),
            isNotEmpty,
          );
        }
        expect(storyMinutes(entry.value, 0), inInclusiveRange(1, 3));
      }
      expect(storyMinutes([List.filled(156, 'word').join(' ')], 0), 2);
      expect(storyMinutes(['   '], 1), 1);
    },
  );
}
