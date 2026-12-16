import '../services/interface_text.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One personal recording per episode and language. Closing this sheet always
/// releases playback. A device voice is a separate, explicitly labelled action.
class SeerahRecording extends StatefulWidget {
  const SeerahRecording({
    super.key,
    required this.episode,
    required this.language,
    required this.title,
  });
  final int episode, language;
  final String title;
  @override
  State<SeerahRecording> createState() => _RecordingState();
}

class _RecordingState extends State<SeerahRecording>
    with WidgetsBindingObserver {
  static const bridge = MethodChannel('baraka30/seerahAudio');
  final player = AudioPlayer();
  final subscriptions = <StreamSubscription<dynamic>>[];
  bool busy = true, paused = false, playing = false;
  String? local, asset, error;
  Duration duration = Duration.zero, position = Duration.zero;
  double speed = 1;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String get code => ['en', 'ar', 'am'][widget.language];
  String get id => '$code-${widget.episode + 1}';
  String t(String en, String ar, String am) => studyLabel(context, en, ar, am);
  String clock(Duration value) =>
      '${value.inMinutes}:${value.inSeconds.remainder(60).toString().padLeft(2, "0")}';
  Future<T?> invoke<T>(String method) =>
      bridge.invokeMethod<T>(method, {'key': id});
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    subscriptions.addAll([
      player.onPositionChanged.listen((v) {
        if (mounted) setState(() => position = v);
      }),
      player.onDurationChanged.listen((v) {
        if (mounted) setState(() => duration = v);
      }),
      player.onPlayerStateChanged.listen((v) {
        if (mounted) {
          setState(() {
            playing = v == PlayerState.playing;
            paused = v == PlayerState.paused;
            if (v == PlayerState.completed) position = Duration.zero;
          });
        }
      }),
    ]);
    load();
  }

  Future<void> load() async {
    try {
      if (android) local = await invoke<String>('find');
      if (!mounted) return;
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final all = manifest.listAssets().toSet();
      final episodeFile = 'audio/seerah/episode-$id.mp3';
      final chapterFile = 'audio/seerah/$code-${widget.episode ~/ 3 + 1}.mp3';
      if (all.contains('assets/$episodeFile')) {
        asset = episodeFile;
      } else if (widget.episode % 3 == 0 &&
          all.contains('assets/$chapterFile')) {
        asset = chapterFile;
      }
    } catch (_) {
      /* Device voice remains available without a bundled recording. */
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && playing) player.pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    for (final sub in subscriptions) {
      sub.cancel();
    }
    player.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await task();
    } catch (_) {
      if (mounted) {
        error = t(
          'Audio unavailable. Choose a playable audio file up to 32 MB.',
          'تعذر الصوت. اختر ملفًا صوتيًا صالحًا حتى ٣٢ ميغابايت.',
          'ድምፁ አልተጫወተም። እስከ 32 ሜባ የድምፅ ፋይል ይምረጡ።',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> play() async {
    if (playing) {
      await player.pause();
      return;
    }
    if (paused) {
      await player.resume();
      return;
    }
    final Source source = local != null
        ? DeviceFileSource(local!)
        : AssetSource(asset!);
    await player.play(source);
    if (mounted && speed != 1) await player.setPlaybackRate(speed);
  }

  Future<void> choose() async {
    await player.stop();
    if (!mounted) return;
    final file = await invoke<String>('choose');
    if (file != null) {
      local = file;
      position = duration = Duration.zero;
    }
  }

  Future<void> forget() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          t('Remove this offline copy?', 'حذف النسخة المحلية؟', 'ይህ ቅጂ ይወገድ?'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t('Remove', 'حذف', 'አስወግድ')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await player.stop();
    if (await invoke<bool>('forget') != true) throw StateError('Remove failed');
    local = null;
    position = duration = Duration.zero;
  }

  @override
  Widget build(BuildContext context) {
    final source = local != null || asset != null;
    return Directionality(
      textDirection: widget.language == 1
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const CloseButton(),
                ],
              ),
              const SizedBox(height: 12),
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              if (source) ...[
                Text(
                  local != null
                      ? t('Your recording', 'تسجيلك', 'የእርስዎ ቅጂ')
                      : t('Recorded narration', 'سرد مسجّل', 'የተቀረጸ ትረካ'),
                ),
                if (duration.inMilliseconds > 0) ...[
                  Slider(
                    value: position.inMilliseconds
                        .clamp(0, duration.inMilliseconds)
                        .toDouble(),
                    max: duration.inMilliseconds.toDouble(),
                    onChanged: !paused && !playing
                        ? null
                        : (v) => player.seek(Duration(milliseconds: v.round())),
                  ),
                  Text(
                    '${clock(position)} / ${clock(duration)}',
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: busy ? null : () => run(play),
                  icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                  label: Text(
                    playing
                        ? t('Pause', 'إيقاف مؤقت', 'ለጊዜው አቁም')
                        : t('Play', 'تشغيل', 'አጫውት'),
                  ),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    for (final rate in [0.75, 1.0, 1.25, 1.5])
                      ChoiceChip(
                        label: Text('$rate×'),
                        selected: speed == rate,
                        onSelected: busy
                            ? null
                            : (_) => run(() async {
                                if (paused || playing) {
                                  await player.setPlaybackRate(rate);
                                }
                                speed = rate;
                              }),
                      ),
                  ],
                ),
              ] else if (!busy)
                Text(
                  t(
                    'No recording for this episode in this language.',
                    'لا يوجد تسجيل لهذه الحلقة بهذه اللغة.',
                    'ለዚህ ክፍል በዚህ ቋንቋ ቅጂ የለም።',
                  ),
                ),
              if (android) ...[
                const Divider(height: 26),
                Text(
                  t(
                    'Choose audio you have permission to use. A private offline copy stays on this device. Up to 32 MB.',
                    'اختر صوتًا مأذونًا به. تبقى نسخة خاصة على جهازك فقط، حتى ٣٢ ميغابايت.',
                    'ፈቃድ ያለዎትን ድምፅ ይምረጡ። እስከ 32 ሜባ የግል ቅጂ በዚህ መሣሪያ ብቻ ይቀመጣል።',
                  ),
                ),
                const SizedBox(height: 10),
                if (local == null)
                  OutlinedButton.icon(
                    onPressed: busy ? null : () => run(choose),
                    icon: const Icon(Icons.audio_file_outlined),
                    label: Text(t('Add a recording', 'أضف تسجيلًا', 'ቅጂ ያክሉ')),
                  )
                else
                  TextButton(
                    onPressed: busy ? null : () => run(forget),
                    child: Text(
                      t(
                        'Remove offline copy',
                        'حذف النسخة المحلية',
                        'ቅጂውን አስወግድ',
                      ),
                    ),
                  ),
              ],
              TextButton.icon(
                onPressed: busy
                    ? null
                    : () async {
                        if (playing || paused) await player.stop();
                        if (context.mounted) Navigator.pop(context, true);
                      },
                icon: const Icon(Icons.record_voice_over_outlined),
                label: Text(
                  t('Use device voice', 'استخدم صوت الجهاز', 'የመሣሪያ ድምፅ ተጠቀም'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
