import '../widgets/recovery.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:shared_preferences/shared_preferences.dart';

import '../appearance.dart';
import '../services/app_language.dart';
import '../services/hadith_search.dart';
import 'azkar_screen.dart' show words;
import 'hadith_reader.dart';
import 'library_search.dart';

export '../services/hadith_search.dart';
export 'hadith_reader.dart';

class HadithLibrary extends StatefulWidget {
  final bool select;
  const HadithLibrary({super.key, this.select = false});
  @override
  State<HadithLibrary> createState() => _HadithLibraryState();
}

typedef _Options = ({bool phrase, bool narrator, bool sahih, String? topic});
const _defaults = (phrase: false, narrator: false, sahih: false, topic: null);
const _topics = {
  'Mercy': 'ርኅራኄ',
  'Prayer': 'ሶላት',
  'Charity': 'ምጽዋት',
  'Family': 'ቤተሰብ',
  'Knowledge': 'ዕውቀት',
  'Patience': 'ትዕግሥት',
  'Pilgrimage': 'ሐጅ',
};

class _HadithLibraryState extends State<HadithLibrary> with RecoverableLoad {
  final field = TextEditingController();
  final scroll = ScrollController();
  final chapters = <int, Map<int, String>>{};
  final countFormat = NumberFormat.decimalPattern('en');
  HadithIndex? index;
  SharedPreferences? prefs;
  Timer? delay;
  int? book, chapter;
  int count = 0, limit = 60;
  bool marked = false, error = false, pending = false;
  _Options options = _defaults;
  List<HadithRecord> rows = [];
  String get query => field.text.trim();
  bool get browsing =>
      book == null && query.isEmpty && !marked && options == _defaults;
  bool get loading =>
      !error &&
      (pending ||
          (book == null
              ? chapters.length < hadithBooks.length
              : !chapters.containsKey(book)));
  String t(String en, String am) => words(context, en, am);
  String title(int i) => collectionTitle(context, i);

  @override
  void initState() {
    super.initState();
    loadPreferences((p) {
      prefs = p;
      start();
    });
  }

  void start() {
    index?.dispose();
    index = HadithIndex(
      onBook: (number, contents) {
        setState(() => chapters[number] = contents);
        if (!browsing && (book == null || book == number)) search();
      },
      onResults: (total, hits) => setState(() {
        count = total;
        rows = hits;
        pending = false;
      }),
      onError: () => setState(() {
        error = true;
        pending = false;
      }),
    )..start();
  }

  void search() {
    if (browsing || chapters.isEmpty) return;
    index?.search(
      query,
      book: book,
      chapter: chapter,
      saved: marked
          ? (prefs?.getStringList('hadith.saved') ?? <String>[]).toSet()
          : null,
      limit: limit,
      topic: options.topic,
      narratorOnly: options.narrator,
      phrase: options.phrase,
      sahihOnly: options.sahih,
    );
  }

  void update(VoidCallback change, {bool typing = false}) {
    delay?.cancel();
    index?.cancel();
    if (scroll.hasClients && scroll.offset > 0) scroll.jumpTo(0);
    setState(() {
      change();
      limit = 60;
      count = 0;
      rows = [];
      pending = !browsing;
    });
    if (typing) {
      delay = Timer(const Duration(milliseconds: 180), search);
    } else {
      search();
    }
  }

  void clear() => update(() {
    field.clear();
    book = chapter = null;
    options = _defaults;
    marked = false;
    FocusScope.of(context).unfocus();
  });

  void selectBook(int? i) => update(() {
    book = i;
    chapter = null;
    if (i != null && i >= 2 && options.sahih) {
      options = (
        phrase: options.phrase,
        narrator: options.narrator,
        topic: options.topic,
        sahih: false,
      );
    }
  });

  Future<void> open(HadithRecord h) async {
    if (widget.select) {
      Navigator.pop(context, h.id);
      return;
    }
    FocusScope.of(context).unfocus();
    await openHadith(context, h, prefs!, index: index);
    if (!mounted) return;
    setState(() {});
    if (marked) search();
  }

