import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../screens/hadith_reader.dart';
import '../../screens/passage_screen.dart';
import '../../services/offline_quran_service.dart';
import '../../services/translation_review.dart';
import 'data/library.dart';
import 'feeling_data.dart';
import 'reading_type.dart';

/// Editorial associations. Numbers identify rows of the installed edition,
/// which is numbered differently from other editions of the same collection.
typedef ComfortTopic = ({int surah, int verse, int report});
const reports = <int, String>{
  43: 'Keeping good deeds manageable',
  247: 'Preparing for sleep',
  1097: 'Gratitude in worship',
  1132: 'Asking for guidance in a decision',
  1261: 'Grief and tears',
  1419: 'The gift of patience',
  5428: 'Hardship, illness and sorrow',
  5882: 'Self-control in anger',
  7122: 'Allah’s mercy',
  7123: 'Remembering Allah',
};

ComfortTopic topicOf(Feeling f) => switch (f) {
  Feeling.grateful ||
  Feeling.happy ||
  Feeling.loved => (surah: 14, verse: 7, report: 1097),
  Feeling.calm || Feeling.peaceful => (surah: 13, verse: 28, report: 7123),
  Feeling.angry || Feeling.frustrated => (surah: 3, verse: 134, report: 5882),
  Feeling.disappointed ||
  Feeling.sad ||
  Feeling.heartbroken => (surah: 2, verse: 153, report: 1261),
  Feeling.grieving => (surah: 2, verse: 156, report: 1261),
  Feeling.regretful ||
  Feeling.guilty ||
  Feeling.hopeful => (surah: 39, verse: 53, report: 7122),
  Feeling.lonely || Feeling.emotional => (surah: 2, verse: 186, report: 7123),
  Feeling.unwell => (surah: 21, verse: 83, report: 5428),
  Feeling.confused => (surah: 3, verse: 159, report: 1132),
  Feeling.tired || Feeling.restless => (surah: 13, verse: 28, report: 247),
  Feeling.worried ||
  Feeling.afraid ||
  Feeling.nervous => (surah: 2, verse: 153, report: 1419),
  Feeling.stressed ||
  Feeling.overwhelmed => (surah: 94, verse: 5, report: 5428),
  Feeling.distracted => (surah: 33, verse: 41, report: 43),
  Feeling.embarrassed => (surah: 2, verse: 186, report: 7122),
};

class ComfortReadings extends StatefulWidget {
  const ComfortReadings({
    super.key,
    this.feeling,
    required this.categories,
    required this.open,
  });
  final Feeling? feeling;
  final List<AdhkarCategory> categories;
  final OpenReading open;

  @override
  State<ComfortReadings> createState() => _ComfortState();
}

