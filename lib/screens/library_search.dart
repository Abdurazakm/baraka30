import 'package:baraka30/services/interface_text.dart';
import '../services/app_language.dart';
import '../services/study_lessons.dart' show studies;
import '../services/quran_finder.dart' show westernDigits;
import 'seerah.dart';
import '../services/seerah_narratives.dart';
import '../services/seerah_summaries.dart';
import 'hadith_library.dart';
import '../widgets/app_tool.dart';
import '../widgets/collection_cards.dart';
import '../services/study_index.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../tafsir/repository.dart';
import '../features/adhkar/data/library.dart'
    show AdhkarRepository, ReadingStore;
import '../features/adhkar/reader.dart';
import '../features/adhkar/reading_type.dart';
import '../services/translation_review.dart';
import '../features/library/catalog.dart';
import '../features/library/files.dart';
import '../features/library/reader.dart';
import '../features/library/search.dart';
import '../features/library/store.dart';
import '../features/library/subject.dart';
import '../features/library/subjects.dart';
import 'azkar_screen.dart';
import 'study_screen.dart';

class LibrarySearch extends StatefulWidget {
  const LibrarySearch({
    super.key,
    this.section = 0,
    this.assistant = false,
    this.tools = const [],
    this.collections = const [],
  });
  final List<AppTool> collections;
  final List<AppTool> tools;
  final bool assistant;
  final int section;
  @override
  State<LibrarySearch> createState() => _Search();
}

class _Result {
  final int section;
  final String title, text;
  final VoidCallback open;
  _Result(this.section, this.title, this.text, this.open, {this.extra = ''});
  final String extra;
  late final index = searchForm('$title $text $extra');
}

class _Search extends State<LibrarySearch> {
  final repo = TafsirRepository();
  AdhkarType? adhkarType;
  final items = <_Result>[];
  late int section = widget.section;
  final ranked = StudyIndex();
  final question = TextEditingController();
  int indexed = 0;
  String query = '';

  Future<void> buildIndex() async {
    if (!widget.assistant) return;
    while (indexed < items.length && mounted) {
      final i = indexed++;
      ranked.insert(i, items[i].text);
      if (i % 70 == 0) await Future<void>.delayed(Duration.zero);
    }
  }

  bool loading = true, failed = false;
  final sources = ['Sahih al-Bukhari · 65', 'Sahih Muslim · 56'];
  final available = <int>{}, busy = <int>{};
  late final labels = [
    'All',
    'Quran',
    'Adhkar',
    'Hadith',
    'Tafsir',
    if (!widget.assistant) 'Seerah',
  ];
  final icons = [
    Icons.search,
    Icons.menu_book,
    Icons.favorite_outline,
    Icons.library_books_outlined,
    Icons.auto_stories,
    Icons.history_edu,
    Icons.local_library_outlined,
  ];
  Timer? debounce;
  int editionCount = 0;
  HadithIndex? _reports;
  int _books = 0, _reportCount = 0, _limit = 50;
  bool _reportError = false, _searching = false;
  List<HadithRecord> _hits = [];

  // Leave the large books unloaded until a text query actually needs them.
  bool get _wantsReports =>
      !widget.assistant &&
      (section == 0 || section == 3) &&
      query.trim().isNotEmpty;

  void _askReports() {
    if (!_wantsReports || _reportError) return;
    _reports?.search(query.trim(), limit: section == 0 ? 4 : _limit);
  }

  void _update({String? text, int? filter}) {
    _reports?.cancel();
    setState(() {
      if (text != null) query = text;
      if (filter != null) section = filter;
      _limit = 50;
      _hits = [];
      _reportCount = 0;
      _searching = _wantsReports && !_reportError;
    });
    if (!_searching) return;
    if (_reports == null) {
      _reports = HadithIndex(
        onBook: (n, _) {
          setState(() => _books = n + 1);
          _askReports();
        },
        onResults: (total, hits) => setState(() {
          _reportCount = total;
          _hits = hits;
          _searching = _books < hadithBooks.length;
        }),
        onError: () => setState(() {
          _reportError = true;
          _searching = false;
        }),
      )..start();
    } else {
      _askReports();
    }
  }