  Future<void> filters() async {
    FocusScope.of(context).unfocus();
    var phrase = options.phrase,
        narrator = options.narrator,
        sahih = options.sahih;
    var topic = options.topic;
    final value = await showModalBottomSheet<_Options>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          final style = Theme.of(ctx).textTheme;
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  t('Search filters', 'የፍለጋ ማጣሪያዎች'),
                  style: style.titleLarge,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(t('Sahih collections', 'የሶሒሕ ስብስቦች')),
                  subtitle: Text(
                    t(
                      'Bukhari and Muslim, excluding the introduction. Filters by collection only.',
                      'ቡኻሪና ሙስሊም ያለ መግቢያው። በስብስብ ብቻ ያጣራል።',
                    ),
                  ),
                  value: sahih,
                  onChanged: (v) => change(() => sahih = v),
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilterChip(
                      label: Text(t('Exact phrase', 'ትክክለኛ ሐረግ')),
                      selected: phrase,
                      onSelected: (v) => change(() => phrase = v),
                    ),
                    FilterChip(
                      label: Text(t('Narrator in English', 'ዘጋቢ በእንግሊዝኛ')),
                      selected: narrator,
                      onSelected: (v) => change(() => narrator = v),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(t('Topics', 'ርዕሶች'), style: style.titleMedium),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final e in _topics.entries)
                      FilterChip(
                        label: Text(t(e.key, e.value)),
                        selected: topic == e.key,
                        onSelected: (v) =>
                            change(() => topic = v ? e.key : null),
                      ),
                  ],
                ),
                Text(
                  t(
                    'Topics use keywords. Narrator names are taken from the English introduction.',
                    'ርዕሶች በቁልፍ ቃላት ይፈለጋሉ። የዘጋቢ ስም ከእንግሊዝኛው መግቢያ ነው።',
                  ),
                  style: style.bodySmall,
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, (
                    phrase: phrase,
                    narrator: narrator,
                    sahih: sahih,
                    topic: topic,
                  )),
                  child: Text(t('Apply filters', 'ማጣሪያዎችን ተግብር')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(ctx, _defaults),
                  child: Text(t('Reset', 'ዳግም አስጀምር')),
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || value == null) return;
    update(() {
      options = value;
      if (value.sahih && (book ?? 0) >= 2) book = chapter = null;
    });
  }

  Future<void> chooseBook() async {
    FocusScope.of(context).unfocus();
    final chosen = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          for (var i = -1; i < hadithBooks.length; i++)
            ListTile(
              title: Text(i < 0 ? t('All collections', 'ሁሉም ስብስቦች') : title(i)),
              trailing: (book ?? -1) == i ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );
    if (mounted && chosen != null) selectBook(chosen < 0 ? null : chosen);
  }

  Future<void> chooseChapter() async {
    FocusScope.of(context).unfocus();
    final map = chapters[book]!;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _Chapters(map, chapter),
    );
    if (mounted && chosen != null) {
      update(() => chapter = chosen < 0 ? null : chosen);
    }
  }

  @override
  void dispose() {
    index?.dispose();
    delay?.cancel();
    field.dispose();
    scroll.dispose();
    super.dispose();
  }

  Widget searchBar() {
    final arabic = RegExp(r'[\u0600-\u06ff]').hasMatch(query);
    return ColoredBox(
      color: paperColor(context),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: field,
                textDirection: arabic ? TextDirection.rtl : null,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: t(
                    'Arabic, English or number',
                    'አረብኛ፣ እንግሊዝኛ ወይም ቁጥር',
                  ),
                  suffixIcon: field.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          tooltip: t('Clear search', 'ፍለጋ አጽዳ'),
                          onPressed: () => update(field.clear),
                        ),
                ),
                onChanged: (_) => update(() {}, typing: true),
                onSubmitted: (_) {
                  delay?.cancel();
                  search();
                },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              tooltip: t('Search filters', 'የፍለጋ ማጣሪያዎች'),
              constraints: const BoxConstraints(minWidth: 50, minHeight: 50),
              onPressed: filters,
              icon: Badge(
                isLabelVisible: options != _defaults,
                child: const Icon(Icons.tune_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void example(String value) {
    field.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
    update(() {});
  }

  List<Widget> landing() {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final id = prefs == null ? null : lastHadith(prefs!);
    return [
      if (id != null && !widget.select)
        Card(
          color: color.primaryContainer,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: const Icon(Icons.history_rounded),
            title: Text(t('Continue Hadith', 'ሐዲስ ማንበብ ይቀጥሉ')),
            subtitle: Text('${title(int.parse(id[0]))} · #${id.substring(2)}'),
            trailing: const Icon(Icons.arrow_forward_rounded),
            onTap: () async {
              await resumeHadith(
                context,
                prefs!,
                index: chapters.containsKey(int.parse(id[0])) ? index : null,
              );
              if (mounted) setState(() {});
            },
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 14, 0, 6),
        child: Text(
          t('Collections', 'ስብስቦች'),
          style: theme.textTheme.titleMedium,
        ),
      ),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final i in hadithBooks.asMap().keys) ...[
              if (i != 0) const Divider(height: 1, indent: 18, endIndent: 18),
              ListTile(
                leading: Container(
                  width: 5,
                  height: 38,
                  decoration: BoxDecoration(
                    color: [
                      color.primary,
                      color.secondary,
                      color.tertiary,
                      color.onSurfaceVariant,
                    ][i],
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                minLeadingWidth: 5,
                title: Text(title(i), style: theme.textTheme.titleMedium),
                subtitle: Text(
                  '${countFormat.format(hadithCounts[i])} ${t("reports", "ዘገባዎች")}',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => selectBook(i),
              ),
            ],
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 0, 4),
        child: Text(
          t('Try a search', 'ፍለጋ ይሞክሩ'),
          style: theme.textTheme.titleMedium,
        ),
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final sample in [
            '"by motives"',
            'Bukhari #1',
            'Chapter 3',
            '2:255',
          ])
            ActionChip(
              label: Text(sample, textDirection: TextDirection.ltr),
              onPressed: () => example(sample),
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 18),
        child: Text(
          t(
            'Use local Hadith numbers or a Quran verse cited in the text.',
            'የዚህን እትም ሐዲስ ቁጥር ወይም በጽሑፉ የተጠቀሰ የቁርአን አንቀጽ ይጠቀሙ።',
          ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: color.onSurfaceVariant,
          ),
        ),
      ),
    ];
  }

  List<Widget> resultsHeader(HadithQuery parsed) {
    final theme = Theme.of(context);
    final map = chapters[book];
    final selected = chapter;
    return [
      Wrap(
        spacing: 8,
        children: [
          ActionChip(
            label: Text(
              book == null ? t('All collections', 'ሁሉም ስብስቦች') : title(book!),
            ),
            avatar: const Icon(Icons.expand_more),
            onPressed: chooseBook,
          ),
          if (map != null && map.length > 1)
            ActionChip(
              label: Text(
                selected == null
                    ? t('All chapters', 'ሁሉም ምዕራፎች')
                    : '${t("Chapter", "ምዕራፍ")} $selected',
              ),
              avatar: const Icon(Icons.list_alt_rounded),
              onPressed: chooseChapter,
            ),
          for (final label in [
            if (options.sahih) t('Sahih collections', 'የሶሒሕ ስብስቦች'),
            if (options.phrase) t('Exact phrase', 'ትክክለኛ ሐረግ'),
            if (options.narrator) t('Narrator in English', 'ዘጋቢ በእንግሊዝኛ'),
            if (options.topic != null)
              t(options.topic!, _topics[options.topic!]!),
          ])
            ActionChip(label: Text(label), onPressed: filters),
        ],
      ),
      if (selected != null && map != null)
        Text(map[selected]!, style: theme.textTheme.titleMedium),
      if (parsed.number != null)
        Text(
          t(
            'Numbers refer to this offline edition and may differ from other editions.',
            'ቁጥሮቹ የዚህ እትም ናቸው። ከሌሎች እትሞች ሊለዩ ይችላሉ።',
          ),
          style: theme.textTheme.bodySmall,
        ),
      Row(
        children: [
          Expanded(
            child: Text(
              '${marked
                  ? t("Bookmarks", "ዕልባቶች")
                  : parsed.verse != null
                  ? t("Verse citations", "የአንቀጽ ጥቅሶች")
                  : t("Results", "ውጤቶች")} · ${countFormat.format(count)}',
              style: theme.textTheme.titleMedium,
            ),
          ),
          TextButton(onPressed: clear, child: Text(t('Reset', 'ዳግም አስጀምር'))),
        ],
      ),
      if (loading)
        LinearProgressIndicator(value: chapters.length / hadithBooks.length)
      else if (!error && rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 18),
          child: Column(
            children: [
              Icon(
                marked ? Icons.bookmark_border : Icons.search_off_rounded,
                size: 38,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                marked && (prefs?.getStringList('hadith.saved') ?? []).isEmpty
                    ? t(
                        'Bookmark a Hadith while reading to find it here.',
                        'እዚህ ለማግኘት ሐዲስ ሲያነቡ ዕልባት ያድርጉ።',
                      )
                    : parsed.verse != null
                    ? t(
                        'No matching verse citation in this selection.',
                        'በዚህ ምርጫ የሚዛመድ የአንቀጽ ጥቅስ የለም።',
                      )
                    : t(
                        'No matches. Try fewer words or reset the filters.',
                        'ምንም አልተገኘም። ቃላትን ይቀንሱ ወይም ማጣሪያዎችን ያስወግዱ።',
                      ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final parsed = HadithQuery(query, phrase: options.phrase);
    final language = prefs == null
        ? HadithLanguage.both
        : hadithLanguage(prefs!);
    final arabic =
        language == HadithLanguage.arabic ||
        language == HadithLanguage.both &&
            AppStrings.of(context).language == AppLanguage.arabic;
    final saved = (prefs?.getStringList('hadith.saved') ?? <String>[]).toSet();
    return Scaffold(
      backgroundColor: paperColor(context),
      appBar: AppBar(
        title: Text(
          t('Hadith', 'ሐዲስ'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: t('Reading settings', 'የንባብ ቅንብሮች'),
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: prefs == null
                ? null
                : () async {
                    await showHadithDisplay(context, prefs!);
                    if (mounted) setState(() {});
                  },
          ),
          IconButton(
            tooltip: t('Bookmarks', 'ዕልባቶች'),
            icon: Icon(marked ? Icons.bookmark : Icons.bookmark_outline),
            onPressed: () => update(() => marked = !marked),
          ),
          if (!widget.select)
            IconButton(
              tooltip: t('Library search', 'የቤተ መጻሕፍት ፍለጋ'),
              icon: const Icon(Icons.manage_search),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LibrarySearch()),
                );
                if (mounted) {
                  setState(() {});
                  if (marked) search();
                }
              },
            ),
        ],
      ),
      body:
          loadFailure ??
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: CustomScrollView(
                  controller: scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    PinnedHeaderSliver(child: searchBar()),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.list(
                        children: [
                          if (error) ...[
                            Text(
                              t(
                                'Some Hadith books could not be searched.',
                                'አንዳንድ የሐዲስ መጻሕፍትን መፈለግ አልተቻለም።',
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                setState(() {
                                  chapters.clear();
                                  error = false;
                                  pending = true;
                                  rows = [];
                                  count = 0;
                                });
                                start();
                              },
                              child: Text(t('Retry', 'እንደገና ይሞክሩ')),
                            ),
                          ],
                          if (browsing)
                            ...landing()
                          else
                            ...resultsHeader(parsed),
                        ],
                      ),
                    ),
                    if (!browsing)
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        sliver: SliverList.builder(
                          itemCount: rows.length,
                          itemBuilder: (context, i) {
                            final h = rows[i];
                            return _ResultCard(
                              h,
                              hadithExcerpt(h, parsed, arabic: arabic),
                              saved.contains(h.id),
                              () => open(h),
                            );
                          },
                        ),
                      ),
                    if (rows.length < count)
                      SliverToBoxAdapter(
                        child: TextButton(
                          onPressed: () {
                            limit += 60;
                            search();
                          },
                          child: Text(t('Show more', 'ተጨማሪ አሳይ')),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard(this.record, this.excerpt, this.saved, this.onTap);
  final HadithRecord record;
  final HadithExcerpt excerpt;
  final bool saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      reportTitle(context, record),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: color.primary,
                      ),
                    ),
                  ),
                  if (saved)
                    Icon(
                      Icons.bookmark,
                      size: 19,
                      color: color.primary,
                      semanticLabel: words(context, 'Bookmark', 'ዕልባት'),
                    ),
                ],
              ),
              if (record.book != 3)
                Text(
                  '${record.chapterId} · ${record.chapter}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 9),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: excerpt.before),
                    TextSpan(
                      text: excerpt.hit,
                      style: TextStyle(
                        color: color.onPrimaryContainer,
                        backgroundColor: color.primaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextSpan(text: excerpt.after),
                  ],
                ),
                textDirection: excerpt.arabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                style: theme.textTheme.bodyLarge!.copyWith(
                  fontFamily: excerpt.arabic ? arabicScript.value : null,
                  fontSize: excerpt.arabic ? 21 : 16,
                  height: excerpt.arabic ? 1.75 : 1.52,
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chapters extends StatefulWidget {
  const _Chapters(this.map, this.selected);
  final Map<int, String> map;
  final int? selected;
  @override
  State<_Chapters> createState() => _ChaptersState();
}

class _ChaptersState extends State<_Chapters> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final entries = widget.map.entries
        .where(
          (e) =>
              q.isEmpty ||
              e.key.toString() == q ||
              reportSearch(e.value).contains(q),
        )
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: words(context, 'Search chapters', 'ምዕራፎችን ይፈልጉ'),
                ),
                onChanged: (v) => setState(() => q = reportSearch(v)),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  if (q.isEmpty)
                    ListTile(
                      title: Text(words(context, 'All chapters', 'ሁሉም ምዕራፎች')),
                      trailing: widget.selected == null
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.pop(context, -1),
                    ),
                  for (final e in entries)
                    ListTile(
                      leading: Text(e.key.toString()),
                      title: Text(e.value),
                      trailing: widget.selected == e.key
                          ? const Icon(Icons.check)
                          : null,
                      onTap: () => Navigator.pop(context, e.key),
                    ),
                  if (entries.isEmpty)
                    ListTile(
                      title: Text(
                        words(
                          context,
                          'No matching chapters',
                          'ተዛማጅ ምዕራፎች የሉም',
                        ),
                      ),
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
