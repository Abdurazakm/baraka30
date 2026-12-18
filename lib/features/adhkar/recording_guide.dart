import 'package:baraka30/services/content_store.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/resource_manifest.dart';
import 'data/library.dart';

/// A guide covers the exact ordered texts of one recording step. The manifest
/// pins both its metadata and the sound file. No interpolation between cues.
class RecordingGuide {
  final String asset, reciter, credit;
  final int durationMs;
  final List<(int, int, int, int)> cues;
  const RecordingGuide._(
    this.asset,
    this.reciter,
    this.credit,
    this.durationMs,
    this.cues,
  );
  static const index = 'assets/data/adhkar_guides.json';

  static Future<Map<String, List<RecordingGuide>>> load(
    AdhkarCategory category,
  ) async {
    if (!resourceAvailable(index)) return {};
    final raw = Uint8List.sublistView(await ContentStore.load(index));
    checkResource(index, raw);
    final data = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    final result = <String, List<RecordingGuide>>{};
    for (final entry in category.entries) {
      for (final x in entry.items) {
        if (x.audio == null ||
            x.stepId == null ||
            !data.containsKey(x.stepId)) {
          continue;
        }
        final texts = entry.items
            .where((part) => part.stepId == x.stepId)
            .map((x) => x.arabic)
            .toList();
        final candidates = <RecordingGuide>[];
        for (final row in data[x.stepId] as List) {
          final guide = parse(row, texts, x.audio!);
          if (resourceAvailable(guide.asset)) candidates.add(guide);
        }
        result[x.stepId!] = candidates;
      }
    }
    return result;
  }

  static RecordingGuide parse(
    Map<String, dynamic> row,
    List<String> texts,
    String file,
  ) {
    final asset = row['asset'] as String;
    final reciter = (row['reciter'] as String).trim();
    final credit = (row['credit'] as String).trim();
    final length = row['durationMs'] as int;
    if (texts.isEmpty ||
        jsonEncode(row['texts']) != jsonEncode(texts) ||
        reciter.isEmpty ||
        credit.isEmpty ||
        length <= 0 ||
        (asset != 'assets/audio/adhkar/$file' &&
            !RegExp(
              r'^assets/data/adhkar-guide-[a-zA-Z0-9_-]+\.mp3$',
            ).hasMatch(asset)) ||
        (asset == 'assets/audio/adhkar/$file' && reciter != 'Muhammad Jumah')) {
      throw const FormatException('Recording source mismatch');
    }
    final counts = texts
        .map((s) => RegExp(r'\S+').allMatches(s).length)
        .toList();
    final cues = <(int, int, int, int)>[];
    var previous = 0;
    for (final cue in row['cues'] as List) {
      if (cue is! List || cue.length != 4) {
        throw const FormatException('Invalid cue');
      }
      final start = cue[0] as int,
          end = cue[1] as int,
          part = cue[2] as int,
          word = cue[3] as int;
      if (start < previous ||
          end <= start ||
          end > length ||
          part < 0 ||
          part >= texts.length ||
          word < 0 ||
          word >= counts[part]) {
        throw const FormatException('Invalid word interval');
      }
      previous = end;
      cues.add((start, end, part, word));
    }
    return RecordingGuide._(asset, reciter, credit, length, cues);
  }

  Future<Uint8List> audio() async {
    final data = await ContentStore.load(asset);
    final bytes = Uint8List.sublistView(data);
    checkResource(asset, bytes);
    return bytes;
  }

  int? wordAt(int part, int ms) {
    for (final (from, to, item, word) in cues) {
      if (ms < from) return null;
      if (ms < to) return part == item ? word : null;
    }
    return null;
  }
}

class GuidedArabic extends StatelessWidget {
  const GuidedArabic({
    super.key,
    required this.guide,
    required this.part,
    required this.text,
    required this.style,
    required this.position,
  });
  final RecordingGuide guide;
  final int part;
  final String text;
  final TextStyle style;
  final Stream<Duration> position;

  @override
  Widget build(BuildContext context) {
    final tokens = RegExp(r'\S+').allMatches(text).toList();
    final colors = Theme.of(context).colorScheme;
    return StreamBuilder<Duration>(
      stream: position,
      builder: (context, snapshot) {
        final i = guide.wordAt(part, snapshot.data?.inMilliseconds ?? -1);
        if (i == null) {
          return SelectableText(
            text,
            style: style,
            textDirection: TextDirection.rtl,
          );
        }
        final token = tokens[i];
        return SelectableText.rich(
          TextSpan(
            children: [
              TextSpan(text: text.substring(0, token.start)),
              TextSpan(
                text: token.group(0),
                style: TextStyle(
                  color: colors.onPrimary,
                  backgroundColor: colors.primary,
                ),
              ),
              TextSpan(text: text.substring(token.end)),
            ],
          ),
          style: style,
          textDirection: TextDirection.rtl,
        );
      },
    );
  }
}
