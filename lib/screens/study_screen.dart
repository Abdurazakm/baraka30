import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quran_finder.dart';
import '../services/practice_schedule.dart';
import '../tafsir/repository.dart';
import '../widgets/reader_overlay.dart';
import 'azkar_screen.dart' show words;
import 'verse_note.dart';
import 'quran_search.dart';
import 'study_notebook.dart';
import 'study_tafsir.dart';

export '../services/quran_finder.dart' show searchForm;

class StudyScreen extends StatefulWidget {
  final String initialReference;
  final Future<void> Function(StudyRef)? listen;
  final TafsirRepository Function()? repositoryFactory;

  /// Opened from a book's reference. The reader's own place stays as it is.
  final bool citation;
  const StudyScreen({
    super.key,
    this.initialReference = '',
    this.listen,
    this.repositoryFactory,
    this.citation = false,
  });
  @override
  State<StudyScreen> createState() => _StudyState();
}

class _StudyState extends State<StudyScreen> {
  late SharedPreferences prefs;
  StudyText? translation;
  StudyRef anchor = (1, 1);
  int revision = 0;
  bool failed = false, loading = false;
  late double arabicSize, meaningSize;
  bool arabicOnly = false;
  String query = '';
  Lookup scope = Lookup.any;
  QuranHit? focus;
  final Map<int, GlobalKey> positions = {};
  final viewport = GlobalKey();
  String t(String en, String am) => words(context, en, am);
  int get chapter => anchor.$1;
  int get count => Quran.getSurah(chapter).verseCount;
  @override
  void initState() {
    super.initState();
    prepare();
  }

