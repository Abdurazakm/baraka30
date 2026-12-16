import 'package:baraka30/services/interface_text.dart';
import '../tafsir/annotated_meaning.dart';
import '../tafsir/study_tools.dart';
import '../tafsir/models.dart';
import '../tafsir/library.dart';
import '../widgets/reader_overlay.dart';
import 'verse_note.dart';
import 'package:flutter/material.dart';
import '../features/adhkar/reader_focus.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/translation_review.dart';
import '../tafsir/controller.dart';
import '../tafsir/repository.dart';
import '../tafsir/study_body.dart';
import 'azkar_screen.dart';

class PassageScreen extends StatefulWidget {
  final int surah, ayah;
  final bool tafsir;
  final String? initialWork, initialEdition;
  final TafsirRepository Function()? repositoryFactory;
  final SharedPreferences prefs;
  final QuranLanguage language;
  const PassageScreen({
    super.key,
    required this.surah,
    required this.ayah,
    required this.prefs,
    required this.language,
    this.tafsir = false,
    this.initialWork,
    this.initialEdition,
    this.repositoryFactory,
  });
  @override
  State<PassageScreen> createState() => _PassageState();
}

class _PassageState extends State<PassageScreen>
    with ReaderFocus<PassageScreen> {
  late int chapter = widget.surah, verse = widget.ayah;
  late bool tafsir = widget.tafsir;
  late QuranLanguage language = widget.language;
  late int size = (widget.prefs.getInt('passage.font') ?? 19).clamp(16, 32);
  String get ref => '$chapter:$verse';
  String get code => language == QuranLanguage.amharic ? 'am' : 'en';
  bool references = false;
  late final study = StudyController(
    widget.repositoryFactory?.call() ?? TafsirRepository(),
    (surah: chapter, verse: verse),
    code == 'en' ? 'english' : 'amharic',
    initialEdition: widget.initialEdition,
  );
  void refresh() {
    if (!mounted) return;
    if (!study.loading &&
        study.works.contains(study.work) &&
        study.ayah == (surah: chapter, verse: verse) &&
        widget.prefs.getString('study.tafsir.$ref') != study.work) {
      widget.prefs.setString('study.tafsir.$ref', study.work);
    }
    setState(() {});
  }

  void showStudy(bool related) {
    setState(() {
      tafsir = true;
      references = related;
    });
    if (!study.loading &&
        (study.catalog.isEmpty ||
            study.ayah != (surah: chapter, verse: verse))) {
      study.load(target: (surah: chapter, verse: verse));
    }
    if (related) study.references();
  }

  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    study.addListener(refresh);
    if (tafsir) {
      study.load(
        scholar:
            widget.initialWork ?? widget.prefs.getString('study.tafsir.$ref'),
      );
    }
    widget.prefs.setString('reader.studied', ref);
  }

  @override
  void dispose() {
    study.dispose();
    scroll.dispose();
    super.dispose();
  }

  void move(int delta) {
    final range = tafsir && !references ? study.selected?.range : null;
    var target = range == null
        ? verse
        : delta < 0
        ? range.$1
        : range.$2;
    target += delta;
    if (target < 1) {
      if (chapter == 1) return;
      chapter--;
      target = Quran.getSurah(chapter).verseCount;
    } else if (target > Quran.getSurah(chapter).verseCount) {
      if (chapter == 114) return;
      chapter++;
      target = 1;
    }
    setState(() => verse = target);
    widget.prefs.setString('reader.studied', ref);
    if (tafsir || study.loading) {
      study.load(target: (surah: chapter, verse: verse));
    }
    if (references && tafsir) study.loadMuslim();
    scroll.jumpTo(0);
  }

  Future<void> tool(String name) async {
    final key = (surah: chapter, verse: verse);
    final reading = study.selected;
    if (name == 'words') {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WordStudy(repository: study.repository, ayah: key),
        ),
      );
    } else if (name == 'compare' && reading != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => StudyComparison(
            reading: reading,
            repository: study.repository,
            ayah: key,
            catalog: study.catalog,
            size: size.toDouble(),
          ),
        ),
      );
    } else if (name == 'library' && reading != null) {
      final result = await Navigator.push<Ayah>(
        context,
        MaterialPageRoute(
          builder: (_) => StudyLibrary(
            repository: study.repository,
            edition: reading.edition,
            ayah: key,
          ),
        ),
      );
      if (!mounted) return;
      if (result != null) {
        setState(() {
          chapter = result.surah;
          verse = result.verse;
          references = false;
        });
        widget.prefs.setString('reader.studied', ref);
        scroll.jumpTo(0);
      }
      study.choose(reading);
      study.load(target: result ?? key);
    } else if (study.works.contains(name)) {
      setState(() {
        references = false;
        tafsir = true;
      });
      study.load(scholar: name, target: key);
      scroll.jumpTo(0);
    }
  }

  void resize(int change) {
    setState(() => size = (size + change).clamp(16, 32));
    widget.prefs.setInt('passage.font', size);
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);

    final languageName = code == 'en' ? 'English' : 'አማርኛ';
    final theme = Theme.of(context);
    final range = tafsir && !references ? study.selected?.range : null;
    final canBack = chapter > 1 || (range?.$1 ?? verse) > 1;
    final canNext =
        chapter < 114 ||
        (range?.$2 ?? verse) < Quran.getSurah(chapter).verseCount;
    final body = TextStyle(height: 1.65, fontSize: size.toDouble());
    final paper = Paper.automatic(context);
    final extra = {
      'words': t('Word study', 'የቃላት ጥናት'),
      if (tafsir && study.selected != null) ...{
        if (study.catalog.length > 1)
          'compare': t('Compare Tafsir', 'ተፍሲር አወዳድር'),
        'library': t('Downloads & search', 'ማውረድና ፍለጋ'),
        if (study.works.contains('Al-Wahidi · Asbab al-Nuzul'))
          'Al-Wahidi · Asbab al-Nuzul': t(
            'Revelation context · Al-Wahidi',
            'የወረደበት ምክንያት',
          ),
        if (study.works.contains('Al-Qurtubi'))
          'Al-Qurtubi': t('Fiqh · Al-Qurtubi', 'ፊቅህ · አልቁርጡቢ'),
        if (study.works.contains("I‘rab al-Muyassar · Grammar"))
          "I‘rab al-Muyassar · Grammar": t('Arabic grammar', 'የአረብኛ ሰዋስው'),
      },
    };
    return Scaffold(
      backgroundColor: paper.background,
      appBar: AppBar(
        backgroundColor: paper.background,
        systemOverlayStyle: paper.system,
        titleSpacing: 4,
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(ref)),
        actions: [
          IconButton(
            tooltip: t('Personal note', 'የግል ማስታወሻ'),
            icon: Icon(
              widget.prefs.containsKey('note.$ref')
                  ? Icons.sticky_note_2
                  : Icons.edit_note,
            ),
            onPressed: () async {
              if (await editVerseNote(context, widget.prefs, ref) && mounted) {
                setState(() {});
              }
            },
          ),
          IconButton(
            tooltip: t('Smaller text', 'ጽሑፍ አሳንስ'),
            onPressed: size <= 16 ? null : () => resize(-2),
            icon: const Icon(Icons.text_decrease),
          ),
          IconButton(
            tooltip: t('Larger text', 'ጽሑፍ አጉላ'),
            onPressed: size >= 32 ? null : () => resize(2),
            icon: const Icon(Icons.text_increase),
          ),
          PopupMenuButton<String>(
            tooltip: t('Study tools', 'የጥናት መሣሪያዎች'),
            onSelected: tool,
            itemBuilder: (_) => [
              for (final e in extra.entries)
                PopupMenuItem(value: e.key, child: Text(e.value)),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          controller: scroll,
          padding: EdgeInsets.symmetric(
            horizontal: ((MediaQuery.sizeOf(context).width - 680) / 2).clamp(
              20,
              double.infinity,
            ),
            vertical: 12,
          ),
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(t('Meaning', 'ትርጉም')),
                  selected: !tafsir,
                  onSelected: (_) => setState(() => tafsir = false),
                ),
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(t('Tafsir', 'ተፍሲር')),
                  selected: tafsir && !references,
                  onSelected: (_) => showStudy(false),
                ),
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(t('Verses & Hadith', 'አንቀጾችና ሐዲስ')),
                  selected: tafsir && references,
                  onSelected: (_) => showStudy(true),
                ),
              ],
            ),
            if (!tafsir)
              DropdownButton<QuranLanguage>(
                isExpanded: true,
                value: language,
                items: [
                  DropdownMenuItem(
                    value: QuranLanguage.english,
                    child: Text(interfaceText(context, "English")),
                  ),
                  DropdownMenuItem(
                    value: QuranLanguage.amharic,
                    child: Text('አማርኛ'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => language = v);
                },
              ),
            LayoutBuilder(
              builder: (context, box) {
                final arabic = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 14),
                    Text(
                      surahTitle(context, Quran.getSurah(chapter)),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                        letterSpacing: .4,
                      ),
                    ),
                    SelectableText(
                      Quran.getVerse(
                        surahNumber: chapter,
                        verseNumber: verse,
                      ).text,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Uthmanic',
                        fontSize: size + 9.0,
                        height: 1.8,
                      ),
                    ),
                  ],
                );
                final commentary = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (tafsir)
                      ...studyBody(
                        context,
                        study,
                        references,
                        size.toDouble(),
                        (target) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PassageScreen(
                                surah: target.surah,
                                ayah: target.verse,
                                prefs: widget.prefs,
                                language: language,
                                tafsir: true,
                              ),
                            ),
                          );
                        },
                      )
                    else ...[
                      Text(
                        interfaceText(context, "{v0} · quran_flutter 1.0.3", [
                          languageName,
                        ]),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        t(
                          'Preview · Translator attribution pending review',
                          'የሙከራ ስሪት · የተርጓሚው ስም በማጣራት ላይ ነው',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      SelectableText(
                        bundledMeaning(language, chapter, verse) ??
                            t('Meaning unavailable', 'ትርጉም አይገኝም'),
                        style: body,
                      ),
                      AnnotatedMeaning(
                        key: ValueKey((ref, code)),
                        repository: study.repository,
                        ayah: (surah: chapter, verse: verse),
                        amharic: code == 'am',
                        style: body,
                      ),
                    ],
                  ],
                );
                if (box.maxWidth >= 740 &&
                    MediaQuery.textScalerOf(context).scale(16) < 24) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 6, child: commentary),
                      const SizedBox(width: 24),
                      Expanded(flex: 5, child: arabic),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [arabic, const Divider(height: 36), commentary],
                );
              },
            ),
            if (widget.prefs.getString('note.$ref') case final note?)
              Card(
                child: ListTile(
                  title: Text('${t('Personal note', 'የግል ማስታወሻ')} · $ref'),
                  subtitle: Text(note),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: TextButton.icon(
                onPressed: canBack ? () => move(-1) : null,
                icon: const Icon(Icons.arrow_back),
                label: Text(t('Previous', 'ቀዳሚ')),
              ),
            ),
            Flexible(
              child: TextButton.icon(
                onPressed: canNext ? () => move(1) : null,
                icon: const Icon(Icons.arrow_forward),
                label: Text(t('Next', 'ቀጣይ')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
