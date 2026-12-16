import 'package:baraka30/services/interface_text.dart';
import '../services/seerah_prompts.dart';
import '../services/seerah_evidence.dart';
import '../services/seerah_context.dart';
import '../widgets/seerah_recording.dart';
import '../widgets/passage_view.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import '../widgets/seerah_landscape.dart';
import '../services/seerah_catalog.dart';
import '../services/seerah_series.dart';
import '../services/seerah_episodes.dart';
import '../services/seerah_pilots.dart';
import '../services/seerah_progress.dart';
import '../services/seerah_narratives.dart';
import '../services/seerah_summaries.dart';
import '../services/notification_service.dart';
import '../services/prayer_schedule.dart' show prayerKeys;
import 'journal_gate.dart';
import 'hadith_library.dart' show shareText;
import 'learning_tools.dart';
import '../appearance.dart';
import '../services/study_lessons.dart';
import '../services/reading_privacy.dart';
import '../services/app_language.dart';
import '../services/offline_books.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import 'study_screen.dart';

part 'seerah_hub.dart';
part 'seerah_series.dart';
part 'seerah_reader.dart';
part 'seerah_tools.dart';

Future<List<Chapter>> loadSeerah() async {
  final data = await OfflineBooks.load('assets/data/seerah.txt');
  return Chapter.parse(utf8.decode(Uint8List.sublistView(data)));
}

class Chapter {
  final String period, title, sources;
  final List<String> body;
  Chapter(this.period, this.title, this.sources, this.body);
  static List<Chapter> parse(String raw) {
    final blocks = raw.trim().replaceAll('\r', '').split('\n\n');
    return blocks.indexed.map((entry) {
      final (index, block) = entry;
      final lines = block.split('\n');
      final head = lines.first.split('|');
      if (head.length != 3 || lines.length < 3) throw const FormatException();
      final expanded = blocks.length == studies.length
          ? seerahPilots[index]
          : null;
      return Chapter(
        head[0],
        head[1],
        head[2],
        expanded ?? lines.skip(1).toList(),
      );
    }).toList();
  }
}

class _Starwork extends CustomPainter {
  const _Starwork();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0x35f9dfaa)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.translate(size.width - 26, 26);
    for (int k = 0; k < 3; k++) {
      final r = 46.0 + k * 38;
      for (int i = 0; i < 8; i++) {
        canvas.rotate(math.pi / 4);
        canvas.drawPath(
          Path()
            ..moveTo(0, -r)
            ..lineTo(.35 * r, -.35 * r)
            ..lineTo(0, 0)
            ..lineTo(-.35 * r, -.35 * r)
            ..close(),
          pen,
        );
      }
      canvas.drawCircle(Offset.zero, r, pen);
    }
  }

  @override
  bool shouldRepaint(_Starwork oldDelegate) => false;
}

class ReadingBanner extends StatelessWidget {
  final String title, eyebrow;
  final Widget? footer;
  const ReadingBanner(this.eyebrow, this.title, {this.footer, super.key});
  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: const LinearGradient(
        colors: [Color(0xff113649), Color(0xff075747)],
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
      ),
    ),
    child: CustomPaint(
      painter: const _Starwork(),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              eyebrow,
              style: const TextStyle(
                color: Color(0xffffdfa1),
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontFamily: 'Amiri',
                fontSize: 31,
                height: 1.28,
                color: Color(0xfffff7e6),
              ),
            ),
            if (footer != null) ...[const SizedBox(height: 18), footer!],
          ],
        ),
      ),
    ),
  );
}

class Seerah extends StatefulWidget {
  final Future<String> Function()? loadText;
  final bool resume;
  final int? initialChapter;
  const Seerah({
    super.key,
    this.loadText,
    this.resume = false,
    this.initialChapter,
  });
  @override
  State<Seerah> createState() => _SeerahState();
}

class _SeerahState extends State<Seerah> with WidgetsBindingObserver {
  late SharedPreferences prefs;
  late SeerahProgress progress;
  List<Chapter>? book;
  int? reading;
  int? episode;
  bool seriesBusy = false;
  int section = 0, language = 0, depth = 1, area = 0, era = 0, size = 20;
  bool failed = false, focus = false, restorePosition = false;
  String query = '';
  SeerahTopic? topic;
  int? practice;
  int? savedChapter;
  String? anchorDay;
  Timer? midnight;
  final search = TextEditingController();
  int get n => book!.length;
  int get last => (prefs.getInt('seerah.last') ?? 0).clamp(0, n - 1);
  int get today {
    if (anchorDay != studyDay(DateTime.now())) {
      anchorDay = studyDay(DateTime.now());
      final entry = prefs.getString('seerah.today')?.split('|');
      savedChapter = entry != null && entry.first == anchorDay
          ? int.tryParse(entry.last)
          : null;
      if (savedChapter == null || savedChapter! < 0 || savedChapter! >= n) {
        final read = list('read');
        savedChapter = read.contains('$last')
            ? List.generate(
                n,
                (i) => (last + 1 + i) % n,
              ).firstWhere((id) => !read.contains('$id'), orElse: () => last)
            : last;
      }
    }
    return savedChapter!;
  }