  Future<void> prepare() async {
    try {
      prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final preferred =
          prefs.getString('study.language') ??
          prefs.getString('quran_translation_language');
      final lang =
          QuranLanguage.values.where((l) => l.name == preferred).firstOrNull ??
          (t('en', 'am') == 'am'
              ? QuranLanguage.amharic
              : QuranLanguage.english);
      arabicSize = (prefs.getInt('study.size') ?? 28).clamp(20, 42).toDouble();
      meaningSize = (prefs.getInt('study.meaningSize') ?? 18)
          .clamp(15, 30)
          .toDouble();
      arabicOnly = prefs.getBool('study.arabicOnly') ?? false;
      final initial = studyReference(widget.initialReference);
      final page = (prefs.getInt('quran_current_page') ?? 1).clamp(1, 604);
      final first = Quran.getSurahVersesInPageAsList(page).first;
      final start =
          initial ??
          studyReference(prefs.getString('reader.studied') ?? '') ??
          (first.surahNumber, first.verses.keys.first);
      final text = await StudyText.open(lang);
      if (!mounted) return;
      translation = text;
      jump(start);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void jump(StudyRef ref, {QuranHit? hit}) {
    setState(() {
      anchor = ref;
      revision++;
      positions.clear();
      focus = hit;
    });
    if (!widget.citation) prefs.setString('reader.studied', address(ref));
  }

  void remember() {
    if (widget.citation) return;
    final box = viewport.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    for (final item in positions.entries) {
      final row = item.value.currentContext?.findRenderObject() as RenderBox?;
      if (row == null || !row.attached || !row.hasSize) continue;
      final y = row.localToGlobal(Offset.zero).dy - top;
      if (y <= 4 && y + row.size.height > 4) {
        final ref = '$chapter:${item.key}';
        if (prefs.getString('reader.studied') != ref) {
          prefs.setString('reader.studied', ref);
        }
        break;
      }
    }
  }

  Future<void> selectLanguage() async {
    final lang = await chooseStudyLanguage(context, translation!.language);
    if (lang == null || !mounted) return;
    setState(() => loading = true);
    try {
      final value = await StudyText.open(lang);
      if (!mounted) return;
      prefs.setString('study.language', lang.name);
      prefs.setBool('study.arabicOnly', false);
      setState(() {
        translation = value;
        arabicOnly = false;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Translation unavailable', 'ትርጉም አይገኝም'))),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> search() async {
    final result = await Navigator.push<SearchChoice>(
      context,
      MaterialPageRoute(
        builder: (_) => QuranSearch(
          text: translation!,
          prefs: prefs,
          initial: query,
          initialScope: scope,
          onQuery: (s, k) {
            query = s;
            scope = k;
          },
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result.hit.kind == Lookup.translated) {
      translation = result.text;
      arabicOnly = false;
    }
    jump(result.hit.ref, hit: result.hit);
  }

  Future<void> chapters() async {
    String filter = '';
    final choice = await showModalBottomSheet<StudyRef>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final ref = studyReference(filter);
          final number = int.tryParse(filter);
          final list = Quran.getSurahAsList()
              .where(
                (s) =>
                    number == s.number ||
                    searchForm('${s.nameEnglish} ${s.name} ${s.meaning}')
                        .replaceAll('-', '')
                        .contains(searchForm(filter).replaceAll('-', '')),
              )
              .toList();
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * .72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: t(
                          'Surah name, number or 2:255',
                          'ሱራ፣ ቁጥር ወይም 2:255',
                        ),
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (s) =>
                          update(() => filter = westernDigits(s.trim())),
                      onSubmitted: (_) {
                        if (ref != null) {
                          Navigator.pop(ctx, ref);
                        } else if (list.length == 1) {
                          Navigator.pop(ctx, (list.first.number, 1));
                        }
                      },
                    ),
                  ),
                  if (ref != null)
                    ListTile(
                      title: Text(
                        '${surahTitle(context, Quran.getSurah(ref.$1))} · ${address(ref)}',
                      ),
                      onTap: () => Navigator.pop(ctx, ref),
                    ),
                  if (ref == null && list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        t('No matching surah or ayah', 'ተመሳሳይ ሱራ ወይም አንቀጽ የለም'),
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final s = list[i];
                        return ListTile(
                          key: ValueKey('surah-${s.number}'),
                          selected: chapter == s.number,
                          leading: Text('${s.number}'),
                          title: Text(surahTitle(context, s)),
                          trailing: Text(
                            s.name,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: 'Uthmanic',
                              fontSize: 22,
                            ),
                          ),
                          onTap: () => Navigator.pop(ctx, (s.number, 1)),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (choice != null && mounted) jump(choice);
  }

  Future<void> display() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Widget slider(
            String name,
            double size,
            int min,
            int max,
            ValueChanged<double> change,
          ) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$name   ${size.round()}'),
              Slider(
                value: size,
                min: min.toDouble(),
                max: max.toDouble(),
                divisions: max - min,
                onChanged: (x) {
                  setState(() => change(x));
                  update(() {});
                },
              ),
            ],
          );
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    arabicVerse((1, 2)),
                    style: TextStyle(
                      fontSize: arabicSize,
                      fontFamily: 'Uthmanic',
                      height: 1.9,
                    ),
                    textDirection: TextDirection.rtl,
                  ),
                  if (!arabicOnly)
                    Text(
                      translation!.meaning((1, 2)) ?? '',
                      style: TextStyle(fontSize: meaningSize, height: 1.55),
                      textDirection: rtlMeaning(translation!.language)
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                    ),
                  const Divider(height: 32),
                  slider(
                    t('Arabic', 'ዐረብኛ'),
                    arabicSize,
                    20,
                    42,
                    (x) => arabicSize = x,
                  ),
                  if (!arabicOnly)
                    slider(
                      t('Translation', 'ትርጉም'),
                      meaningSize,
                      15,
                      30,
                      (x) => meaningSize = x,
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(t('Arabic only', 'ዐረብኛ ብቻ')),
                    value: arabicOnly,
                    onChanged: (x) {
                      setState(() => arabicOnly = x);
                      update(() {});
                    },
                  ),
                  Text(
                    t(
                      'Translations · Attribution under review',
                      'ትርጉሞች · ግምገማ ላይ',
                    ),
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    prefs.setInt('study.size', arabicSize.round());
    prefs.setInt('study.meaningSize', meaningSize.round());
    prefs.setBool('study.arabicOnly', arabicOnly);
  }

  Future<void> notebook(bool practice) async {
    final ref = await Navigator.push<StudyRef>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            StudyNotebook(prefs: prefs, text: translation!, practice: practice),
      ),
    );
    if (ref != null && mounted) jump(ref);
  }

  Future<void> actions(StudyRef v) async {
    final key = address(v);
    final saved = (prefs.getStringList('study.saved') ?? []).toSet();
    final queue = prefs.getStringList('review.queue') ?? [];
    if (!widget.citation) prefs.setString('reader.studied', key);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) {
        Widget option(String id, IconData icon, String label) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          onTap: () => Navigator.pop(ctx, id),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${surahTitle(context, Quran.getSurah(v.$1))} · $key',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                option('tafsir', Icons.menu_book_outlined, t('Tafsir', 'ተፍሲር')),
                if (widget.listen != null)
                  option(
                    'listen',
                    Icons.headphones_outlined,
                    t('Listen', 'አዳምጥ'),
                  ),
                option(
                  'save',
                  saved.contains(key) ? Icons.bookmark : Icons.bookmark_border,
                  saved.contains(key)
                      ? t('Remove from saved', 'ከተቀመጡ አስወግድ')
                      : t('Save verse', 'አንቀጽ አስቀምጥ'),
                ),
                option(
                  'note',
                  Icons.edit_note,
                  t('Personal note', 'የግል ማስታወሻ'),
                ),
                option(
                  'practice',
                  Icons.psychology_outlined,
                  queue.contains(key)
                      ? t('Remove from practice', 'ከልምምድ አስወግድ')
                      : t('Add to practice', 'ለልምምድ ጨምር'),
                ),
                option(
                  'copy',
                  Icons.copy_outlined,
                  t('Copy verse', 'አንቀጹን ቅዳ'),
                ),
                if (widget.listen != null)
                  option(
                    'page',
                    Icons.auto_stories_outlined,
                    t('Open page', 'ገጽ ክፈት'),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    switch (action) {
      case 'tafsir':
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudyTafsir(
              ref: v,
              text: translation!,
              prefs: prefs,
              repositoryFactory: widget.repositoryFactory,
            ),
          ),
        );
      case 'listen':
        await widget.listen!(v);
      case 'page':
        Navigator.pop(
          context,
          Quran.getPageNumber(surahNumber: v.$1, verseNumber: v.$2),
        );
        return;
      case 'save':
        if (!saved.add(key)) saved.remove(key);
        await prefs.setStringList('study.saved', saved.toList());
      case 'note':
        await editVerseNote(context, prefs, key);
      case 'practice':
        if (queue.remove(key)) {
          await PracticeSchedule(prefs).schedule(key, DateTime.now(), 0);
        } else {
          queue.add(key);
        }
        await prefs.setStringList('review.queue', queue);
      case 'copy':
        await Clipboard.setData(
          ClipboardData(
            text: [
              arabicVerse(v),
              if (!arabicOnly && translation!.meaning(v) != null)
                translation!.meaning(v)!,
              '${surahTitle(context, Quran.getSurah(v.$1))} $key',
            ].join('\n'),
          ),
        );
    }
    if (mounted) setState(() {});
  }

