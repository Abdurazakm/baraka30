import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../services/app_errors.dart';
import '../../services/interface_text.dart';
import '../../widgets/recovery.dart';
import 'catalog.dart';
import 'files.dart';
import 'widgets.dart';

/// Authorized narration for one chapter. It is downloaded only when a reader
/// asks for it, and playback stops when they leave the chapter.
class ChapterAudio extends StatefulWidget {
  const ChapterAudio({
    super.key,
    required this.files,
    required this.audio,
    this.createPlayer,
  });
  final LibraryFiles files;
  final LibraryAudio audio;
  final AudioPlayer Function()? createPlayer;

  @override
  State<ChapterAudio> createState() => _ChapterAudioState();
}

class _ChapterAudioState extends State<ChapterAudio>
    with WidgetsBindingObserver {
  AudioPlayer? player;
  final events = <StreamSubscription<Object?>>[];
  PlayerState state = PlayerState.stopped;
  Duration position = Duration.zero;
  bool busy = false;

  Duration get length => Duration(seconds: widget.audio.seconds);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState value) {
    if (value == AppLifecycleState.paused && state == PlayerState.playing) {
      unawaited(player?.pause());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final event in events) {
      event.cancel();
    }
    player?.dispose();
    super.dispose();
  }

  AudioPlayer prepare() {
    final ready = player;
    if (ready != null) return ready;
    final created = player = widget.createPlayer?.call() ?? AudioPlayer();
    events.addAll([
      created.onPlayerStateChanged.listen((value) {
        if (!mounted) return;
        setState(() {
          state = value;
          if (value == PlayerState.completed) position = Duration.zero;
        });
      }),
      created.onPositionChanged.listen((value) {
        if (mounted) setState(() => position = value);
      }),
    ]);
    return created;
  }

  Future<void> toggle() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (state == PlayerState.playing) {
        await player!.pause();
      } else if (state == PlayerState.paused) {
        await player!.resume();
      } else {
        // The file is verified before it is played.
        final file = await widget.files.audio(widget.audio);
        if (!mounted) return;
        await prepare().play(DeviceFileSource(file.path));
      }
    } catch (error) {
      if (mounted) {
        showProblem(
          context,
          AppProblem.from(error, fallback: AppProblem.network),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String clock(Duration value) =>
      '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final playing = state == PlayerState.playing;
    final open = playing || state == PlayerState.paused;
    final most = length.inMilliseconds.toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: interfaceText(context, playing ? 'Pause' : 'Listen'),
                  onPressed: busy ? null : toggle,
                  icon: Icon(playing ? Icons.pause : Icons.headphones),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    [
                      interfaceText(context, 'Read by {v0}', [
                        widget.audio.narrator,
                      ]),
                      clock(length),
                      fileSize(widget.audio.file.bytes),
                    ].join(' · '),
                  ),
                ),
              ],
            ),
            if (busy) const LinearProgressIndicator(),
            if (open)
              Slider(
                max: most,
                value: position.inMilliseconds.toDouble().clamp(0, most),
                semanticFormatterCallback: (v) =>
                    clock(Duration(milliseconds: v.round())),
                onChanged: (v) {
                  final to = Duration(milliseconds: v.round());
                  setState(() => position = to);
                  unawaited(player?.seek(to));
                },
              ),
          ],
        ),
      ),
    );
  }
}