  String t(String en, String am) => words(context, en, am);
  String l(String en, String ar, String am) =>
      switch (AppStrings.of(context).language) {
        AppLanguage.arabic => ar,
        AppLanguage.amharic => am,
        _ => interfaceText(context, en),
      };
  String get status => l(
    'Study guide · Scholarly review pending',
    'دليل دراسي · قيد المراجعة العلمية',
    'የጥናት መመሪያ · የዑለማ ግምገማ ይጠበቃል',
  );
  String chapterTitle(int id) =>
      language == 0 ? book![id].title : studies[id][language];
  String topicName(SeerahTopic topic) =>
      [topic.name, topic.ar, topic.am][language];
  String period(int i) => language == 0
      ? book![i].period
      : topicName(seerahEras.firstWhere((e) => e.ids.contains(i)));
  List<String> paragraphs(int i, {int? lang, int? mode}) {
    final code = lang ?? language;
    if ((mode ?? depth) == 0) {
      return code == 0
          ? [shortStories[i]]
          : [studies[i][7 + code], studies[i][11 + code]];
    }
    if (code != 0) return seerahNarratives[i][code - 1];
    return book![i].body;
  }

  Set<String> list(String key) => progress.values(key);
  void redraw() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    scheduleDay();
    load();
  }

  void scheduleDay() {
    midnight?.cancel();
    final now = DateTime.now();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        redraw();
        scheduleDay();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      scheduleDay();
      redraw();
    }
  }

  Future<void> load() async {
    try {
      prefs = await SharedPreferences.getInstance();
      progress = SeerahProgress(prefs);
      final chapters = widget.loadText == null
          ? await loadSeerah()
          : Chapter.parse(await widget.loadText!());
      if (!mounted) return;
      if (chapters.isEmpty || chapters.length > studies.length) {
        throw const FormatException();
      }
      book = chapters;
      language =
          (prefs.getInt('seerah.language') ??
                  switch (AppStrings.of(context).language) {
                    AppLanguage.arabic => 1,
                    AppLanguage.amharic => 2,
                    _ => 0,
                  })
              .clamp(0, 2);
      size = (prefs.getInt('seerah.size') ?? 20).clamp(16, 32);
      depth = (prefs.getInt('seerah.depth') ?? 1).clamp(0, 2);
      if (widget.resume || widget.initialChapter != null) {
        reading = (widget.initialChapter ?? last).clamp(0, n - 1);
        restorePosition = widget.resume;
        prefs.setInt('seerah.last', reading!);
      }
      redraw();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void select(int index) {
    search.clear();
    setState(() {
      section = index;
      era = 0;
      query = '';
      topic = null;
    });
  }

  void pinDay(int id) {
    if (prefs
            .getString('seerah.today')
            ?.startsWith('${studyDay(DateTime.now())}|') ==
        true) {
      return;
    }
    anchorDay = studyDay(DateTime.now());
    savedChapter = id;
    prefs.setString('seerah.today', '$anchorDay|$id');
  }

  void open(
    int? id, {
    bool resume = false,
    int tab = 0,
    bool reviewOnly = false,
  }) {
    stop();
    if (id != null) {
      if (!reviewOnly) {
        prefs.setInt('seerah.last', id);
        pinDay(id);
      }
    }
    setState(() {
      episode = null;
      reading = id;
      if (id == null) focus = false;
      practice = reviewOnly ? id : null;
      area = tab;
      restorePosition = resume;
    });
  }

  Future<void> mark(int id, int act) async {
    if (act != 4) pinDay(id);
    await progress.mark(id, act);
    redraw();
  }

  Future<void> toggle(String key, String id) async {
    final values = list(key);
    final adding = values.add(id);
    if (!adding) values.remove(id);
    if (adding) readingFeedback(prefs);
    await prefs.setStringList('seerah.$key', values.toList());
    if (adding && key == 'lessons') {
      await mark(int.parse(id.split(':').first), 1);
    }
    redraw();
  }

  Future<void> finish(int id, {bool next = false}) async {
    pinDay(id);
    await progress.finish(id);
    if (!mounted || reading != id) return;
    if (next) {
      open(id + 1 < n ? id + 1 : null);
    } else {
      redraw();
    }
  }

  void scale(int by) {
    setState(() => size = (size + by).clamp(16, 32));
    prefs.setInt('seerah.size', size);
  }

  void choice(int v) {
    stop();
    prefs.setInt('seerah.language', v);
    setState(() {
      language = v;
      restorePosition = false;
    });
  }

  void mode(int v) {
    stop();
    prefs.setInt('seerah.depth', v);
    setState(() {
      depth = v;
      restorePosition = false;
    });
  }

  void tab(int v) {
    stop();
    setState(() {
      area = v;
      restorePosition = true;
    });
  }

  AudioPlayer? recording;
  bool deviceVoiceActive = false;
  int audioRequest = 0;
  Future<void> speak(int i, {bool voiceOnly = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    final request = ++audioRequest;
    await releaseAudio();
    bool active() => mounted && request == audioRequest && reading == i;
    if (!active()) return;
    try {
      final file = 'audio/seerah/${['en', 'ar', 'am'][language]}-${i + 1}.mp3';
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      if (!active()) return;
      if (!voiceOnly &&
          episode == null &&
          depth == 1 &&
          manifest.listAssets().contains('assets/$file')) {
        final player = recording = AudioPlayer();
        await player.play(AssetSource(file));
        return;
      }
    } catch (_) {
      if (!active()) return;
      await releaseAudio();
    }
    if (!active()) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(l('Device voice', 'صوت الجهاز', 'የመሣሪያ ድምፅ'))),
      );
    final text = [
      if (episode == null) ...[
        chapterTitle(i),
        ...paragraphs(i),
      ] else ...[
        episodeTitle(episode!),
        ...episodeText(episode!),
      ],
      if (episode == null && depth == 2) ...[
        studies[i][7 + language],
        studies[i][11 + language],
      ],
    ].join('\n\n');
    try {
      deviceVoiceActive = true;
      if (await studyChannel.invokeMethod<bool>('speak', {
            'text': text,
            'lang': ['en', 'ar', 'am'][language],
          }) ==
          true) {
        return;
      }
    } catch (_) {}
    if (!active()) return;
    deviceVoiceActive = false;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Install an offline voice for this language',
              'ለዚህ ቋንቋ የድምፅ ጥቅል ያውርዱ',
            ),
          ),
          action: SnackBarAction(
            label: t('Voices', 'ድምፆች'),
            onPressed: () async {
              try {
                if (await studyChannel.invokeMethod<bool>('voices') == true) {
                  return;
                }
              } catch (_) {}
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      interfaceText(
                        context,
                        "Open Android settings and choose an offline text-to-speech voice.",
                      ),
                    ),
                  ),
                );
              }
            },
          ),
        ),
      );
  }

  Future<void> stop() async {
    audioRequest++;
    await releaseAudio();
  }

  Future<void> releaseAudio() async {
    final player = recording;
    recording = null;
    if (player != null) await player.dispose();
    if (!deviceVoiceActive) return;
    deviceVoiceActive = false;
    try {
      await studyChannel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    midnight?.cancel();
    search.dispose();
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: failed
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t(
                        'Could not open the Seerah library.',
                        'የሲራ መጽሐፍትን መክፈት አልተቻለም።',
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => failed = false);
                        load();
                      },
                      child: Text(t('Retry', 'ደግመህ ሞክር')),
                    ),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final paper = dark || readerPaper.value != 0
        ? paperColor(context)
        : const Color(0xfffffcf5);
    final surface = reading != null
        ? paper
        : dark
        ? theme.scaffoldBackgroundColor
        : const Color(0xfffaf9f3);
    final scheme = theme.colorScheme.copyWith(
      primary: dark ? const Color(0xff9bdfc6) : const Color(0xff075747),
      onPrimary: dark ? const Color(0xff00382d) : Colors.white,
      primaryContainer: dark
          ? const Color(0xff21483e)
          : const Color(0xffdcefe6),
      onPrimaryContainer: dark
          ? const Color(0xffc5fbea)
          : const Color(0xff0e4839),
      secondaryContainer: dark
          ? const Color(0xff25483e)
          : const Color(0xffdfefe8),
      onSecondaryContainer: dark
          ? const Color(0xffd0fff1)
          : const Color(0xff0c493c),
    );
    return Theme(
      data: theme.copyWith(
        colorScheme: scheme,
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: surface,
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: theme.navigationBarTheme.copyWith(
          indicatorColor: scheme.primaryContainer,
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
            ),
          ),
          labelTextStyle: WidgetStateProperty.resolveWith(
            (states) => TextStyle(
              color: states.contains(WidgetState.selected)
                  ? scheme.primary
                  : scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w600
                  : FontWeight.w400,
            ),
          ),
        ),
        listTileTheme: theme.listTileTheme.copyWith(iconColor: scheme.primary),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
        ),
      ),
      child: Builder(
        builder: (ctx) {
          final i = reading;
          return PopScope(
            canPop: i == null,
            onPopInvokedWithResult: (popped, _) {
              if (!popped && i != null) open(null);
            },
            child: Scaffold(
              backgroundColor: surface,
              appBar: i == null
                  ? AppBar(
                      title: Text(t('Seerah', 'ሲራ')),
                      actions: [
                        IconButton(
                          tooltip: l(
                            'Reading language',
                            'لغة القراءة',
                            'የንባብ ቋንቋ',
                          ),
                          onPressed: languageSheet,
                          icon: const Icon(Icons.translate),
                        ),
                        IconButton(
                          tooltip: l(
                            'About the sources',
                            'حول المصادر',
                            'ስለ ምንጮች',
                          ),
                          onPressed: sourceInfo,
                          icon: const Icon(Icons.info_outline),
                        ),
                      ],
                    )
                  : readerBar(i),
              bottomNavigationBar: i == null ? navigation(ctx) : null,
              body: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child: i == null ? hub(ctx) : reader(ctx, i),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
