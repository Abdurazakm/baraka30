import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:baraka30/services/content_store.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/offline_quran_service.dart';
import '../services/practice_schedule.dart';
import '../services/translation_review.dart';
import '../widgets/word_follower.dart';
import 'azkar_screen.dart' show words, dayKey;
import 'passage_screen.dart';
import 'study_screen.dart';

class LessonWords {
  LessonWords(this.reference, this.transliteration, this.glosses);
  final String reference, transliteration;
  final List<(String, String)> glosses;
  static int day(DateTime now) => DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(2026)).inDays;
  static Future<LessonWords> load(String? reference, DateTime date) async {
    final lines = const LineSplitter().convert(
      await ContentStore.text('assets/data/word_study.txt'),
    );
    final line = reference == null
        ? lines[day(date) % lines.length]
        : lines.firstWhere((r) => r.startsWith('$reference\t'));
    final cut = line.indexOf('\t');
    final row = jsonDecode(line.substring(cut + 1)) as List;
    return LessonWords(line.substring(0, cut), row[0] as String, [
      for (final pair in row[1] as List) (pair[0] as String, pair[1] as String),
    ]);
  }
}

class WordStudy extends StatefulWidget {
  const WordStudy({super.key, this.reference});
  final String? reference;
  @override
  State<WordStudy> createState() => _WordStudyState();
}

