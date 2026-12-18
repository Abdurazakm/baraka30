import 'package:baraka30/services/content_store.dart';
import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/recitation_downloads.dart';
import 'data/library.dart';
import 'reading_type.dart';
import 'night.dart';

typedef Track = ({Entry entry, DhikrItem item});

List<Track> sessionTracks(AdhkarCategory c) => [
  for (final entry in c.entries)
    for (final x in entry.items)
      if (x.audio != null) (entry: entry, item: x),
];

class HandsFree extends StatefulWidget {
  const HandsFree({
    super.key,
    required this.category,
    required this.prefs,
    this.createPlayer,
  });
  final AdhkarCategory category;
  final SharedPreferences prefs;
  final AudioPlayer Function()? createPlayer;
  @override
  State<HandsFree> createState() => _HandsFreeState();
}

class _HandsFreeState extends State<HandsFree> with WidgetsBindingObserver {
  late final tracks = sessionTracks(widget.category);
  late final player = widget.createPlayer?.call() ?? AudioPlayer();
  late final StreamSubscription<void> subscription;
  int index = 0, session = 0;
  int minutes = 0;
  late int gap = (widget.prefs.getInt('adhkar.gap') ?? 2).clamp(0, 30);
  bool running = false,
      waiting = false,
      paused = false,
      working = false,
      background = false,
      done = false;
  String? error;
  Timer? next, sleep;
  Track get track => tracks[index];
  double get rate =>
      (widget.prefs.getDouble('adhkar.speed') ?? 1).clamp(.75, 1.25);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    subscription = player.onPlayerComplete.listen((_) {
      if (!running || paused || waiting || working) return;
      if (index + 1 >= tracks.length) {
        stop(finished: true);
        return;
      }
      setState(() => waiting = true);
      scheduleNext();
    });
  }

  void scheduleNext() {
    next?.cancel();
    final token = session;
    next = Timer(Duration(seconds: gap), () {
      if (mounted && token == session && running && !paused) start(index + 1);
    });
  }

  void timer(int value) {
    sleep?.cancel();
    setState(() => minutes = value);
    if (value > 0) {
      sleep = Timer(Duration(minutes: value), () {
        if (mounted) stop();
      });
    }
  }

  Future<void> publish([int position = 0]) async {
    if (!mounted || !running) return;
    final ready = await androidAudio('media', {
      'title':
          '${widget.category.title} Adhkar · ${index + 1}/${tracks.length}',
      'artist': 'Muhammad Jumah · OpenDua',
      'playing': !paused,
      'position': position,
      'duration': (track.item.durationSeconds ?? 0) * 1000,
      'speed': (rate * 1000).round(),
    });
    if (mounted && running && ready != background) {
      setState(() => background = ready);
    }
  }

  Future<void> command(MethodCall call) async {
    if (!mounted) return;
    if (call.method == 'stop') {
      await stop();
      return;
    }
    if (!running) return;
    try {
      switch (call.method) {
        case 'next':
          if (index + 1 < tracks.length) {
            await start(index + 1);
          } else {
            await stop(finished: true);
          }
        case 'previous':
          await start(index > 0 ? index - 1 : 0);
        case 'pause':
          if (paused) return;
          if (working) {
            await stop();
            return;
          }
          next?.cancel();
          setState(() => paused = true);
          if (!waiting) await player.pause();
          await publish(
            (await player.getCurrentPosition())?.inMilliseconds ?? 0,
          );
        case 'play':
          if (!paused) return;
          setState(() => paused = false);
          if (waiting) {
            await start(index + 1);
          } else {
            await player.resume();
            await publish(
              (await player.getCurrentPosition())?.inMilliseconds ?? 0,
            );
          }
        case 'seek':
          if (!waiting && !working) {
            final ms = (call.arguments as int).clamp(
              0,
              (track.item.durationSeconds ?? 600) * 1000,
            );
            await player.seek(Duration(milliseconds: ms));
            await publish(ms);
          }
      }
    } catch (_) {
      await stop(failed: true);
    }
  }

  Future<void> start(int at) async {
    if (working || at < 0 || at >= tracks.length) return;
    final token = ++session;
    next?.cancel();
    setState(() {
      working = true;
      running = true;
      paused = false;
      done = false;
      waiting = false;
      error = null;
      index = at;
    });
    try {
      await MediaControls.takeAdhkar(this, command);
      if (!mounted || session != token) {
        MediaControls.releaseAdhkar(this);
        return;
      }
      await player.stop();
      if (!mounted || session != token) return;
      await publish();
      if (!mounted || session != token) return;
      final path = 'audio/adhkar/${track.item.audio}';
      final source = compactEdition
          ? BytesSource(
              await ContentStore.instance.read('assets/$path'),
              mimeType: 'audio/mpeg',
            )
          : AssetSource(path);
      if (!mounted || session != token) return;
      await player.play(source);
      if (!mounted || session != token) return;
      if (rate != 1) await player.setPlaybackRate(rate);
      if (mounted && session == token) setState(() => working = false);
    } catch (_) {
      if (mounted && session == token) await stop(failed: true);
    }
  }

  Future<void> stop({bool finished = false, bool failed = false}) async {
    session++;
    next?.cancel();
    sleep?.cancel();
    MediaControls.releaseAdhkar(this);
    if (mounted) {
      setState(() {
        minutes = 0;
        working = false;
        running = false;
        paused = false;
        waiting = false;
        done = finished;
        background = false;
        error = failed
            ? 'Recording unavailable. Try again or skip this item.'
            : null;
      });
    }
    try {
      await player.stop();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !background && running) stop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    session++;
    next?.cancel();
    sleep?.cancel();
    subscription.cancel();
    MediaControls.releaseAdhkar(this);
    player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final night = widget.category.id == 28;
    return Theme(
      data: night ? nightTheme(context, widget.prefs) : Theme.of(context),
      child: Builder(
        builder: (ctx) {
          final theme = Theme.of(ctx);
          final colors = theme.colorScheme;
          return Scaffold(
            appBar: AppBar(
              title: Text(interfaceText(context, "Hands-free listening")),
            ),
            body: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  if (night) const NightSky(),
                  Text(
                    widget.category.title,
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(interfaceText(context, "Muhammad Jumah · OpenDua")),
                  const SizedBox(height: 16),
                  if (tracks.isEmpty)
                    Text(interfaceText(context, "No recordings available."))
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Text(
                              done
                                  ? interfaceText(context, "Listening complete")
                                  : waiting && !paused
                                  ? 'Practice pause'
                                  : track.entry.reference,
                              style: theme.textTheme.titleMedium,
                              semanticsLabel: track.entry.reference,
                            ),
                            const SizedBox(height: 12),
                            LinearProgressIndicator(
                              value: done ? 1 : (index + 1) / tracks.length,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              interfaceText(context, "Recording {v0} of {v1}", [
                                index + 1,
                                tracks.length,
                              ]),
                            ),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              children: [
                                IconButton(
                                  tooltip: interfaceText(
                                    context,
                                    "Previous recording",
                                  ),
                                  onPressed: working || index == 0
                                      ? null
                                      : () => start(index - 1),
                                  icon: const Icon(Icons.skip_previous),
                                ),
                                IconButton.filled(
                                  tooltip: !running
                                      ? interfaceText(
                                          context,
                                          "Play recordings",
                                        )
                                      : paused
                                      ? 'Resume'
                                      : 'Pause',
                                  onPressed: working
                                      ? null
                                      : () => !running
                                            ? start(done ? 0 : index)
                                            : command(
                                                MethodCall(
                                                  paused ? 'play' : 'pause',
                                                ),
                                              ),
                                  iconSize: 38,
                                  icon: Icon(
                                    !running || paused
                                        ? Icons.play_arrow_rounded
                                        : Icons.pause,
                                  ),
                                ),
                                IconButton(
                                  tooltip: interfaceText(
                                    context,
                                    "Next recording",
                                  ),
                                  onPressed:
                                      working || index + 1 == tracks.length
                                      ? null
                                      : () => start(index + 1),
                                  icon: const Icon(Icons.skip_next),
                                ),
                                if (running)
                                  IconButton(
                                    tooltip: interfaceText(context, "Stop"),
                                    onPressed: stop,
                                    icon: const Icon(
                                      Icons.stop_circle_outlined,
                                    ),
                                  ),
                              ],
                            ),
                            if (error != null)
                              Text(
                                error!,
                                style: TextStyle(color: colors.error),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      interfaceText(context, "Pause between recordings"),
                      style: theme.textTheme.titleMedium,
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final seconds in [0, 2, 5, 10, 20, 30])
                          ChoiceChip(
                            label: Text(
                              seconds == 0
                                  ? interfaceText(context, "None")
                                  : '${seconds}s',
                            ),
                            selected: gap == seconds,
                            onSelected: (_) {
                              setState(() => gap = seconds);
                              widget.prefs.setInt('adhkar.gap', seconds);
                              if (waiting && !paused) scheduleNext();
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      interfaceText(context, "Sleep timer"),
                      style: theme.textTheme.titleMedium,
                    ),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final m in [0, 5, 10, 15, 30, 60])
                          ChoiceChip(
                            label: Text(
                              m == 0
                                  ? interfaceText(context, "Off")
                                  : interfaceText(context, "{v0} min", [m]),
                            ),
                            selected: minutes == m,
                            onSelected: (_) => timer(m),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      interfaceText(
                        context,
                        "Plays the available recordings once in order. Reading counts stay unchanged.",
                      ),
                    ),
                    if (running)
                      Text(
                        background
                            ? interfaceText(
                                context,
                                "Android media controls active. Keep this player open while listening.",
                              )
                            : interfaceText(
                                context,
                                "Keep this screen visible for playback.",
                              ),
                      ),
                    const Divider(height: 28),
                    Text(track.entry.title, style: theme.textTheme.titleMedium),
                    for (final x in track.entry.items.where(
                      (e) => e.stepId == track.item.stepId,
                    ))
                      Text(
                        x.arabic,
                        textDirection: TextDirection.rtl,
                        style: AdhkarType(widget.prefs).arabic(ctx),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
