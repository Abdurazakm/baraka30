import 'package:baraka30/services/interface_text.dart';
import '../tafsir/annotated_meaning.dart';
import '../tafsir/navigation.dart';
import '../tafsir/reading_widgets.dart';
import '../services/quran_finder.dart';
import 'quran_search.dart' show rtlMeaning;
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
import '../features/streak/records.dart';
import '../features/streak/widgets.dart';
import 'azkar_screen.dart';

class PassageScreen extends StatefulWidget {
  final int surah, ayah;
  final bool tafsir;
  final StudyText? studyText;
  final StudySection initialSection;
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
    this.studyText,
    this.initialSection = StudySection.tafsir,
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
  late StudySection section = widget.initialSection;
  SectionMarks get marks => SectionMarks(widget.prefs, ref);
  bool get primary => tafsir && section == StudySection.tafsir;
  String? meaning(Ayah target) => widget.studyText?.language == language
      ? widget.studyText!.meaning((target.surah, target.verse))
      : bundledMeaning(language, target.surah, target.verse);
  void top() {
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  bool get usesReports =>
      section == StudySection.related || section == StudySection.hadith;

  void select(StudySection value) {
    top();
    setState(() {
      section = value;
      tafsir = true;
    });
    if (study.ayah != (surah: chapter, verse: verse) ||
        (!study.loading && study.catalog.isEmpty && !study.failed)) {
      study.load(
        target: (surah: chapter, verse: verse),
        scholar: widget.prefs.getString('study.tafsir.$ref'),
      );
    }
    if (usesReports) study.references();
  }

  Future<void> toggle(bool highlight) async {
    final ok = await marks.toggle(section, highlight: highlight);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Could not save section')));
    }
    setState(() {});
  }

  void switchWork(String work) {
    if (study.work == work) return;
    if (primary ||
        section == StudySection.scholars ||
        section == StudySection.related) {
      top();
    }
    study.load(scholar: work);
  }

  late final study = StudyController(
    widget.repositoryFactory?.call() ?? TafsirRepository(),
    (surah: chapter, verse: verse),
    widget.prefs.getString('study.tafsir.$ref.language') ?? language.name,
    initialEdition: widget.initialEdition,
  );
  void refresh() {
    if (!mounted) return;
    if (tafsir &&
        study.ayah == (surah: chapter, verse: verse) &&
        study.selected != null &&
        widget.prefs.getString('study.tafsir.$ref.language') !=
            study.preferred) {
      widget.prefs.setString('study.tafsir.$ref.language', study.preferred);
    }
    if (tafsir &&
        !study.loading &&
        study.works.contains(study.work) &&
        study.ayah == (surah: chapter, verse: verse) &&
        widget.prefs.getString('study.tafsir.$ref') != study.work) {
      widget.prefs.setString('study.tafsir.$ref', study.work);
    }
    setState(() {});
  }

  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    study.addListener(refresh);
    if (tafsir) {
      if (usesReports) study.references();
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
    final range = primary ? study.selected?.range : null;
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
    if (usesReports && tafsir) study.references();
    scroll.jumpTo(0);
  }