class _WordStudyState extends State<WordStudy> with WidgetsBindingObserver {
  final date = DateTime.now();
  late Future<LessonWords> data = LessonWords.load(widget.reference, date);
  final service = OfflineQuranService();
  AudioPlayer? player;
  Timer? stopAt;
  WordTimes? timing;
  bool busy = false, playing = false, hidden = false;
  int? selected;
  int request = 0;
  String t(String a, String b) => words(context, a, b);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    request++;
    stopAt?.cancel();
    player?.dispose();
    service.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) stop();
  }

  void stop() {
    request++;
    stopAt?.cancel();
    player?.pause();
    if (mounted) {
      setState(() {
        busy = false;
        playing = false;
      });
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> play(LessonWords row, int? index) async {
    if (busy) return;
    if (playing && index == null) {
      stop();
      return;
    }
    final token = ++request;
    stopAt?.cancel();
    setState(() => busy = true);
    try {
      final id = row.reference.split(':').map(int.parse).toList();
      if (player == null) {
        final bytes = await service.playbackAudio(
          OfflineQuranService.defaultReciterKey,
          id.first,
          id.last,
        );
        if (!mounted || token != request) return;
        final p = AudioPlayer();
        player = p;
        p.onPlayerComplete.listen((_) {
          if (mounted) setState(() => playing = false);
        });
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setSource(BytesSource(bytes, mimeType: 'audio/mpeg'));
        if (!mounted || token != request) return;
        final candidate = await WordTimes.load(row.reference, p);
        // Never assign offsets across different tokenizations.
        if (candidate != null &&
            candidate.tokens.length == row.glosses.length &&
            List.generate(
              candidate.tokens.length,
              (i) =>
                  searchForm(candidate.tokens[i]) ==
                  searchForm(row.glosses[i].$1),
            ).every((v) => v)) {
          timing = candidate;
        }
      }
      if (!mounted || token != request) return;
      final p = player!;
      final segment = timing;
      if (index != null && segment == null) {
        notice(
          t(
            'No matching word timing. Listen to the whole verse instead.',
            'የቃል ጊዜ አይገኝም። ሙሉ አንቀጹን ያዳምጡ።',
          ),
        );
        await p.pause();
        playing = false;
        return;
      }
      await p.pause();
      final from = index == null ? 0 : segment!.times[index * 2];
      await p.seek(Duration(milliseconds: from));
      if (!mounted || token != request) return;
      await p.resume();
      if (!mounted || token != request) {
        await p.pause();
        return;
      }
      playing = true;
      if (index != null) {
        stopAt = Timer(
          Duration(milliseconds: segment!.times[index * 2 + 1] - from),
          stop,
        );
      }
    } catch (_) {
      if (!mounted || token != request) return;
      player?.dispose();
      player = null;
      playing = false;
      notice(
        t(
          'Audio unavailable. Check your downloads or connection.',
          'ድምጽ አይገኝም። የበይነመረብ ግንኙነት ያረጋግጡ።',
        ),
      );
    } finally {
      if (mounted && token == request) setState(() => busy = false);
    }
  }

  Future<void> review(String ref) async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final schedule = PracticeSchedule(prefs);
    final days = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(t('Schedule practice', 'የልምምድ ቀን ይምረጡ')),
              subtitle: Text(ref),
            ),
            for (final n in [1, 3, 7])
              ListTile(
                leading: const Icon(Icons.event_available_outlined),
                title: Text(
                  dayKey(DateTime(date.year, date.month, date.day + n)),
                ),
                onTap: () => Navigator.pop(ctx, n),
              ),
          ],
        ),
      ),
    );
    if (days == null || !mounted) return;
    final queue = {...?prefs.getStringList('review.queue'), ref};
    final ok =
        await prefs.setStringList('review.queue', queue.toList()) &&
        await schedule.schedule(ref, date, days);
    if (mounted) {
      notice(
        ok
            ? t(
                interfaceText(context, "Practice saved · {v0}", [
                  schedule.due(ref)!,
                ]),
                'ልምምድ ተቀምጧል',
              )
            : t('Could not save', 'ማስቀመጥ አልተቻለም'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final daily = widget.reference == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          daily ? t('Daily lesson', 'ዕለታዊ ትምህርት') : t('Word by word', 'ቃል በቃል'),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<LessonWords>(
          future: data,
          builder: (ctx, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(t('Lesson unavailable', 'ትምህርቱ አይገኝም')),
                    TextButton(
                      onPressed: () => setState(
                        () => data = LessonWords.load(widget.reference, date),
                      ),
                      child: Text(t('Retry', 'ደግመው ይሞክሩ')),
                    ),
                  ],
                ),
              );
            }
            final row = snapshot.data;
            if (row == null) {
              return const Center(child: CircularProgressIndicator());
            }
            final ref = row.reference;
            final id = ref.split(':').map(int.parse).toList();
            final chosen =
                selected ??
                (daily ? LessonWords.day(date) % row.glosses.length : 0);
            final word = row.glosses[chosen];
            final language = t('en', 'am') == 'am'
                ? QuranLanguage.amharic
                : QuranLanguage.english;
            final meaning = bundledMeaning(language, id.first, id.last);
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xff122648), Color(0xff096761)],
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        interfaceText(context, "Quran {v0}   ·   {v1} / {v2}", [
                          ref,
                          chosen + 1,
                          row.glosses.length,
                        ]),
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        word.$1,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 44,
                          color: Color(0xffffda93),
                        ),
                      ),
                      Text(
                        hidden ? '•••' : word.$2,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 21,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        children: [
                          IconButton(
                            color: Colors.white,
                            tooltip: t('Previous word', 'ያለፈው ቃል'),
                            onPressed: () => setState(
                              () =>
                                  selected = (chosen - 1) % row.glosses.length,
                            ),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          IconButton(
                            color: Colors.white,
                            tooltip: t('Pronunciation', 'አነባበብ'),
                            onPressed: busy ? null : () => play(row, chosen),
                            icon: const Icon(Icons.volume_up_outlined),
                          ),
                          IconButton(
                            color: Colors.white,
                            tooltip: t('Next word', 'ቀጣይ ቃል'),
                            onPressed: () => setState(
                              () =>
                                  selected = (chosen + 1) % row.glosses.length,
                            ),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: Text(t('Hide English meanings', 'የእንግሊዝኛ ትርጉም ደብቅ')),
                  value: hidden,
                  onChanged: (v) => setState(() => hidden = v),
                ),
                if (busy) const LinearProgressIndicator(),
                FilledButton.tonalIcon(
                  onPressed: busy ? null : () => play(row, null),
                  icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                  label: Text(
                    playing
                        ? t('Stop', 'አቁም')
                        : t('Listen to verse', 'አንቀጹን አዳምጥ'),
                  ),
                ),
                const SizedBox(height: 12),
                if (!hidden) ...[
                  Text(
                    row.transliteration,
                    textDirection: TextDirection.ltr,
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  if (meaning != null)
                    Text(meaning, style: theme.textTheme.bodyLarge),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  textDirection: TextDirection.rtl,
                  children: [
                    for (final (i, pair) in row.glosses.indexed)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(
                          pair.$1,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            fontSize: 22,
                            fontFamily: 'Amiri',
                          ),
                        ),
                        selected: i == chosen,
                        onSelected: (_) => setState(() => selected = i),
                      ),
                  ],
                ),
                const Divider(height: 32),
                ListTile(
                  leading: const Icon(Icons.auto_stories_outlined),
                  title: Text(t('Deep Tafsir', 'ዝርዝር ተፍሲር')),
                  onTap: () async {
                    stop();
                    final prefs = await SharedPreferences.getInstance();
                    if (!context.mounted) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PassageScreen(
                          surah: id.first,
                          ayah: id.last,
                          prefs: prefs,
                          language: language,
                          tafsir: true,
                        ),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.psychology_outlined),
                  title: Text(t('Practice from memory', 'በቃል ይለማመዱ')),
                  onTap: () {
                    stop();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => StudyScreen(initialReference: ref),
                      ),
                    );
                  },
                ),
                OutlinedButton.icon(
                  onPressed: () => review(ref),
                  icon: const Icon(Icons.event_outlined),
                  label: Text(t('Schedule practice', 'ልምምድ መርሐ ግብር')),
                ),
                const SizedBox(height: 12),
                Text(
                  interfaceText(
                    context,
                    "Study preview · SadaqaWorks word glosses and verse transliteration. Independent review pending. Audio may download from EveryAyah.",
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color.onSurfaceVariant,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
