import 'package:baraka30/services/content_store.dart';
import 'package:baraka30/services/interface_text.dart';
import '../../screens/azkar_screen.dart' show dailyChanges;
import '../../services/notification_service.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'reader_focus.dart';
import 'package:flutter/services.dart';
import '../../data/tasbih.dart';
import 'data/library.dart';
import 'visuals.dart';
import 'reading_type.dart';
import 'reader_tools.dart';
import 'recording_guide.dart';
import 'entry_actions.dart';
import 'night.dart';
import 'amharic.dart';
import 'dua_card.dart';
import 'hands_free.dart';

const _credit =
    "OpenDua (https://opendua.org), by Ihsan Labs at the Human Development Fund. Based on Hisn al-Muslim by Sa'id ibn Ali ibn Wahf al-Qahtani. OpenDua editorial text, organization and the recitation by Muhammad Jumah are licensed CC BY 4.0. OpenDua makes no ownership claim over the underlying religious texts.\nhttps://creativecommons.org/licenses/by/4.0/";

Future<void> credits(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (ctx) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            interfaceText(context, "Sources & credits"),
            style: Theme.of(ctx).textTheme.headlineSmall,
          ),
          const SizedBox(height: 12),
          const SelectableText(
            'Preview · Independent religious and language review pending.\n\n$_credit\n\nRecitation by Muhammad Jumah for OpenDua. Audio · CC BY 4.0.\n\nBaraka adds short titles, artwork, filters and practice views. Full chapters preserve the edition’s order and variants. A single tap tracks one reading when no repeat count is given. Alternatives are separate choices.\n\nExtra supplications from Fitrahive\nSelected dua · Daily dua',
          ),
          ExpansionTile(
            title: Text(interfaceText(context, "Fitrahive · MIT")),
            children: [SelectableText(fitrahiveLicense)],
          ),
          for (final (font, file) in const [
            ('Noto Naskh Arabic', 'NotoNaskhArabic'),
            ('Amiri', 'Amiri'),
          ])
            ExpansionTile(
              title: Text(
                interfaceText(context, "{v0} · SIL Open Font License", [font]),
              ),
              children: [
                FutureBuilder<String>(
                  future: rootBundle.loadString('assets/fonts/$file-OFL.txt'),
                  builder: (ctx, s) => s.hasError
                      ? Text(
                          interfaceText(
                            context,
                            "Could not open the font license. Reopen Credits to try again.",
                          ),
                        )
                      : s.hasData
                      ? SelectableText(s.requireData)
                      : const LinearProgressIndicator(),
                ),
              ],
            ),
        ],
      ),
    ),
  ),
);

class AdhkarDetailScreen extends StatefulWidget {
  final AdhkarCategory category;
  final ReadingStore store;
  final Entry? initial;
  final AudioPlayer Function()? createPlayer;
  const AdhkarDetailScreen({
    super.key,
    required this.category,
    required this.store,
    this.initial,
    this.createPlayer,
  });
  @override
  State<AdhkarDetailScreen> createState() => _Reader();
}

