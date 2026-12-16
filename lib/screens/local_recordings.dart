import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../services/recitation_downloads.dart';
import 'azkar_screen.dart' show words;

class PersonalAudio {
  static const channel = MethodChannel('baraka30/seerahAudio');
  static Map<String, String> arguments(int chapter) {
    RangeError.checkValueInInterval(chapter, 1, 114);
    return {'key': 'personal-recitation-$chapter'};
  }

  static Future<Set<int>> saved() async {
    final saved = await channel.invokeListMethod<int>('localChapters');
    return (saved ?? const <int>[]).where((n) => n >= 1 && n <= 114).toSet();
  }

  static Future<String?> file(int chapter, {bool choose = false}) => channel
      .invokeMethod<String>(choose ? 'choose' : 'find', arguments(chapter));
  static Future<void> remove(int chapter) async {
    if (await channel.invokeMethod<bool>('forget', arguments(chapter)) !=
        true) {
      throw StateError('Could not remove the private copy');
    }
  }
}

class LocalRecordings extends StatefulWidget {
  const LocalRecordings({super.key});
  @override
  State<LocalRecordings> createState() => _LocalRecordingsState();
}

class _LocalRecordingsState extends State<LocalRecordings> {
  Set<int> saved = {};
  bool busy = false, failed = false, savedOnly = false;
  int? playing;
  AudioPlayer? player;
  StreamSubscription<void>? completion;
  String t(String en, String am) => words(context, en, am);

  @override
  void initState() {
    super.initState();
    run(0, 'refresh');
  }

  @override
  void dispose() {
    completion?.cancel();
    player?.dispose();
    super.dispose();
  }

  Future<void> run(int chapter, String action) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final stop = playing == chapter && action == 'play';
      if (player != null) await player!.stop();
      playing = null;
      if (stop || !mounted) return;
      if (action == 'play') {
        final path = await PersonalAudio.file(chapter);
        if (path == null) {
          saved = await PersonalAudio.saved();
          return;
        }
        await MediaControls.stopForLocalPreview();
        if (!mounted) return;
        final audio = player ??= AudioPlayer();
        completion ??= audio.onPlayerComplete.listen(
          (_) {
            if (mounted) setState(() => playing = null);
          },
          onError: (Object _) {
            if (mounted) {
              setState(() {
                playing = null;
                failed = true;
              });
            }
          },
        );
        playing = chapter;
        await audio.play(DeviceFileSource(path));
      } else {
        if (action == 'choose') await PersonalAudio.file(chapter, choose: true);
        if (action == 'remove') await PersonalAudio.remove(chapter);
        saved = await PersonalAudio.saved();
      }
    } catch (_) {
      playing = null;
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      for (int i = 1; i <= 114; i++)
        if (!savedOnly || saved.contains(i)) i,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('Offline recitations', 'የተቀመጡ ቅራአቶች'))),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          itemCount: items.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('My recordings', 'የእኔ ቅጂዎች'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Choose an audio file for each surah. Baraka keeps a private copy up to 32 MB. Removing a copy leaves your original file in place.',
                      'ለእያንዳንዱ ሱራ እስከ 32 ሜባ የድምፅ ፋይል ይምረጡ። ዋናው ፋይል አይሰረዝም።',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      'Online editions are awaiting review. Personal files play from the beginning without verse tracking.',
                      'የግል ቅጂዎች ከመጀመሪያ ይጫወታሉ።',
                    ),
                  ),
                  FilterChip(
                    label: Text('${t("Saved", "የተቀመጡ")} (${saved.length})'),
                    selected: savedOnly,
                    onSelected: (v) => setState(() => savedOnly = v),
                  ),
                  if (busy) const LinearProgressIndicator(),
                  if (failed)
                    TextButton.icon(
                      onPressed: () => run(0, 'refresh'),
                      icon: const Icon(Icons.refresh),
                      label: Text(
                        t('Could not open the recording. Retry', 'እንደገና ሞክር'),
                      ),
                    ),
                  if (items.isEmpty)
                    Text(t('No recordings saved yet.', 'ምንም የተቀመጠ ቅጂ የለም።')),
                ],
              );
            }
            final n = items[index - 1];
            final exists = saved.contains(n);
            final label = Quran.getSurah(n).nameEnglish;
            return ListTile(
              enabled: !busy,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                playing == n
                    ? Icons.stop_circle_outlined
                    : exists
                    ? Icons.play_circle_outline
                    : Icons.add_circle_outline,
              ),
              title: Text('$n. $label'),
              onTap: busy ? null : () => run(n, exists ? 'play' : 'choose'),
              trailing: !exists
                  ? null
                  : PopupMenuButton<String>(
                      enabled: !busy,
                      onSelected: (v) => run(n, v),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'choose',
                          child: Text(t('Replace recording', 'ቅጂ ቀይር')),
                        ),
                        PopupMenuItem(
                          value: 'remove',
                          child: Text(t('Remove private copy', 'የግል ቅጂ አስወግድ')),
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}