  Widget verse(int n) {
    final v = (chapter, n);
    final key = address(v);
    final colors = Theme.of(context).colorScheme;
    final saved = prefs.getStringList('study.saved')?.contains(key) ?? false;
    final highlight =
        prefs.getStringList('quran_highlighted_verses')?.contains(key) ?? false;
    final note = prefs.getString('note.$key');
    final target = focus?.ref == v;
    final text = translation!;
    final body = text.meaning(v);
    return KeyedSubtree(
      key: positions.putIfAbsent(n, () => GlobalKey()),
      child: Material(
        key: ValueKey('study-$key'),
        color: target
            ? colors.primary.withValues(alpha: .08)
            : highlight
            ? colors.tertiary.withValues(alpha: .07)
            : Colors.transparent,
        child: InkWell(
          onTap: () => actions(v),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 21),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 18),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5, right: 12),
                      child: Semantics(
                        label: t(
                          interfaceText(context, "Ayah {v0} · actions", [key]),
                          'አንቀጽ $key',
                        ),
                        button: true,
                        child: Container(
                          alignment: Alignment.center,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: saved
                                ? colors.primary
                                : colors.primary.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(
                            '$n',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: saved
                                      ? colors.onPrimary
                                      : colors.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        arabicVerse(v),
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Uthmanic',
                          fontSize: arabicSize,
                          height: 1.95,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!arabicOnly) ...[
                  const SizedBox(height: 12),
                  Text(
                    body ??
                        t(
                          'Translation unavailable for this ayah',
                          'ለዚህ አንቀጽ ትርጉም አይገኝም',
                        ),
                    textDirection: rtlMeaning(text.language)
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    style: TextStyle(
                      fontSize: meaningSize,
                      height: 1.65,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
                if (note != null)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: colors.primary, width: 2),
                      ),
                    ),
                    padding: const EdgeInsets.only(left: 10),
                    child: Text(
                      note,
                      maxLines: target ? null : 2,
                      overflow: target ? null : TextOverflow.ellipsis,
                      style: TextStyle(color: colors.primary, height: 1.5),
                    ),
                  ),
                const SizedBox(height: 22),
                Divider(
                  height: 1,
                  color: colors.outlineVariant.withValues(alpha: .65),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget footer() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 16, 14, 30),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        if (chapter > 1)
          TextButton.icon(
            key: const ValueKey('previous-surah'),
            icon: const Icon(Icons.chevron_left),
            label: Text(surahTitle(context, Quran.getSurah(chapter - 1))),
            onPressed: () => jump((chapter - 1, 1)),
          ),
        if (chapter < 114)
          TextButton.icon(
            key: const ValueKey('next-surah'),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.chevron_right),
            label: Text(surahTitle(context, Quran.getSurah(chapter + 1))),
            onPressed: () => jump((chapter + 1, 1)),
          ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final text = translation;
    if (text == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: failed
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t(
                        'Could not open this study passage.',
                        'የጥናት ክፍሉን መክፈት አልተቻለም።',
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => failed = false);
                        prepare();
                      },
                      child: Text(t('Retry', 'ደግመው ይሞክሩ')),
                    ),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      );
    }
    final surah = Quran.getSurah(chapter);
    final theme = Theme.of(context);
    final paper = Paper.automatic(context);
    const center = ValueKey('study-anchor');
    return Scaffold(
      backgroundColor: paper.background,
      appBar: AppBar(
        backgroundColor: paper.background,
        systemOverlayStyle: paper.system,
        toolbarHeight: 68,
        titleSpacing: Navigator.canPop(context) ? 0 : 16,
        title: InkWell(
          onTap: chapters,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        surahTitle(context, surah),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down),
                  ],
                ),
                Text(
                  '${arabicOnly ? t("Arabic", "ዐረብኛ") : languageLabel(text.language)}  ·  $count ${t("ayahs", "አንቀጾች")}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: t('Search all surahs', 'ሁሉንም ሱራዎች ፈልግ'),
            icon: const Icon(Icons.search),
            onPressed: loading ? null : search,
          ),
          PopupMenuButton<String>(
            enabled: !loading,
            onSelected: (choice) {
              switch (choice) {
                case 'translation':
                  selectLanguage();
                case 'display':
                  display();
                case 'saved':
                  notebook(false);
                case 'practice':
                  notebook(true);
                case 'jump':
                  chapters();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'jump',
                child: Text(t('Choose surah or ayah', 'ሱራ ወይም አንቀጽ ምረጥ')),
              ),
              PopupMenuItem(
                value: 'translation',
                child: Text(t('Translation', 'ትርጉም')),
              ),
              PopupMenuItem(
                value: 'display',
                child: Text(t('Reading settings', 'የንባብ ቅንብሮች')),
              ),
              PopupMenuItem(
                value: 'saved',
                child: Text(t('Saved & notes', 'የተቀመጡ እና ማስታወሻዎች')),
              ),
              PopupMenuItem(
                value: 'practice',
                child: Text(t('Practice', 'ልምምድ')),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            key: viewport,
            constraints: const BoxConstraints(maxWidth: 700),
            child: NotificationListener<ScrollEndNotification>(
              onNotification: (n) {
                if (n.depth == 0) remember();
                return false;
              },
              child: CustomScrollView(
                key: ValueKey(revision),
                center: center,
                slivers: [
                  if (anchor.$2 > 1)
                    SliverList.builder(
                      itemCount: anchor.$2 - 1,
                      itemBuilder: (_, i) => verse(anchor.$2 - 1 - i),
                    ),
                  SliverList.builder(
                    key: center,
                    itemCount: count - anchor.$2 + 1,
                    itemBuilder: (_, i) => verse(anchor.$2 + i),
                  ),
                  SliverToBoxAdapter(child: footer()),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