class _Reader extends State<AdhkarDetailScreen>
    with WidgetsBindingObserver, ReaderFocus<AdhkarDetailScreen> {
  ReadingStore get store => widget.store;
  AdhkarCategory get c => widget.category;
  late int index = widget.initial == null
      ? store.resume(c, DateTime.now())
      : c.entries.indexOf(widget.initial!);
  late final pages = PageController(initialPage: index);
  AudioPlayer? player;
  Map<String, List<RecordingGuide>> guides = {};
  RecordingGuide? currentGuide;
  RecordingGuide? guideFor(DhikrItem x) {
    final name = store.prefs.getString('adhkar.reciter') ?? 'Muhammad Jumah';
    final choices = guides[x.stepId] ?? const <RecordingGuide>[];
    return choices.where((g) => g.reciter == name).firstOrNull ??
        choices
            .where((g) => g.asset == 'assets/audio/adhkar/${x.audio}')
            .firstOrNull;
  }

  Future<void> loadGuides() async {
    try {
      final reviewed = await RecordingGuide.load(c);
      if (mounted && reviewed.isNotEmpty) setState(() => guides = reviewed);
    } catch (_) {
      message('Additional recordings could not be verified.');
    }
  }

  StreamSubscription<void>? subscription;
  String? playing;
  Timer? rollover, pause;
  int sequence = 0, repeats = 0;
  int? audioPage;
  DhikrItem? active;
  bool focus = false, memorizing = false, pinching = false, yourTurn = false;
  double? zoom;
  String? selectedPart;
  bool get practice => store.prefs.getBool('adhkar.practice') ?? false;

  void resetPage(int i) {
    index = i;
    selectedPart = null;
  }

  Future<void> celebrate(DhikrItem item, DateTime now) async {
    await stop();
    if (!mounted || store.completed(c, now) != c.entries.length) return;
    final undo = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                duration: MediaQuery.disableAnimationsOf(ctx)
                    ? Duration.zero
                    : const Duration(milliseconds: 600),
                tween: Tween(begin: .7, end: 1),
                curve: Curves.easeOutCubic,
                builder: (_, scale, child) =>
                    Transform.scale(scale: scale, child: child),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 74,
                  color: Theme.of(ctx).colorScheme.primary,
                ),
              ),
              Text(
                interfaceText(context, "{v0} complete", [
                  interfaceText(context, c.title),
                ]),
                style: Theme.of(ctx).textTheme.headlineSmall,
                textAlign: TextAlign.center,
              ),
              Text(
                interfaceText(context, "{v0} of {v1} entries completed today", [
                  c.entries.length,
                  c.entries.length,
                ]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(interfaceText(context, "Done")),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(interfaceText(context, "Undo last count")),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    if (undo == true && store.day(DateTime.now()) == store.day(now)) {
      final count = store.count('${c.id}.${item.id}', now);
      if (count > 0) await record(item, count - 1, now);
    }
  }

  bool get bedtime => c.id == 28;
  bool get simple => store.prefs.getBool('adhkar.simple') ?? false;
  bool get amharic =>
      store.prefs.getBool('adhkar.am') ??
      (store.prefs.getString('app_language_code') == 'am');
  Map<String, AmharicAid> aids = {};
  Future<void> loadAids() async {
    try {
      final result = await AmharicAid.load(c);
      if (mounted && result.isNotEmpty) setState(() => aids = result);
    } catch (_) {
      message('Could not verify the Amharic edition.');
    }
  }

  Future<void> handsFree() async {
    await stop();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HandsFree(category: c, prefs: store.prefs),
      ),
    );
  }

  bool get daily => c.id == 133 || c.id == 134;
  bool get advance => store.prefs.getBool('adhkar.advance') ?? true;
  bool get continuous =>
      daily && (store.prefs.getBool('adhkar.continuous') ?? false);
  double get speed => store.prefs.getDouble('adhkar.speed') ?? 1.0;
  int get loops => store.prefs.getInt('adhkar.loops') ?? 1;

  Future<void> record(DhikrItem item, int value, DateTime now) async {
    final key = '${c.id}.${item.id}';
    final at = index;
    final write = store.change(key, value, now);
    setState(() {});
    try {
      if (!await write) throw StateError('Write failed');
      final changed = daily && await store.syncDaily(c, now);
      if (changed) {
        dailyChanges.value++;
        unawaited(NotificationService.instance.refreshSession(c.id - 133));
      }
      if (changed &&
          mounted &&
          at == index &&
          value == item.target &&
          store.day(DateTime.now()) == store.day(now) &&
          store.completed(c, now) == c.entries.length) {
        await celebrate(item, now);
        return;
      }
      if (!mounted ||
          at != index ||
          !daily ||
          !advance ||
          value != item.target ||
          store.day(DateTime.now()) != store.day(now) ||
          !store.complete(c, c.entries[at], now)) {
        return;
      }
      var next = c.entries.indexWhere(
        (e) => !store.complete(c, e, now),
        at + 1,
      );
      if (next < 0) {
        next = c.entries.indexWhere((e) => !store.complete(c, e, now));
      }
      if (next < 0 || next == at) return;

      pages.jumpToPage(next);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(context, "Entry {v0} complete", [at + 1]),
            ),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () {
                if (!mounted || store.day(DateTime.now()) != store.day(now)) {
                  return;
                }
                pages.jumpToPage(at);
                if (store.count(key, now) == value) {
                  record(item, value - 1, now);
                }
              },
            ),
          ),
        );
    } catch (_) {
      message('Could not save progress');
    }
  }

  void finished() {
    final item = active;
    if (!mounted || item == null || playing == null || yourTurn) return;
    final token = sequence;
    if (practice) {
      setState(() => yourTurn = true);
      pause = Timer(
        Duration(
          seconds:
              ((currentGuide == null
                          ? item.durationSeconds ?? 5
                          : currentGuide!.durationMs / 1000) /
                      speed)
                  .ceil()
                  .clamp(3, 600),
        ),
        () {
          if (mounted && sequence == token) advanceAudio(item, token);
        },
      );
      return;
    }
    advanceAudio(item, token);
  }

  void advanceAudio(DhikrItem item, int token) {
    pause?.cancel();
    if (yourTurn) setState(() => yourTurn = false);
    if (++repeats < loops) {
      pause = Timer(const Duration(seconds: 1), () {
        if (mounted && sequence == token) play(item, replay: true);
      });
      return;
    }
    if (continuous) {
      final available = [
        for (final (i, e) in c.entries.indexed)
          for (final x in e.items)
            if (x.audio != null) (i, x),
      ];
      final pos = available.indexWhere((a) => a.$2.id == item.id);
      if (pos >= 0 && pos + 1 < available.length) {
        final (to, next) = available[pos + 1];
        pause = Timer(const Duration(seconds: 1), () {
          if (!mounted || sequence != token) return;
          if (index != to) {
            audioPage = to;
            pages.jumpToPage(to);
          }
          play(next);
        });
        return;
      }
    }
    setState(() {
      playing = null;
      active = null;
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(loadGuides());
    unawaited(loadAids());
    schedule();
  }

  void schedule() {
    rollover?.cancel();
    final now = DateTime.now();
    rollover = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        if (mounted) {
          setState(() {});
          schedule();
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      schedule();
    } else if (playing != null) {
      stop();
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> save(Future<bool> value) async {
    setState(() {});
    try {
      if (!await value) message('Could not save changes');
    } catch (_) {
      message('Could not save changes');
    }
  }

  Future<void> stop() async {
    sequence++;
    pause?.cancel();
    active = null;
    currentGuide = null;
    yourTurn = false;
    if (playing == null) return;
    setState(() => playing = null);
    try {
      await player?.stop();
    } catch (_) {
      message('Could not stop playback');
    }
  }

  Future<void> play(DhikrItem item, {bool replay = false}) async {
    if (!replay && playing == item.id) return stop();
    final token = ++sequence;
    pause?.cancel();
    if (!replay) repeats = 0;
    active = item;
    final guide = guideFor(item);
    currentGuide = guide;
    yourTurn = false;
    setState(() => playing = item.id);
    try {
      final p = player ??= widget.createPlayer?.call() ?? AudioPlayer();
      subscription ??= p.onPlayerComplete.listen((_) => finished());
      await p.stop();
      if (!mounted || playing != item.id || sequence != token) return;
      final source = guide == null
          ? compactEdition
                ? BytesSource(
                    await ContentStore.instance.read(
                      'assets/audio/adhkar/${item.audio}',
                    ),
                    mimeType: 'audio/mpeg',
                  )
                : AssetSource('audio/adhkar/${item.audio}')
          : BytesSource(await guide.audio(), mimeType: 'audio/mpeg');
      if (!mounted || token != sequence) return;
      await p.play(source);
      if (mounted && token == sequence) await p.setPlaybackRate(speed);
    } catch (_) {
      if (!mounted || token != sequence) return;
      active = null;
      setState(() => playing = null);
      message('Recording unavailable');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    rollover?.cancel();
    pause?.cancel();
    subscription?.cancel();
    player?.dispose();
    pages.dispose();
    super.dispose();
  }

  String get sourceCredit => c.id >= 136
      ? 'Fitrahive · ${c.id == 138 ? "Daily dua" : "Selected dua"}\n$fitrahiveLicense'
      : _credit;
  Future<void> send(Entry entry, bool share) async {
    final source = sourceCredit;
    final text = [
      entry.title,
      for (final x in entry.items)
        [x.full, if (x.target > 1) '×${x.target}'].join('\n'),
      entry.reference,
      source,
      'Baraka preview · Independent review pending',
    ].join('\n\n');
    try {
      if (share) {
        await const MethodChannel(
          'baraka30/reader',
        ).invokeMethod<void>('shareAdhkar', {'text': text});
      } else {
        await Clipboard.setData(ClipboardData(text: text));
        message('Copied with source');
      }
    } catch (_) {
      message('Action unavailable. Try copying the entry.');
    }
  }

  void options() {
    stop();
    final sample = c.entries[index].items
        .map((item) => item.arabic)
        .firstWhere((value) => value.isNotEmpty, orElse: () => '');
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) {
          void update(Future<bool> f) {
            save(f);
            refresh(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AdhkarTypeControls(
                    type: AdhkarType(store.prefs),
                    sample: sample,
                    update: update,
                  ),
                  SwitchListTile(
                    title: Text(interfaceText(context, "Simple reading")),
                    subtitle: Text(
                      interfaceText(
                        context,
                        "Larger print, less decoration and fewer controls.",
                      ),
                    ),
                    value: simple,
                    onChanged: (value) =>
                        update(store.prefs.setBool('adhkar.simple', value)),
                  ),
                  if (bedtime)
                    SwitchListTile(
                      title: Text(interfaceText(context, "Night reading")),
                      subtitle: Text(
                        interfaceText(
                          context,
                          "Use a dark background whenever Before sleep opens.",
                        ),
                      ),
                      value: store.prefs.getBool('adhkar.sleepDark') ?? false,
                      onChanged: (value) => update(
                        store.prefs.setBool('adhkar.sleepDark', value),
                      ),
                    ),
                  ReadingPapers(prefs: store.prefs, update: update),
                  SwitchListTile(
                    title: Text(interfaceText(context, "Arabic only")),
                    value: store.arabicOnly,
                    onChanged: (v) =>
                        update(store.prefs.setBool('adhkar.arabicOnly', v)),
                  ),
                  if (!store.arabicOnly) ...[
                    if (aids.isNotEmpty)
                      SwitchListTile(
                        title: Text(
                          interfaceText(context, "Amharic reading aids · አማርኛ"),
                        ),
                        value: amharic,
                        onChanged: (value) =>
                            update(store.prefs.setBool('adhkar.am', value)),
                      )
                    else if (amharic)
                      ListTile(
                        title: Text(
                          interfaceText(context, "Amharic reading aids · አማርኛ"),
                        ),
                        subtitle: Text(
                          interfaceText(
                            context,
                            "Translation and pronunciation review pending. Arabic recordings are available for practice.",
                          ),
                        ),
                      ),
                    SwitchListTile(
                      title: Text(interfaceText(context, "Transliteration")),
                      value: store.latin,
                      onChanged: (x) =>
                          update(store.prefs.setBool('adhkar.latin', x)),
                    ),
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, "English translation"),
                      ),
                      value: store.english,
                      onChanged: (x) =>
                          update(store.prefs.setBool('adhkar.en', x)),
                    ),
                  ],
                  const Divider(height: 28),
                  Text(
                    interfaceText(context, "Playback & counting"),
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  SwitchListTile(
                    title: Text(interfaceText(context, "Listen and repeat")),
                    subtitle: Text(
                      interfaceText(
                        context,
                        "Pause after each recording for your turn. Listening never adds a count.",
                      ),
                    ),
                    value: practice,
                    onChanged: (v) =>
                        update(store.prefs.setBool('adhkar.practice', v)),
                  ),
                  if (daily) ...[
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, "Next entry after counting"),
                      ),
                      value: advance,
                      onChanged: (x) =>
                          update(store.prefs.setBool('adhkar.advance', x)),
                    ),
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, "Play recordings in order"),
                      ),
                      subtitle: Text(
                        interfaceText(context, "Listening never adds a count."),
                      ),
                      value: continuous,
                      onChanged: (x) =>
                          update(store.prefs.setBool('adhkar.continuous', x)),
                    ),
                  ],
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final rate in [0.75, 1.0, 1.25])
                        ChoiceChip(
                          label: Text(
                            interfaceText(context, "{v0}× speed", [rate]),
                          ),
                          selected: speed == rate,
                          onSelected: (_) => update(
                            store.prefs.setDouble('adhkar.speed', rate),
                          ),
                        ),
                    ],
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final n in [1, 2, 3])
                        ChoiceChip(
                          label: Text(
                            interfaceText(context, "Play ×{v0}", [n]),
                          ),
                          selected: loops == n,
                          onSelected: (_) =>
                              update(store.prefs.setInt('adhkar.loops', n)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: bedtime
        ? nightTheme(context, store.prefs)
        : ReadingPaper.current(store.prefs).apply(Theme.of(context)),
    child: simple
        ? MediaQuery.withClampedTextScaling(
            minScaleFactor: 1.25,
            child: Builder(builder: buildReader),
          )
        : Builder(builder: buildReader),
  );

  Widget buildReader(BuildContext context) {
    final inset = ((MediaQuery.sizeOf(context).width - 700) / 2).clamp(
      12.0,
      double.infinity,
    );
    final entry = c.entries[index];
    final saved = store.favorites.contains(entry.id);
    final minimal = focus || simple;
    final parts = entry.items.where((x) => x.recitable).toList();
    final part =
        parts.where((x) => x.id == selectedPart).firstOrNull ??
        parts.firstOrNull;
    return Scaffold(
      body: PinchReading(
        size: zoom ?? store.size,
        onScale: (size) {
          if (!pinching || zoom != size) {
            setState(() {
              pinching = true;
              zoom = size;
            });
          }
        },
        onEnd: () {
          final value = zoom;
          setState(() {
            pinching = false;
            zoom = null;
          });
          if (value != null) {
            save(store.prefs.setDouble(AdhkarType.sizeKey, value));
          }
        },
        child: PageView.builder(
          physics: pinching ? const NeverScrollableScrollPhysics() : null,
          controller: pages,
          itemCount: c.entries.length,
          onPageChanged: (i) {
            if (audioPage != i) stop();
            audioPage = null;
            setState(() => resetPage(i));
            unawaited(store.remember(c, i, DateTime.now()));
          },
          itemBuilder: (ctx, i) {
            final e = c.entries[i];
            return CustomScrollView(
              physics: pinching ? const NeverScrollableScrollPhysics() : null,
              key: PageStorageKey('${c.id}.$i'),
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: minimal ? kToolbarHeight : 186,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  flexibleSpace: minimal
                      ? null
                      : FlexibleSpaceBar(
                          background: Padding(
                            padding: EdgeInsets.only(
                              top:
                                  MediaQuery.paddingOf(ctx).top +
                                  kToolbarHeight,
                            ),
                            child: bedtime ? const NightSky() : AdhkarScene(c),
                          ),
                        ),
                  actions: [
                    IconButton(
                      tooltip: simple
                          ? interfaceText(context, "Standard reading")
                          : focus
                          ? 'Leave focus mode'
                          : 'Focus mode',
                      icon: Icon(
                        focus ? Icons.fullscreen_exit : Icons.fullscreen,
                      ),
                      onPressed: () {
                        if (simple) {
                          save(store.prefs.setBool('adhkar.simple', false));
                        } else {
                          setState(() => focus = !focus);
                        }
                      },
                    ),
                    IconButton(
                      tooltip: store.arabicOnly
                          ? interfaceText(context, "Show reading aids")
                          : interfaceText(context, "Arabic only"),
                      onPressed: () => save(
                        store.prefs.setBool(
                          'adhkar.arabicOnly',
                          !store.arabicOnly,
                        ),
                      ),
                      icon: Icon(
                        store.arabicOnly
                            ? Icons.translate
                            : Icons.translate_outlined,
                      ),
                      isSelected: store.arabicOnly,
                    ),
                    IconButton(
                      tooltip: interfaceText(context, "Reading settings"),
                      onPressed: options,
                      icon: const Icon(Icons.text_fields),
                    ),
                    if (!minimal)
                      IconButton(
                        tooltip: saved
                            ? interfaceText(context, "Remove bookmark")
                            : interfaceText(context, "Bookmark"),
                        onPressed: () => save(store.star(entry.id)),
                        icon: Icon(
                          saved ? Icons.bookmark : Icons.bookmark_outline,
                        ),
                      ),
                    PopupMenuButton<String>(
                      tooltip: interfaceText(context, "Entry options"),
                      onSelected: (choice) {
                        switch (choice) {
                          case 'recall':
                            setState(() => memorizing = !memorizing);
                          case 'folder':
                            chooseFolders(context, store, entry);
                          case 'source':
                            showEntrySource(
                              context,
                              c,
                              entry,
                              () => credits(context),
                            );
                          case 'report':
                            reportEntry(context, c, entry);
                          case 'copy':
                            send(entry, false);
                          case 'card':
                            stop();
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DuaCardPage(
                                  entry: entry,
                                  credit: sourceCredit,
                                ),
                              ),
                            );
                          case 'share':
                            send(entry, true);
                        }
                      },
                      itemBuilder: (_) => [
                        if (parts.isNotEmpty || memorizing)
                          PopupMenuItem(
                            value: 'recall',
                            child: Text(
                              memorizing
                                  ? interfaceText(
                                      context,
                                      "End memory practice",
                                    )
                                  : interfaceText(context, "Memory practice"),
                            ),
                          ),
                        PopupMenuItem(
                          value: 'folder',
                          child: Text(interfaceText(context, "Save to folder")),
                        ),
                        PopupMenuItem(
                          value: 'source',
                          child: Text(interfaceText(context, "Entry source")),
                        ),
                        PopupMenuItem(
                          value: 'report',
                          child: Text(
                            interfaceText(context, "Report an issue"),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'copy',
                          child: Text(interfaceText(context, "Copy entry")),
                        ),
                        if (parts.isNotEmpty)
                          PopupMenuItem(
                            value: 'card',
                            child: Text(
                              interfaceText(context, "Share dua card"),
                            ),
                          ),
                        PopupMenuItem(
                          value: 'share',
                          child: Text(interfaceText(context, "Share entry")),
                        ),
                      ],
                    ),
                  ],
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 16, inset, 32),
                  sliver: SliverList.list(
                    children: [
                      if (!focus) ...[
                        Text(
                          interfaceText(context, c.title),
                          style: Theme.of(ctx).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          e.title,
                          style: Theme.of(
                            ctx,
                          ).textTheme.bodyLarge?.copyWith(height: 1.45),
                        ),
                      ],
                      if (!focus && (daily || bedtime)) ...[
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: handsFree,
                          icon: const Icon(Icons.headphones_rounded),
                          label: Text(
                            interfaceText(context, "Hands-free listening"),
                          ),
                        ),
                        if (bedtime) BedtimeChecklist(store.prefs),
                      ],
                      if (c.id == 138)
                        Text(
                          interfaceText(
                            context,
                            "A general supplication for good character. No specific occasion is prescribed here.",
                          ),
                        ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () =>
                              showEntrySource(ctx, c, e, () => credits(ctx)),
                          child: Text(
                            interfaceText(context, "{v0} · Review pending", [
                              e.reference,
                            ]),
                          ),
                        ),
                      ),
                      for (final x in e.items) reading(ctx, x, e, part),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: inset),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (zoom != null)
                Text(
                  interfaceText(context, "Arabic size · {v0}", [zoom!.round()]),
                ),
              if (yourTurn)
                TextButton.icon(
                  onPressed: () {
                    if (active != null) advanceAudio(active!, sequence);
                  },
                  icon: const Icon(Icons.skip_next),
                  label: Text(interfaceText(context, "Your turn · Continue")),
                ),
              if (part != null) ...[
                const SizedBox(height: 8),
                counter(part, parts),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: interfaceText(context, "Previous entry"),
                    onPressed: index > 0
                        ? () => pages.jumpToPage(index - 1)
                        : null,
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Flexible(
                    child: Text(
                      interfaceText(context, "{v0} of {v1}", [
                        index + 1,
                        c.entries.length,
                      ]),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (playing != null)
                    IconButton(
                      tooltip: interfaceText(context, "Stop playback"),
                      onPressed: stop,
                      icon: const Icon(Icons.stop_circle),
                    ),
                  IconButton(
                    tooltip: interfaceText(context, "Next entry"),
                    onPressed: index + 1 < c.entries.length
                        ? () => pages.jumpToPage(index + 1)
                        : null,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget counter(DhikrItem item, List<DhikrItem> parts) {
    final key = '${c.id}.${item.id}';
    return ReadingCounter(
      count: store.count(key, DateTime.now()).clamp(0, item.target),
      target: item.target,
      part: parts.length < 2 ? null : 'Part ${parts.indexOf(item) + 1}',
      increment: () {
        final now = DateTime.now();
        final value = store.count(key, now);
        if (value >= item.target) return;
        HapticFeedback.lightImpact();
        record(item, value + 1, now);
      },
      undo: () {
        final now = DateTime.now();
        final value = store.count(key, now);
        if (value > 0) record(item, value - 1, now);
      },
    );
  }

  Widget supportText(
    BuildContext context,
    String? label,
    String text, {
    bool latin = false,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null) ...[
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
          ],
          SelectableText(
            text,
            textDirection: TextDirection.ltr,
            style: AdhkarType(store.prefs).body(context, latin: latin),
          ),
        ],
      ),
    );
  }

  Widget reading(
    BuildContext context,
    DhikrItem x,
    Entry entry,
    DhikrItem? selected,
  ) {
    final theme = Theme.of(context);
    final palette = theme.colorScheme;
    final type = AdhkarType(store.prefs);
    final parts = entry.items.where((item) => item.recitable).toList();
    final listening =
        playing != null &&
        !yourTurn &&
        (playing == x.id || x.stepId != null && x.stepId == active?.stepId);
    final recall = memorizing && x.recitable;
    final guide = guideFor(x);
    final available = guides[x.stepId] ?? const <RecordingGuide>[];
    final voices = {'Muhammad Jumah', for (final g in available) g.reciter};
    final reciter = guide?.reciter ?? 'Muhammad Jumah';
    final timed =
        listening &&
        currentGuide != null &&
        currentGuide!.cues.isNotEmpty &&
        player != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: listening
          ? palette.primaryContainer
          : x.recitable
          ? palette.surfaceContainerLow
          : palette.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (parts.length > 1 && x.recitable)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ChoiceChip(
                  label: Text(
                    interfaceText(context, "{v0} part {v1} · {v2}/{v3}", [
                      selected == x ? "Counting" : "Select",
                      parts.indexOf(x) + 1,
                      store.count("${c.id}.${x.id}", DateTime.now()),
                      x.target,
                    ]),
                  ),
                  selected: selected == x,
                  onSelected: (_) => setState(() => selectedPart = x.id),
                ),
              ),
            if (x.context.isNotEmpty)
              Text(x.context, style: theme.textTheme.titleMedium),
            if (!x.recitable)
              Text(
                x.kind == 'instruction'
                    ? interfaceText(context, "Instruction")
                    : interfaceText(context, "Narration"),
                style: theme.textTheme.labelLarge,
              ),
            if (x.audio != null) ...[
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    onPressed: () => play(x),
                    icon: Icon(playing == x.id ? Icons.stop : Icons.play_arrow),
                    label: Text(
                      playing == x.id
                          ? interfaceText(context, "Stop")
                          : interfaceText(context, "Listen · {v0}", [reciter]),
                    ),
                  ),
                  if (voices.length > 1)
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.record_voice_over_outlined),
                      tooltip: interfaceText(context, "Choose reciter"),
                      initialValue: reciter,
                      itemBuilder: (_) => [
                        for (final name in voices)
                          PopupMenuItem(value: name, child: Text(name)),
                      ],
                      onSelected: (value) {
                        stop();
                        save(store.prefs.setString('adhkar.reciter', value));
                      },
                    ),
                ],
              ),
              if (guide != null)
                Text(guide.credit, style: theme.textTheme.bodySmall),
            ],
            if (x.arabic.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: recall
                    ? RecallPractice(
                        key: ValueKey(x.id),
                        arabic: x.arabic,
                        style: type.arabic(context, fontSize: zoom),
                      )
                    : timed
                    ? GuidedArabic(
                        key: ValueKey((x.id, sequence)),
                        text: x.arabic,
                        style: type.arabic(context, fontSize: zoom),
                        guide: currentGuide!,
                        position: player!.onPositionChanged,
                        part: entry.items
                            .where((part) => part.stepId == x.stepId)
                            .toList()
                            .indexOf(x),
                      )
                    : SelectableText(
                        x.arabic,
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.start,
                        style: type.arabic(context, fontSize: zoom),
                      ),
              ),
            if (!store.arabicOnly &&
                !recall &&
                x.latin.isNotEmpty &&
                store.latin)
              supportText(context, 'Transliteration', x.latin, latin: true),
            if (!store.arabicOnly &&
                !recall &&
                amharic &&
                aids[x.id] != null) ...[
              if (aids[x.id]!.pronunciation case final guide?)
                supportText(context, 'Pronunciation · አነባበብ', guide),
              if (aids[x.id]!.meaning case final text?)
                supportText(context, 'Meaning · ትርጉም', text),
              Text(aids[x.id]!.source, style: theme.textTheme.bodySmall),
            ],
            if (x.english.isNotEmpty &&
                (!x.recitable ||
                    (!recall && !store.arabicOnly && store.english)))
              supportText(
                context,
                x.recitable ? 'English translation' : null,
                x.english,
              ),
          ],
        ),
      ),
    );
  }
}