  Future<void> _prepareSeerah() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chapters = await loadSeerah();
      if (!mounted) return;
      final language =
          (prefs.getInt('seerah.language') ??
                  switch (AppStrings.of(context).language) {
                    AppLanguage.arabic => 1,
                    AppLanguage.amharic => 2,
                    _ => 0,
                  })
              .clamp(0, 2);
      for (final (i, chapter) in chapters.indexed) {
        final title = language == 0 ? chapter.title : studies[i][language];
        final text = language == 0
            ? chapter.body.join(' ')
            : seerahNarratives[i][language - 1].join(' ');
        items.add(
          _Result(
            5,
            '${i + 1} · $title',
            text,
            () => push(Seerah(initialChapter: i)),
            extra:
                '${chapter.period} ${chapter.title} ${chapter.sources} ${chapter.body.join(" ")} ${shortStories[i]} ${seerahNarratives[i].expand((e) => e).join(" ")} ${studies[i].take(3).join(" ")} ${studies[i].skip(6).join(" ")}',
          ),
        );
      }
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  List<LibrarySubject> _topics = const [];
  void Function(LibrarySubject)? _openTopic;

  /// Published books and lessons, found by title, topic, question or any text
  /// already saved on this device. Nothing appears until something is approved.
  Future<void> _prepareLibrary() async {
    try {
      final shelf = LibraryShelf(await SharedPreferences.getInstance());
      final files = await LibraryFiles.open();
      if (!mounted || files.catalog.editions.isEmpty) return;
      final language = AppStrings.of(context).language;
      labels.add(interfaceText(context, 'Islamic Library'));
      for (final edition in files.catalog.editions) {
        if (edition.language !=
            shelf.language(edition.area, InterfaceLanguage(language).code)) {
          continue;
        }
        final names = {
          for (final s in areaSubjects(edition.area))
            s.id: subjectText(s, language),
          for (final p in files.catalog.people)
            p.id: [...p.names.values, ...p.variants].join(' '),
        };
        for (final chapter in edition.chapters) {
          var body = '';
          if (edition.uses.contains(LibraryUse.search) &&
              await files.saved([chapter.file])) {
            try {
              final document = await files.chapter(
                edition,
                chapter,
                savedOnly: true,
              );
              body = document.passages.map((p) => p.text).join(' ');
            } on Exception {
              // The title still leads to the chapter.
            }
          }
          if (!mounted) return;
          items.add(
            _Result(
              6,
              chapter.title,
              [edition.title, edition.author].join(' · '),
              () => push(
                LibraryReader(
                  shelf: shelf,
                  files: files,
                  edition: edition,
                  chapter: chapter.id,
                ),
              ),
              extra: [
                for (final s in chapter.subjects) names[s] ?? '',
                body,
              ].join(' '),
            ),
          );
        }
      }
      if (files.catalog.inArea(LibraryArea.essentials).isNotEmpty) {
        _topics = [...essentialQuestions, ...essentialTopics];
        _openTopic = (s) => push(
          SubjectScreen(
            shelf: shelf,
            files: files,
            area: LibraryArea.essentials,
            subject: s.id,
          ),
        );
      }
    } on Exception {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  String hadithPreview(HadithRecord item, String text) {
    final excerpt = hadithExcerpt(
      item,
      HadithQuery(text),
      arabic: AppStrings.of(context).language == AppLanguage.arabic,
    );
    return excerpt.before + excerpt.hit + excerpt.after;
  }

  Future<void> _readReport(HadithRecord item) async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) await openHadith(context, item, prefs, index: _reports);
  }