  Future<void> tool(String name) async {
    final key = (surah: chapter, verse: verse);
    final reading = study.selected;
    if (name == 'previous' || name == 'next') {
      move(name == 'previous' ? -1 : 1);
    } else if (name == 'words') {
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
          section = StudySection.tafsir;
        });
        widget.prefs.setString('reader.studied', ref);
        scroll.jumpTo(0);
      }
      study.invalidate();
      study.choose(reading);
      study.load(target: result ?? key);
    } else if (study.works.contains(name)) {
      setState(() {
        section = StudySection.tafsir;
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

    final languageName = language == QuranLanguage.amharic
        ? 'አማርኛ'
        : '${language.name[0].toUpperCase()}${language.name.substring(1)}';
    final ayah = (surah: chapter, verse: verse);
    final scheme = Theme.of(context).colorScheme;
    final isMeaning = !tafsir || section == StudySection.meaning;
    final hasTranslation = meaning(ayah);
    // Translation choices are independent of the selected scholar. A
    // quarantined verse must not offer a switch to an empty translation.
    final translations = <QuranLanguage>[
      if (isMeaning)
        for (final lang in QuranLanguage.values)
          if (widget.studyText?.language == lang
              ? widget.studyText!.meaning((chapter, verse)) != null
              : Quran.isLoaded(lang) &&
                    bundledMeaning(lang, chapter, verse) != null)
            lang,
    ];
    final width = MediaQuery.sizeOf(context).width;
    final compact = MediaQuery.sizeOf(context).height < 430;
    final theme = Theme.of(context);
    final range = primary ? study.selected?.range : null;
    final canBack = chapter > 1 || (range?.$1 ?? verse) > 1;
    final canNext =
        chapter < 114 ||
        (range?.$2 ?? verse) < Quran.getSurah(chapter).verseCount;
    final body = TextStyle(height: 1.65, fontSize: size.toDouble());
    final paper = Paper.automatic(context);
    final extra = {
      if (compact && canBack) 'previous': t('Previous', 'ቀዳሚ'),
      if (compact && canNext) 'next': t('Next', 'ቀጣይ'),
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
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            width < 400
                ? ref
                : '${surahTitle(context, Quran.getSurah(chapter))} · $ref',
          ),
        ),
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
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Column(
              children: [
                if (tafsir) ...[
                  ScholarBar(study: study, select: switchWork),
                  SectionBar(
                    section: section,
                    marks: marks,
                    select: select,
                    toggle: toggle,
                  ),
                  const Divider(height: 1),
                ],
                Expanded(
                  child: StudyBody(
                    key: ValueKey((
                      ref,
                      tafsir,
                      section,
                      section == StudySection.scholars ? study.work : null,
                    )),
                    study: study,
                    section: tafsir ? section : StudySection.meaning,
                    size: size.toDouble(),
                    scroll: scroll,
                    highlighted: tafsir && marks.has(section, highlight: true),
                    meaning: meaning,
                    tools: () => tool('words'),
                    select: select,
                    open: (target) => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PassageScreen(
                          surah: target.surah,
                          ayah: target.verse,
                          prefs: widget.prefs,
                          language: language,
                          studyText: widget.studyText,
                          initialWork: study.work,
                          tafsir: true,
                          repositoryFactory: widget.repositoryFactory,
                        ),
                      ),
                    ),
                    leading: [
                      if (!tafsir ||
                          section == StudySection.meaning ||
                          primary ||
                          section == StudySection.related)
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(t('Meaning', 'ትርጉም')),
                              selected: isMeaning,
                              onSelected: (_) => select(StudySection.meaning),
                            ),
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(t('Tafsir', 'ተፍሲር')),
                              selected: primary,
                              onSelected: (_) => select(StudySection.tafsir),
                            ),
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(t('Verses & Hadith', 'አንቀጾችና ሐዲስ')),
                              selected:
                                  tafsir && section == StudySection.related,
                              onSelected: (_) => select(StudySection.related),
                            ),
                          ],
                        ),
                      if (translations.isNotEmpty)
                        DropdownButton<QuranLanguage>(
                          isExpanded: true,
                          hint: Text(t('Select a translation', 'ትርጉም ይምረጡ')),
                          value: translations.contains(language)
                              ? language
                              : null,
                          items: [
                            for (final lang in translations)
                              DropdownMenuItem(
                                value: lang,
                                child: Text(
                                  lang == QuranLanguage.english
                                      ? interfaceText(context, 'English')
                                      : lang == QuranLanguage.amharic
                                      ? 'አማርኛ'
                                      : lang.name,
                                ),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => language = v);
                          },
                        ),
                      const SizedBox(height: 10),
                      Text(
                        '${surahTitle(context, Quran.getSurah(chapter))} · $ref',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                      SelectableText(
                        arabicVerse((chapter, verse)),
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Uthmanic',
                          fontSize: size + 9.0,
                          height: 1.8,
                        ),
                      ),
                      if (isMeaning) ...[
                        SourcePill('$languageName · $ref'),
                        Text(
                          t(
                            'Preview · Translator attribution pending review',
                            'የሙከራ ስሪት · የተርጓሚው ስም በማጣራት ላይ ነው',
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          hasTranslation ??
                              t('Meaning unavailable', 'ትርጉም አይገኝም'),
                          textDirection: rtlMeaning(language)
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: body,
                        ),
                        if (language == QuranLanguage.english ||
                            language == QuranLanguage.amharic)
                          AnnotatedMeaning(
                            key: ValueKey((ref, code)),
                            repository: study.repository,
                            ayah: ayah,
                            amharic: code == 'am',
                            style: body,
                          ),
                      ] else if (hasTranslation != null &&
                          (primary || section == StudySection.lessons)) ...[
                        const SizedBox(height: 8),
                        Text(
                          hasTranslation,
                          textDirection: rtlMeaning(language)
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: body,
                        ),
                        Text(
                          '$languageName · Preview',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                      const Divider(height: 24),
                    ],
                    trailing: [
                      if (primary && study.selected != null)
                        FinishReading(
                          key: ValueKey('finish-$ref'),
                          prefs: widget.prefs,
                          activity: StreakActivity.tafsir,
                          reference: ref,
                        ),
                      if (widget.prefs.getString('note.$ref') case final note?)
                        Card(
                          child: ListTile(
                            title: Text(
                              '${t("Personal note", "የግል ማስታወሻ")} · $ref',
                            ),
                            subtitle: Text(note),
                          ),
                        ),
                    ],
                    deep: tafsir,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: compact
          ? null
          : SafeArea(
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