class _ComfortState extends State<ComfortReadings> {
  static const savedKey = 'comfort.readings';
  SharedPreferences? prefs;
  final saved = <String>{};
  bool busy = false;
  AudioPlayer? player;
  StreamSubscription<void>? end;
  OfflineQuranService? files;
  int request = 0;
  String? listening, notice;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() {
          prefs = p;
          saved.addAll(p.getStringList(savedKey) ?? []);
        });
      }
    });
  }

  Future<void> toggle(String key) async {
    if (prefs == null || busy) return;
    setState(() => busy = true);
    final next = {...saved};
    if (!next.add(key)) next.remove(key);
    try {
      if (!await prefs!.setStringList(savedKey, next.toList())) {
        throw StateError('Save failed');
      }
      if (mounted) {
        setState(() {
          saved
            ..clear()
            ..addAll(next);
          notice = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => notice = 'Could not update saved readings.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stop() async {
    request++;
    if (listening != null && mounted) setState(() => listening = null);
    await player?.stop();
  }

  Future<void> listen(int s, int v) async {
    final key = '$s:$v';
    final previous = listening;
    await stop();
    if (!mounted || previous == key) return;
    final token = ++request;
    setState(() {
      listening = key;
      notice = null;
    });
    try {
      final service = files ??= OfflineQuranService();
      final bytes = await service.playbackAudio(
        OfflineQuranService.defaultReciterKey,
        s,
        v,
      );
      if (!mounted || token != request) return;
      final p = player ??= AudioPlayer();
      end ??= p.onPlayerComplete.listen((_) {
        if (mounted) setState(() => listening = null);
      });
      await p.play(BytesSource(bytes, mimeType: 'audio/mpeg'));
    } catch (_) {
      if (mounted && token == request) {
        setState(() {
          listening = null;
          notice =
              'Recitation unavailable. Check your connection or saved recordings.';
        });
      }
    }
  }

  @override
  void dispose() {
    request++;
    end?.cancel();
    player?.dispose();
    files?.close();
    super.dispose();
  }

  Widget bookmark(String id) => IconButton(
    tooltip: saved.contains(id)
        ? interfaceText(context, "Remove from saved readings")
        : interfaceText(context, "Save reading"),
    icon: Icon(saved.contains(id) ? Icons.bookmark : Icons.bookmark_border),
    onPressed: busy || prefs == null ? null : () => toggle(id),
  );

  Widget verseCard(int s, int v) {
    final theme = Theme.of(context);
    final lang = prefs?.getString('app_language_code') == 'am'
        ? QuranLanguage.amharic
        : QuranLanguage.english;
    final meaning = bundledMeaning(lang, s, v);
    String? arabic;
    if (meaning != null) {
      try {
        arabic = Quran.getVerse(surahNumber: s, verseNumber: v).text;
      } catch (_) {
        // Leave the link available during library initialization.
      }
    }
    void study(bool tafsir) {
      stop();
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PassageScreen(
            surah: s,
            ayah: v,
            prefs: prefs!,
            language: lang,
            tafsir: tafsir,
            initialWork: tafsir ? 'Ibn Kathir' : null,
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    interfaceText(context, "Quran · {v0}:{v1}", [s, v]),
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                bookmark('q:$s:$v'),
              ],
            ),
            if (arabic != null && prefs != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  arabic,
                  textDirection: TextDirection.rtl,
                  style: AdhkarType(prefs!).arabic(context),
                ),
              ),
            if (meaning != null)
              Text(
                meaning,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
              ),
            Wrap(
              spacing: 6,
              children: [
                TextButton(
                  onPressed: prefs == null ? null : () => study(false),
                  child: Text(interfaceText(context, "Read verse")),
                ),
                TextButton(
                  onPressed: prefs == null ? null : () => study(true),
                  child: Text(interfaceText(context, "Ibn Kathir")),
                ),
                TextButton.icon(
                  onPressed: () => listen(s, v),
                  icon: Icon(
                    listening == '$s:$v' ? Icons.stop : Icons.play_arrow,
                  ),
                  label: Text(
                    listening == '$s:$v'
                        ? interfaceText(context, "Stop")
                        : interfaceText(context, "Listen · Alafasy"),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selection = widget.feeling;
    final choices = selection == null ? Feeling.values : [selection];
    final seen = <String>{};
    bool include(String id) =>
        seen.add(id) && (selection != null || saved.contains(id));
    final topics = choices.map(topicOf).toList();
    final cards = <Widget>[
      for (final f in choices)
        for (final link in f.suggestions(widget.categories))
          if (include('a:${link.entry.id}'))
            Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                title: Text(
                  selection == null ? link.entry.title : link.label,
                  style: theme.textTheme.titleMedium,
                ),
                subtitle: Text(link.entry.reference),
                trailing: bookmark('a:${link.entry.id}'),
                onTap: () {
                  stop();
                  widget.open(link.chapter, link.entry);
                },
              ),
            ),
      for (final t in topics)
        if (include('q:${t.surah}:${t.verse}')) verseCard(t.surah, t.verse),
      for (final t in topics)
        if (include('h:${t.report}'))
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              title: Text(
                reports[t.report]!,
                style: theme.textTheme.titleMedium,
              ),
              subtitle: Text(
                interfaceText(context, "Sahih al-Bukhari · App edition #{v0}", [
                  t.report,
                ]),
              ),
              trailing: bookmark('h:${t.report}'),
              onTap: prefs == null
                  ? null
                  : () {
                      stop();
                      openHadithByReference(context, prefs!, '0:${t.report}');
                    },
            ),
          ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null) Text(notice!, semanticsLabel: notice),
        if (selection != null)
          Text(
            interfaceText(context, "Readings for reflection"),
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        if (cards.isEmpty && prefs != null)
          Text(
            interfaceText(
              context,
              "Tap the bookmark beside a reading to keep it here. Only the reading is saved.",
            ),
          ),
        ...cards,
      ],
    );
  }
}
