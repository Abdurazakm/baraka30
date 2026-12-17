import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'local_recordings.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:quran_flutter/quran_flutter.dart';
import '../services/listening.dart';
import '../services/recitation_store.dart';
import '../services/offline_quran_service.dart';
import '../services/translation_review.dart';
import '../services/notification_service.dart';
import '../services/practice_schedule.dart';
import '../widgets/word_follower.dart';
import 'recitation_downloads_screen.dart';
import 'azkar_screen.dart' show words;

String clockText(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}';
String? caption(Listening a, AudioVerse v) => a.meaning == 'Off'
    ? null
    : bundledMeaning(
        a.meaning == 'English' ? QuranLanguage.english : QuranLanguage.amharic,
        v.$1,
        v.$2,
      );

class MiniListening extends StatelessWidget {
  const MiniListening(this.audio, this.open, {super.key});
  final Listening audio;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final a = audio, v = a.current;
    if (v == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Material(
        elevation: 3,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(24),
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (caption(a, v) case final text?)
              InkWell(
                onTap: open,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                    text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: open,
                    child: Text(
                      a.personal ? '⌃  My recording' : '⌃  ${verseTitle(v)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (a.browsing || !a.follow)
                  IconButton(
                    tooltip: interfaceText(context, "Go to ayah"),
                    onPressed: () {
                      a.browsing = false;
                      a.turn(v);
                      a.update();
                    },
                    icon: const Icon(Icons.my_location),
                  ),
                ...transport(context, a, null),
                IconButton(
                  tooltip: interfaceText(context, 'Stop'),
                  onPressed: a.stop,
                  icon: const Icon(Icons.stop_rounded),
                ),
              ],
            ),
            Timeline(a, compact: true),
          ],
        ),
      ),
    );
  }
}

