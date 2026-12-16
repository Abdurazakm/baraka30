// Run from the repository root with a destination HTML path. This uses the
// actual Dart constants, including pilot overrides and reading-specific sources.
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:baraka30/services/seerah_episodes.dart';
import 'package:baraka30/services/seerah_evidence.dart';
import 'package:baraka30/services/seerah_narratives.dart';
import 'package:baraka30/services/seerah_pilots.dart';
import 'package:baraka30/services/study_lessons.dart';

void main(List<String> args) {
  if (args.length != 1) throw ArgumentError('Provide one output HTML file');
  final raw = File(
    'assets/data/seerah.txt',
  ).readAsStringSync().trim().replaceAll('\r', '').split('\n\n');
  if (raw.length != 36 ||
      companionReadings.length != 72 ||
      seerahNarratives.length != 36) {
    throw StateError('Incomplete series');
  }
  final rows = <Map<String, dynamic>>[];
  for (final (i, block) in raw.indexed) {
    final lines = block.split('\n'), head = lines.first.split('|');
    for (int slot = 0; slot < 3; slot++) {
      final id = i * 3 + slot;
      final side = slot == 0 ? null : companionReadings[i * 2 + slot - 1];
      final titles = side?.titles ?? [head[1], studies[i][1], studies[i][2]];
      final body = side == null
          ? [seerahPilots[i] ?? lines.skip(1).toList(), ...seerahNarratives[i]]
          : [
              for (final text in side.text) [text],
            ];
      final refs = episodeSources(id, head.last);
      if (refs.isEmpty ||
          body.length != 3 ||
          body.any((b) => b.isEmpty || b.any((s) => s.trim().isEmpty))) {
        throw StateError('Missing text or sources for $id');
      }
      final data = {
        'id': id + 1,
        'chapter': i + 1,
        'period': head.first,
        'titles': titles,
        'texts': body,
        'refs': refs,
        'core': slot == 0,
      };
      rows.add({
        ...data,
        'hash': sha256.convert(utf8.encode(jsonEncode(data))).toString(),
      });
    }
  }
  final template = File('tool/series_review.html').readAsStringSync();
  final result = template.replaceFirst(
    '/*DATA*/',
    jsonEncode(rows).replaceAll('<', r'\u003c'),
  );
  File(args.single).writeAsStringSync(result);
  stdout.writeln(
    'Checked and exported ${rows.length} episodes in three languages.',
  );
}
