import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quran_finder.dart';
import '../tafsir/controller.dart';
import '../tafsir/repository.dart';
import '../tafsir/study_body.dart';
import 'azkar_screen.dart' show words;
import 'passage_screen.dart';
import 'quran_search.dart';

class StudyTafsir extends StatefulWidget {
  const StudyTafsir({
    super.key,
    required this.ref,
    required this.text,
    required this.prefs,
    this.repositoryFactory,
  });
  final StudyRef ref;
  final StudyText text;
  final SharedPreferences prefs;
  final TafsirRepository Function()? repositoryFactory;
  @override
  State<StudyTafsir> createState() => _StudyTafsirState();
}

class _StudyTafsirState extends State<StudyTafsir> {
  late final ref = widget.ref;
  late final preference = 'study.tafsir.${address(ref)}';
  late final study = StudyController(
    widget.repositoryFactory?.call() ?? TafsirRepository(),
    (surah: ref.$1, verse: ref.$2),
    widget.prefs.getString('$preference.language') ?? widget.text.language.name,
  );
  @override
  void initState() {
    super.initState();
    study.addListener(changed);
    study.load(scholar: widget.prefs.getString(preference));
  }

  void changed() {
    if (!mounted) return;
    if (!study.loading && study.works.contains(study.work)) {
      if (widget.prefs.getString(preference) != study.work) {
        widget.prefs.setString(preference, study.work);
      }
      if (widget.prefs.getString('$preference.language') != study.preferred) {
        widget.prefs.setString('$preference.language', study.preferred);
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    study.removeListener(changed);
    study.dispose();
    super.dispose();
  }

  Future<void> full(int chapter, int verse) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => PassageScreen(
        surah: chapter,
        ayah: verse,
        tafsir: true,
        prefs: widget.prefs,
        language: widget.text.language == QuranLanguage.amharic
            ? QuranLanguage.amharic
            : QuranLanguage.english,
        initialWork: study.work,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final size = (widget.prefs.getInt('study.meaningSize') ?? 18)
        .clamp(15, 30)
        .toDouble();
    return Scaffold(
      appBar: AppBar(
        title: Text('${words(context, "Tafsir", "ተፍሲር")} · ${address(ref)}'),
        actions: [
          IconButton(
            tooltip: words(context, 'More study tools', 'ተጨማሪ የጥናት መሣሪያዎች'),
            onPressed: () => full(ref.$1, ref.$2),
            icon: const Icon(Icons.open_in_full_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                SelectableText(
                  arabicVerse(ref),
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontFamily: 'Uthmanic',
                    fontSize: (widget.prefs.getInt('study.size') ?? 28)
                        .toDouble(),
                    height: 1.85,
                  ),
                ),
                if (widget.text.meaning(ref) case final value?)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SelectableText(
                      value,
                      textDirection: rtlMeaning(widget.text.language)
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: TextStyle(fontSize: size, height: 1.6),
                    ),
                  ),
                const Divider(height: 30),
                ...studyBody(
                  context,
                  study,
                  false,
                  size,
                  (v) => full(v.surah, v.verse),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