List<Widget> transport(
  BuildContext context,
  Listening a,
  VoidCallback? start,
) => [
  IconButton(
    tooltip: interfaceText(context, 'Previous ayah'),
    onPressed: a.busy || a.personal || a.current == null
        ? null
        : () => a.skip(-1),
    icon: const Icon(Icons.skip_previous_rounded),
  ),
  IconButton.filled(
    tooltip: interfaceText(
      context,
      a.playing
          ? 'Pause'
          : a.waiting
          ? 'Continue'
          : 'Play',
    ),
    onPressed: a.busy
        ? null
        : a.current == null
        ? start
        : a.toggle,
    icon: Icon(a.playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
  ),
  IconButton(
    tooltip: interfaceText(context, 'Next ayah'),
    onPressed: a.busy || a.personal || a.current == null
        ? null
        : () => a.skip(1),
    icon: const Icon(Icons.skip_next_rounded),
  ),
];

class Timeline extends StatefulWidget {
  const Timeline(this.audio, {this.compact = false, super.key});
  final Listening audio;
  final bool compact;
  @override
  State<Timeline> createState() => _TimelineState();
}

class _TimelineState extends State<Timeline> {
  double? drag;
  @override
  Widget build(BuildContext context) {
    final a = widget.audio;
    return ListenableBuilder(
      listenable: Listenable.merge([a.position, a.duration]),
      builder: (_, child) {
        final max = a.duration.value.inMilliseconds.toDouble();
        final value = (drag ?? a.position.value.inMilliseconds.toDouble())
            .clamp(0.0, max);
        if (widget.compact) {
          return LinearProgressIndicator(
            minHeight: 2,
            value: a.busy
                ? null
                : max == 0
                ? 0
                : value / max,
          );
        }
        return Row(
          children: [
            Text(clockText(value ~/ 1000)),
            Expanded(
              child: Slider(
                value: value,
                max: max > 0 ? max : 1,
                onChanged: a.busy || max == 0 || a.waiting
                    ? null
                    : (x) => setState(() => drag = x),
                onChangeEnd: (x) {
                  setState(() => drag = null);
                  a.seek(Duration(milliseconds: x.round()));
                },
              ),
            ),
            Text('−${clockText((max - value) ~/ 1000)}'),
          ],
        );
      },
    );
  }
}

class ListeningScreen extends StatefulWidget {
  const ListeningScreen(this.audio, this.initial, this.page, {super.key});
  final Listening audio;
  final AudioVerse initial;
  final int page;
  @override
  State<ListeningScreen> createState() => _ListeningScreenState();
}

class _ListeningScreenState extends State<ListeningScreen> {
  Listening get a => widget.audio;
  late AudioVerse selected = widget.initial;
  bool picking = false;
  Future<void> personalFile(
    AudioVerse verse, {
    bool replace = false,
    bool remove = false,
  }) async {
    if (picking || a.busy) return;
    setState(() => picking = true);
    try {
      if (remove) {
        if (a.personal) await a.stop();
        await PersonalAudio.remove(verse.$1);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(t('Private copy removed', 'የግል ቅጂ ተሰርዟል'))),
          );
        }
        return;
      }
      final path =
          (replace ? null : await PersonalAudio.file(verse.$1)) ??
          await PersonalAudio.file(verse.$1, choose: true);
      if (mounted && path != null) await a.playPersonal(verse, path);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Choose an audio file up to 32 MB.',
                'እስከ 32 ሜባ የድምፅ ፋይል ይምረጡ።',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  String t(String en, String am) => words(context, en, am);
  String playlist = 'Saved';
  Widget pick<T>(
    String title,
    T value,
    Map<T, String> options,
    ValueChanged<T> change,
  ) => ListTile(
    title: Text(interfaceText(context, title)),
    trailing: DropdownButton<T>(
      value: value,
      underline: const SizedBox.shrink(),
      items: [
        for (final item in options.entries)
          DropdownMenuItem(
            value: item.key,
            child: Text(interfaceText(context, item.value)),
          ),
      ],
      onChanged: (v) {
        if (v != null) {
          change(v);
          a.update();
        }
      },
    ),
  );
  Widget section(IconData icon, String title, List<Widget> children) =>
      ExpansionTile(
        leading: Icon(icon),
        title: Text(title),
        children: children,
      );
  Future<void> reminder() async {
    final service = NotificationService.instance;
    final time = await showTimePicker(
      context: context,
      initialTime:
          service.parseTime(a.prefs.getString('listen.reminder')) ??
          const TimeOfDay(hour: 19, minute: 0),
    );
    if (time != null) await changeReminder(time);
  }

  Future<void> changeReminder(TimeOfDay? time) async {
    try {
      await NotificationService.instance.listeningReminder(time);
      a.update();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(context, "Check notification permissions."),
            ),
          ),
        );
      }
    }
  }

  Future<void> newList() async {
    String value = '';
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(interfaceText(context, "New playlist")),
        content: TextField(
          maxLength: 32,
          autofocus: true,
          onChanged: (s) => value = s.trim(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: Text(interfaceText(context, "Create")),
          ),
        ],
      ),
    );
    if (!mounted || name == null || name.isEmpty || name == 'Saved') return;
    if (!a.list('names').contains(name)) a.toggleItem('names', name);
    setState(() => playlist = name);
  }

  Future<void> range(AudioVerse v) async {
    int first = v.$2, last = v.$2;
    final max = Quran.getSurah(v.$1).verseCount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => AlertDialog(
          title: Text(surahTitle(context, Quran.getSurah(v.$1))),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              pick(
                'From',
                first,
                {for (int i = 1; i <= max; i++) i: '$i'},
                (i) => refresh(() {
                  first = i;
                  if (last < i) last = i;
                }),
              ),
              pick('Through', last, {
                for (int i = first; i <= max; i++) i: '$i',
              }, (i) => refresh(() => last = i)),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(interfaceText(context, "Play range")),
            ),
          ],
        ),
      ),
    );
    if (!mounted || ok != true) return;
    a.queue = [];
    a.sample = null;
    a.continuous = false;
    a.pass = 1;
    a.start = (v.$1, first);
    a.end = (v.$1, last);
    await a.play(a.start!);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: a,
    builder: (context, _) {
      final v = a.current ?? selected, ref = reference(v);
      if (a.current != null && a.sample == null) selected = v;
      final available = OfflineQuranService.pin(a.edition, v) != null;
      final local = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      final favorites = a.list('favorites');
      final recordings = OfflineQuranService.reciterOptions
          .where((r) => r.key != englishRecording)
          .toList();
      final text = Quran.getVerse(surahNumber: v.$1, verseNumber: v.$2).text;
      final tokens = text.trim().split(RegExp(r'\s+'));
      final key = 'playlist.$playlist';
      final entries = a.list(key);
      final review = a.prefs.getStringList('review.queue') ?? [];
      final schedule = PracticeSchedule(a.prefs);
      final due = review
          .where((r) => (schedule.due(r) ?? '').compareTo(a.today) <= 0)
          .toList();
      final reminderTime = a.prefs.getString('listen.reminder');
      Widget playList(List<String> items, String title) {
        final verses = items.map(readVerse).whereType<AudioVerse>().toList();
        return ListTile(
          leading: const Icon(Icons.queue_music),
          title: Text('$title · ${verses.length}'),
          enabled: verses.isNotEmpty,
          onTap: () => a.begin(verses.first, playlist: verses),
        );
      }

      return Scaffold(
        appBar: AppBar(
          title: Text(t('Listening', 'ማዳመጥ')),
          actions: [
            IconButton(
              tooltip: t('Downloads', 'ውርዶች'),
              icon: const Icon(Icons.download_for_offline_outlined),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RecitationDownloadsScreen(
                      edition: a.edition,
                      page: widget.page,
                    ),
                  ),
                );
                if (mounted) a.syncReciter();
              },
            ),
            if (a.current != null)
              IconButton(
                tooltip: interfaceText(context, "Stop"),
                icon: const Icon(Icons.stop_rounded),
                onPressed: a.stop,
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                children: [
                  Text(
                    verseTitle(v),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  Text(a.label(a.source), textAlign: TextAlign.center),
                  if (!available && !a.personal)
                    Text(
                      t(
                        'Online recitation is awaiting review.',
                        'የመስመር ላይ ቅራአት ማረጋገጫ ይጠብቃል።',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: 16),
                  if (a.hidden) ...[
                    if (a.hints > 0)
                      Text(
                        tokens.take(a.hints).join(' '),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 25, height: 1.9),
                      ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: a.hints >= tokens.length
                              ? null
                              : () {
                                  a.hints++;
                                  a.update();
                                },
                          child: Text(interfaceText(context, "Next word")),
                        ),
                        TextButton(
                          onPressed: () {
                            a.hidden = false;
                            a.update();
                          },
                          child: Text(interfaceText(context, "Reveal ayah")),
                        ),
                      ],
                    ),
                  ] else ...[
                    if (a.timed && a.words && !a.busy)
                      WordFollower(
                        key: ValueKey(ref),
                        player: a.player,
                        verse: ref,
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: SingleChildScrollView(
                          key: ValueKey(ref),
                          child: Text(
                            text,
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(fontSize: 26, height: 1.9),
                          ),
                        ),
                      ),
                    if (caption(a, v) case final meaning?)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          meaning,
                          textAlign: TextAlign.center,
                          style: const TextStyle(height: 1.55),
                        ),
                      ),
                  ],
                  if (a.error case final message?)
                    Text(message, textAlign: TextAlign.center),
                  if (a.busy)
                    const LinearProgressIndicator()
                  else
                    Timeline(a, key: ValueKey((ref, a.source))),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: transport(
                      context,
                      a,
                      available ? () => a.begin(v, resume: v == a.last) : null,
                    ),
                  ),
                  if (a.waiting)
                    Center(
                      child: Text(
                        interfaceText(context, "Your turn to recite"),
                      ),
                    ),
                  if (a.current != null)
                    TextButton(
                      onPressed: () {
                        a.browsing = false;
                        Navigator.pop(context);
                        a.turn(v);
                      },
                      child: Text(t('Go to playing ayah', 'ወደ አንቀጹ ሂድ')),
                    ),
                  if (a.current != null && widget.initial != v)
                    TextButton(
                      onPressed: () => a.begin(widget.initial),
                      child: Text(
                        interfaceText(context, "Play from {v0}", [
                          reference(widget.initial),
                        ]),
                      ),
                    ),
                  const Divider(),
                  section(
                    Icons.graphic_eq,
                    t('Reciter & quality', 'ቃሪ እና ጥራት'),
                    [
                      Text(
                        OfflineQuranService.previewAudio
                            ? interfaceText(context, "EveryAyah · Preview")
                            : 'EveryAyah',
                      ),
                      for (final favorite in [true, false])
                        for (final r in recordings.where(
                          (r) => favorites.contains(r.key) == favorite,
                        ))
                          ListTile(
                            selected: r.key == a.edition,
                            leading: IconButton(
                              tooltip: interfaceText(context, "Favorite"),
                              icon: Icon(
                                favorite ? Icons.star : Icons.star_border,
                              ),
                              onPressed: () => a.toggleItem('favorites', r.key),
                            ),
                            title: Text(r.label),
                            enabled:
                                !a.busy &&
                                OfflineQuranService.pin(r.key, v) != null,
                            onTap: () => a.chooseReciter(r.key),
                            trailing: IconButton(
                              tooltip: interfaceText(context, "Preview {v0}", [
                                r.label,
                              ]),
                              icon: Icon(
                                a.sample == r.key
                                    ? Icons.stop
                                    : Icons.play_circle_outline,
                              ),
                              onPressed:
                                  a.busy ||
                                      OfflineQuranService.pin(r.key, v) == null
                                  ? null
                                  : () => a.sample == r.key
                                        ? a.stop()
                                        : a.begin(
                                            v,
                                            onward: false,
                                            preview: r.key,
                                          ),
                            ),
                          ),
                    ],
                  ),
                  if (local)
                    section(
                      Icons.folder_outlined,
                      t('My recordings', 'የእኔ ቅጂዎች'),
                      [
                        ListTile(
                          leading: const Icon(Icons.audio_file_outlined),
                          title: Text(t('Play my recording', 'የእኔን ቅጂ አጫውት')),
                          subtitle: Text(
                            t(
                              'One private copy per surah, up to 32 MB. No verse tracking.',
                              'ለእያንዳንዱ ሱራ አንድ የግል ቅጂ፣ እስከ 32 ሜባ።',
                            ),
                          ),
                          onTap: picking || a.busy
                              ? null
                              : () => personalFile(v),
                          trailing: PopupMenuButton<bool>(
                            enabled: !picking && !a.busy,
                            onSelected: (remove) =>
                                personalFile(v, replace: true, remove: remove),
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: false,
                                child: Text(t('Choose file', 'ፋይል ይምረጡ')),
                              ),
                              PopupMenuItem(
                                value: true,
                                child: Text(
                                  t('Remove private copy', 'የግል ቅጂ አስወግድ'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  section(Icons.tune, t('Playback & timer', 'ማጫወቻ እና ሰዓት'), [
                    pick<double>('Speed', a.speed, {
                      for (final d in Listening.speeds) d: '$d×',
                    }, a.rate),
                    pick('Sleep timer', a.sleep, {
                      0: 'Off',
                      for (final m in [5, 10, 15, 30, 45, 60])
                        m: interfaceText(context, '{v0} min', [m]),
                    }, a.setTimer),
                    pick('Stop after', a.limit, {
                      StopAt.off: 'Off',
                      StopAt.page: 'Page',
                      StopAt.surah: 'Surah',
                      StopAt.juz: 'Juz',
                    }, (x) => a.limit = x),
                    SwitchListTile(
                      title: Text(interfaceText(context, "Follow pages")),
                      value: a.follow,
                      onChanged: (x) {
                        a.follow = x;
                        a.browsing = false;
                        a.prefs.setBool('listen.follow', x);
                        a.update();
                      },
                    ),
                    SwitchListTile(
                      title: Text(interfaceText(context, "Follow words")),
                      subtitle: Text(
                        interfaceText(
                          context,
                          "Alafasy · 128 kbps where timed",
                        ),
                      ),
                      value: a.words,
                      onChanged:
                          a.edition != OfflineQuranService.defaultReciterKey
                          ? null
                          : (x) {
                              a.words = x;
                              a.prefs.setBool('listen.words', x);
                              a.update();
                            },
                    ),
                    pick(
                      'Translation',
                      a.meaning,
                      {
                        for (final s in ['Off', 'English', 'Amharic']) s: s,
                      },
                      (x) {
                        a.meaning = x;
                        a.prefs.setString('listen.meaning', x);
                      },
                    ),
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, "English after Arabic"),
                      ),
                      subtitle: Text(
                        interfaceText(
                          context,
                          "Ibrahim Walk · Download separately for offline use",
                        ),
                      ),
                      value: a.english,
                      onChanged: (x) {
                        a.english = x;
                        a.prefs.setBool('listen.english', x);
                        a.update();
                      },
                    ),
                  ]),
                  section(Icons.repeat, t('Practice & review', 'ልምምድ እና ክለሳ'), [
                    pick(
                      a.end == null ? 'Repeat ayah' : 'Repeat range',
                      a.repeats,
                      {1: 'Once', 3: '3×', 5: '5×', 10: '10×', 0: '∞'},
                      (x) {
                        a.pass = 1;
                        a.repeats = x;
                      },
                    ),
                    pick('Practice pause', a.gap, {
                      0: 'Off',
                      for (final n in [2, 5, 10, 15, 30]) n: '$n s',
                    }, (x) => a.gap = x),
                    ListTile(
                      title: Text(
                        a.end == null
                            ? interfaceText(context, "Choose ayah range")
                            : '${reference(a.start!)} – ${reference(a.end!)}',
                      ),
                      onTap: () => range(v),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, "Hide ayah for recall"),
                      ),
                      value: a.hidden,
                      onChanged: (x) {
                        a.hidden = x;
                        a.hints = 0;
                        a.update();
                      },
                    ),
                    CheckboxListTile(
                      title: Text(
                        interfaceText(context, "Daily review · {v0}", [ref]),
                      ),
                      value: review.contains(ref),
                      onChanged: (on) {
                        if (!review.remove(ref)) review.add(ref);
                        schedule.schedule(ref, DateTime.now(), 0);
                        a.prefs.setStringList('review.queue', review);
                        a.update();
                      },
                    ),
                    playList(due, 'Review today'),
                    if (due.contains(ref))
                      TextButton(
                        onPressed: () async {
                          await schedule.schedule(ref, DateTime.now(), 1);
                          a.update();
                        },
                        child: Text(
                          interfaceText(context, "Reviewed · revisit tomorrow"),
                        ),
                      ),
                  ]),
                  section(Icons.queue_music, t('Playlists', 'የማጫወቻ ዝርዝሮች'), [
                    pick('Playlist', playlist, {
                      for (final name in ['Saved', ...a.list('names')])
                        name: name.length > 14
                            ? '${name.substring(0, 14)}…'
                            : name,
                    }, (name) => playlist = name),
                    TextButton(
                      onPressed: newList,
                      child: Text(interfaceText(context, "New playlist")),
                    ),
                    CheckboxListTile(
                      title: Text(
                        interfaceText(context, "Include {v0}", [ref]),
                      ),
                      value: entries.contains(ref),
                      onChanged: (_) => a.toggleItem(key, ref),
                    ),
                    playList(entries, 'Play in order'),
                    for (final r in entries)
                      if (readVerse(r) case final verse?)
                        ListTile(
                          title: Text(verseTitle(verse)),
                          onTap: () => a.begin(verse, onward: false),
                          trailing: IconButton(
                            tooltip: interfaceText(context, "Remove"),
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: () => a.toggleItem(key, r),
                          ),
                        ),
                  ]),
                  section(Icons.history, t('History & goals', 'ታሪክ እና ግቦች'), [
                    Text(
                      interfaceText(context, "Today · {v0}   /   {v1} min", [
                        clockText(a.seconds),
                        a.goal,
                      ]),
                    ),
                    LinearProgressIndicator(
                      value: (a.seconds / (60 * a.goal)).clamp(0, 1),
                    ),
                    Text(
                      interfaceText(context, "Total · {v0} min", [
                        (a.prefs.getInt("listen.total") ?? 0) ~/ 60,
                      ]),
                    ),
                    pick('Daily goal', a.goal, {
                      for (final n in Listening.goals) n: '$n min',
                    }, (x) => a.prefs.setInt('listen.goal', x)),
                    ListTile(
                      title: Text(reminderTime ?? 'Daily reminder'),
                      onTap: reminder,
                      trailing: reminderTime == null
                          ? const Icon(Icons.notifications_none)
                          : IconButton(
                              tooltip: interfaceText(context, "Turn off"),
                              onPressed: () => changeReminder(null),
                              icon: const Icon(
                                Icons.notifications_off_outlined,
                              ),
                            ),
                    ),
                    if (a.list('history').isNotEmpty)
                      TextButton(
                        onPressed: () {
                          a.prefs.remove('listen.history');
                          a.update();
                        },
                        child: Text(interfaceText(context, "Clear history")),
                      ),
                    for (final r in a.list('history'))
                      if (readVerse(r) case final verse?)
                        ListTile(
                          title: Text(verseTitle(verse)),
                          onTap: () => a.begin(verse, resume: verse == a.last),
                        ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