  @override
  void initState() {
    super.initState();
    prepare();
    if (!widget.assistant) {
      _prepareSeerah();
      _prepareLibrary();
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    _reports?.dispose();
    question.dispose();
    repo.close();
    super.dispose();
  }

  void push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  void read(String name, String body) {
    push(
      Scaffold(
        appBar: AppBar(title: Text(name)),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(name, style: Theme.of(context).textTheme.titleLarge),
              Text(
                interfaceText(context, "Preview · Independent review pending"),
              ),
              const Divider(height: 34),
              SelectableText(
                body,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(height: 1.7),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> prepare() async {
    try {
      final store = ReadingStore(await SharedPreferences.getInstance());
      adhkarType = AdhkarType(store.prefs);
      final lib = await AdhkarRepository.load();
      if (!mounted) return;
      for (final c in lib.categories.where((c) => c.id <= 132 || c.id >= 136)) {
        for (final e in c.entries) {
          items.add(
            _Result(
              2,
              '${c.title} · ${e.reference}',
              [e.title, c.tags, for (final x in e.items) x.full].join(' '),
              () => push(
                AdhkarDetailScreen(category: c, initial: e, store: store),
              ),
            ),
          );
        }
      }
      for (final chapter in Quran.getQuranVerses().entries) {
        for (final v in chapter.value.entries) {
          final ref = '${chapter.key}:${v.key}';
          final body = [
            v.value.text,
            for (final lang in [QuranLanguage.english, QuranLanguage.amharic])
              bundledMeaning(lang, chapter.key, v.key) ?? '',
          ].join(' ');
          items.add(
            _Result(
              1,
              ref,
              body,
              () => push(StudyScreen(initialReference: ref)),
            ),
          );
        }
        if (chapter.key % 5 == 0) {
          await Future<void>.delayed(Duration.zero);
          if (!mounted) return;
        }
      }
      for (int n = 0; n < sources.length; n++) {
        await collection(n, local: true);
        if (!mounted) return;
      }
      await for (final (ed, num, verses) in repo.offlineChapters()) {
        if (!mounted) return;
        editionCount++;
        String? prev;
        for (final row in verses.entries) {
          if (row.value == prev) continue;
          prev = row.value;
          final title = '${ed.work} · ${ed.language} · $num:${row.key}';
          items.add(
            _Result(
              4,
              title,
              row.value,
              () => read('$title · ${ed.title} · ${ed.credit}', row.value),
            ),
          );
        }
      }
    } catch (_) {
      failed = true;
    }
    await buildIndex();
    if (mounted) setState(() => loading = false);
  }

  Future<void> collection(int n, {bool local = false}) async {
    if (available.contains(n) || busy.contains(n)) return;
    if (!local) setState(() => busy.add(n));
    try {
      final rows = await repo.collection(muslim: n == 1, cacheOnly: local);
      if (rows == null || !mounted) return;
      available.add(n);
      for (final row in rows) {
        final title = '${sources[n]} · #${row.number}';
        items.add(
          _Result(
            3,
            title,
            row.text,
            () => read('$title · Hadith · English', row.text),
          ),
        );
      }
    } catch (_) {
      if (mounted && !local) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(
                context,
                "Collection unavailable. Check your connection and try again.",
              ),
            ),
          ),
        );
      }
    } finally {
      if (!local) await buildIndex();
      if (mounted && !local) setState(() => busy.remove(n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final visible = <int, List<_Result>>{};
    final q = searchForm(westernDigits(query));
    final features = [
      if (q.isNotEmpty && section == 0)
        for (final tool in widget.tools)
          if (tool.collection == null &&
              tool.id != 'library' &&
              tool.matches(q))
            tool,
    ];
    final ref = RegExp(r'^\d+:\d+$').hasMatch(q);
    final semantic = widget.assistant && !ref && q.isNotEmpty;
    // Collection links lead to the full books. They are separate from the
    // individual passages indexed below, including downloaded commentary.
    final collections = [
      for (final tool in widget.collections)
        if ((section == 0 ||
                section == 3 && tool.id == 'hadith' ||
                section == 5 && tool.id == 'seerah') &&
            (query.trim().isEmpty ||
                query.trim().length >= 3 && tool.matches(query)))
          tool,
    ];
    final pool = semantic
        ? ranked.find(q, limit: 120).map((i) => items[i])
        : items;
    for (final x in pool) {
      if (section != 0 && section != x.section) continue;
      if (q.isEmpty && section == 0) continue;
      if (!semantic &&
          q.isNotEmpty &&
          !(x.section == 1 && ref ? x.title == q : x.index.contains(q))) {
        continue;
      }
      (visible[x.section] ??= []).add(x);
    }
    final reportRows = visible[3] ?? const <_Result>[];
    final counts = {
      for (final group in visible.entries) group.key: group.value.length,
      3: reportRows.length + _reportCount,
    };
    final results = <_Result>[
      for (int n = 1; n < labels.length; n++) ...[
        if (n == 3)
          for (final hit in _hits)
            _Result(
              3,
              hadithName(hit.id),
              hadithPreview(hit, query),
              () => _readReport(hit),
            ),
        ...(visible[n] ?? const <_Result>[]).take(
          section == 0 ? (n == 3 ? 6 - _hits.length : 6) : items.length,
        ),
      ],
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.assistant
              ? words(context, 'Study assistant', 'የጥናት ረዳት')
              : words(context, 'Library search', 'የቤተ መጻሕፍት ፍለጋ'),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: TextField(
                controller: question,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  prefixIcon: Icon(
                    widget.assistant
                        ? Icons.auto_stories_outlined
                        : Icons.search,
                  ),
                  suffixIcon: ValueListenableBuilder(
                    valueListenable: question,
                    builder: (context, value, _) => value.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            tooltip: words(context, 'Clear search', 'ፍለጋ አጽዳ'),
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              debounce?.cancel();
                              question.clear();
                              _update(text: '');
                            },
                          ),
                  ),
                  hintText: widget.assistant
                      ? interfaceText(context, "Ask about a topic or verse")
                      : words(
                          context,
                          'Search books, tools or 2:255',
                          'መጻሕፍት፣ መሣሪያዎች ወይም 2:255',
                        ),
                ),
                onChanged: (v) {
                  debounce?.cancel();
                  debounce = Timer(const Duration(milliseconds: 180), () {
                    if (mounted) _update(text: v);
                  });
                },
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  for (final (i, label) in labels.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 7),
                      child: ChoiceChip(
                        label: Text(
                          q.isEmpty || i == 0
                              ? label
                              : '$label · ${counts[i] ?? 0}',
                        ),
                        selected: section == i,
                        onSelected: (_) => _update(filter: i),
                      ),
                    ),
                ],
              ),
            ),
            if (loading || _searching) const LinearProgressIndicator(),
            Expanded(
              child: CustomScrollView(
                key: ValueKey((section, q)),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.assistant) ...[
                            Text(
                              words(
                                context,
                                'Find related passages on this device',
                                'ተዛማጅ ጽሑፎችን በዚህ መሣሪያ ያግኙ',
                              ),
                              style: t.textTheme.titleMedium,
                            ),
                            Text(
                              interfaceText(
                                context,
                                "Matches are ranked by topic. Open a source to read in context. Review is pending. Consult a qualified scholar for rulings.",
                              ),
                            ),
                            if (q.isEmpty)
                              Wrap(
                                spacing: 6,
                                children: [
                                  for (final example in [
                                    'What does the Quran say about patience?',
                                    'How can I show gratitude?',
                                    '2:255',
                                  ])
                                    ActionChip(
                                      label: Text(example),
                                      onPressed: () {
                                        debounce?.cancel();
                                        question.text = example;
                                        setState(() {
                                          query = example;
                                          section = 0;
                                        });
                                      },
                                    ),
                                ],
                              ),
                            const Divider(),
                          ],
                          if (features.isNotEmpty) ...[
                            Text(
                              words(context, 'Features', 'መሣሪያዎች'),
                              style: t.textTheme.titleMedium,
                            ),
                            Wrap(
                              spacing: 8,
                              children: [
                                for (final tool in features.take(4))
                                  ActionChip(
                                    avatar: Icon(tool.icon, size: 18),
                                    label: Text(
                                      tool.title,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    onPressed: () =>
                                        Navigator.pop(context, tool),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (collections.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: CollectionCards(tools: collections),
                            ),
                          if (_reportError && _wantsReports)
                            Text(
                              words(
                                context,
                                'Some Hadith books could not be searched.',
                                'አንዳንድ የሐዲስ መጻሕፍት አልተገኙም።',
                              ),
                            ),
                          if (failed)
                            Text(
                              interfaceText(
                                context,
                                "Some local sources could not be indexed.",
                              ),
                            ),
                          if (!widget.assistant && section == 0 && q.isEmpty)
                            Text(
                              words(
                                context,
                                'Search Quran, Adhkar, Hadith, Seerah and downloaded Tafsir. Your private notes stay out of search.',
                                'ቁርአን፣ አዝካር፣ ሐዲስ፣ ሲራ እና የወረደ ተፍሲር ይፈልጉ።',
                              ),
                            ),
                          if (section == 0 &&
                              q.isNotEmpty &&
                              results.isNotEmpty)
                            Text(
                              interfaceText(
                                context,
                                "Up to six per collection. Choose a filter for all results.",
                              ),
                            ),
                          if (section == 4)
                            Text(
                              interfaceText(
                                context,
                                "{v0} downloaded commentary chapters. Save more from Deep Tafsir in the Quran reader.",
                                [editionCount],
                              ),
                            ),
                          if (section == 3 && q.isEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              interfaceText(
                                context,
                                "Hadith · Quran commentary books",
                              ),
                              style: t.textTheme.titleMedium,
                            ),
                            Text(
                              interfaceText(
                                context,
                                "English Hadith downloads are optional and still under review. Numbering may vary by edition.",
                              ),
                            ),
                            for (final (n, name) in sources.indexed)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(name),
                                trailing: available.contains(n)
                                    ? const Icon(Icons.offline_pin_outlined)
                                    : IconButton(
                                        tooltip: interfaceText(
                                          context,
                                          "Download {v0}",
                                          [name],
                                        ),
                                        onPressed: loading || busy.contains(n)
                                            ? null
                                            : () => collection(n),
                                        icon: Icon(
                                          busy.contains(n)
                                              ? Icons.hourglass_top
                                              : Icons.download_outlined,
                                        ),
                                      ),
                                onTap: available.contains(n)
                                    ? () => setState(() => section = 3)
                                    : null,
                              ),
                          ],
                          if (!loading &&
                              !_searching &&
                              features.isEmpty &&
                              collections.isEmpty &&
                              results.isEmpty &&
                              q.isNotEmpty)
                            Text(
                              interfaceText(
                                context,
                                "No matching local entries.",
                              ),
                            ),
                          if (_openTopic case final open?
                              when q.length >= 3 &&
                                  (section == 0 || section == 6))
                            for (final topic in findSubjects(
                              _topics,
                              query,
                              AppStrings.of(context).language,
                            ).take(3))
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.topic_outlined),
                                title: Text(
                                  interfaceText(context, topic.title),
                                ),
                                subtitle: Text(
                                  interfaceText(context, 'Islamic Essentials'),
                                ),
                                onTap: () => open(topic),
                              ),
                        ],
                      ),
                    ),
                  ),
                  SliverList.builder(
                    itemCount:
                        results.length +
                        (section == 3 && _reportCount > _hits.length ? 1 : 0),
                    itemBuilder: (ctx, i) {
                      if (i == results.length) {
                        return TextButton(
                          onPressed: () {
                            _limit += 50;
                            _askReports();
                          },
                          child: Text(
                            words(context, 'Show more Hadith', 'ተጨማሪ ሐዲስ'),
                          ),
                        );
                      }
                      final r = results[i];
                      return ListTile(
                        leading: Icon(icons[r.section]),
                        title: Text(
                          widget.assistant
                              ? '${labels[r.section]} · ${r.title}'
                              : r.title,
                        ),
                        subtitle: Text(
                          widget.assistant && r.section == 1
                              ? bundledMeaning(
                                      QuranLanguage.english,
                                      int.parse(r.title.split(':')[0]),
                                      int.parse(r.title.split(':')[1]),
                                    ) ??
                                    r.text
                              : r.text,
                          style: r.section == 2
                              ? adhkarType
                                    ?.body(context)
                                    .copyWith(
                                      fontFamilyFallback: [
                                        adhkarType!.family,
                                        AdhkarType.amiri,
                                      ],
                                    )
                              : null,
                          maxLines: widget.assistant ? 7 : 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: r.open,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
