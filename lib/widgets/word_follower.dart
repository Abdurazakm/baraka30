import 'package:baraka30/services/interface_text.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../screens/azkar_screen.dart' show words;

class WordTimes {
  final List<String> tokens;
  final List<int> times;
  const WordTimes._(this.tokens, this.times);
  static Future<Map<String, dynamic>>? _data;
  static Future<WordTimes?> load(String verse, AudioPlayer player) async {
    final ids = verse.split(':').map(int.parse).toList();
    final data = await (_data ??= rootBundle
        .loadString('assets/data/alafasy_times.json')
        .then((s) => jsonDecode(s) as Map<String, dynamic>));
    final row = data[verse] as List?;
    if (row == null) return null;
    final duration = await player.getDuration();
    if (duration == null) return null;
    return checked(
      Quran.getVerse(surahNumber: ids.first, verseNumber: ids.last).text,
      row.cast<int>(),
      duration.inMilliseconds,
    );
  }

  static WordTimes? checked(String original, List<int> row, int duration) {
    final tokens = original.trim().split(RegExp(r'\s+'));
    if (row.isEmpty ||
        tokens.length * 2 != row.length ||
        duration <= 0 ||
        row.last > duration + 150 ||
        duration - row.last > 1500) {
      return null;
    }
    for (int i = 0; i < row.length; i += 2) {
      if (row[i] < (i == 0 ? 0 : row[i - 1]) ||
          row[i] >= row[i + 1] ||
          !RegExp(r'[ء-غف-يٱ]').hasMatch(tokens[i ~/ 2])) {
        return null;
      }
    }
    return WordTimes._(tokens, row);
  }

  int? current(int ms) {
    for (int i = 0; i < times.length; i += 2) {
      if (ms < times[i]) return null;
      if (ms < times[i + 1]) return i ~/ 2;
    }
    return null;
  }
}

class WordFollower extends StatefulWidget {
  final AudioPlayer player;
  final String verse;
  const WordFollower({super.key, required this.player, required this.verse});
  @override
  State<WordFollower> createState() => _WordFollowerState();
}

class _WordFollowerState extends State<WordFollower> {
  late final source = WordTimes.load(widget.verse, widget.player);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return FutureBuilder<WordTimes?>(
      future: source,
      builder: (context, state) {
        if (state.connectionState != ConnectionState.done) {
          return const LinearProgressIndicator();
        }
        final timing = state.data;
        if (timing == null) {
          return Text(
            words(
              context,
              'Word timing unavailable for this verse',
              'ለዚህ አንቀጽ የቃል ጊዜ አይገኝም',
            ),
          );
        }
        return StreamBuilder<Duration>(
          stream: widget.player.onPositionChanged,
          builder: (context, snapshot) {
            final active = timing.current(snapshot.data?.inMilliseconds ?? -1);
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  words(
                    context,
                    interfaceText(context, "Word timing preview · {v0}", [
                      widget.verse,
                    ]),
                    'የቃል ጊዜ ሙከራ · ${widget.verse}',
                  ),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .16,
                  ),
                  child: SingleChildScrollView(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (active != null)
                            for (int i = active - 1; i <= active + 1; i++)
                              if (i >= 0 && i < timing.tokens.length)
                                TextSpan(
                                  text: ' ${timing.tokens[i]} ',
                                  style: i == active
                                      ? TextStyle(
                                          backgroundColor:
                                              colors.primaryContainer,
                                          color: colors.onPrimaryContainer,
                                        )
                                      : null,
                                ),
                          if (active == null) const TextSpan(text: ' '),
                        ],
                      ),
                      style: const TextStyle(
                        fontFamily: 'Uthmanic',
                        fontSize: 23,
                        height: 1.85,
                      ),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
