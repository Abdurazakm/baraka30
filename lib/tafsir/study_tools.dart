import 'package:baraka30/services/interface_text.dart';
import 'controller.dart';
import 'package:flutter/material.dart';
import '../screens/azkar_screen.dart';
import 'models.dart';
import 'repository.dart';

class WordStudy extends StatefulWidget {
  const WordStudy({super.key, required this.repository, required this.ayah});
  final TafsirRepository repository;
  final Ayah ayah;
  @override
  State<WordStudy> createState() => _WordStudyState();
}

class _WordStudyState extends State<WordStudy> {
  late Future<List<WordDetail>> wordsFuture = widget.repository.words(
    widget.ayah,
  );
  late Future<List<String>> grammar = widget.repository.grammar(widget.ayah);
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final key = widget.ayah;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${t("Word study", "የቃላት ጥናት")} · ${key.surah}:${key.verse}',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          children: [
            Text(
              t('English meanings · Quran.com', 'የእንግሊዝኛ ትርጉም · Quran.com'),
              style: Theme.of(context).textTheme.labelLarge,
            ),
            FutureBuilder(
              future: wordsFuture,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => setState(
                      () => wordsFuture = widget.repository.words(key),
                    ),
                    child: Text(t('Retry words', 'ደግመው ይሞክሩ')),
                  );
                }
                if (!snapshot.hasData) return const LinearProgressIndicator();
                return Column(
                  children: [
                    for (final w in snapshot.requireData)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(w.meaning),
                        subtitle: Text(w.latin),
                        trailing: Text(
                          w.arabic,
                          style: const TextStyle(
                            fontFamily: 'Uthmanic',
                            fontSize: 28,
                          ),
                          textDirection: TextDirection.rtl,
                        ),
                      ),
                  ],
                );
              },
            ),
            const Divider(),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(t('Roots & grammar', 'ሥርና ሰዋስው')),
              subtitle: Text(
                interfaceText(
                  context,
                  "Quranic Arabic Corpus · mustafa0x · 6 MB",
                ),
              ),
              children: [
                Builder(
                  builder: (_) => FutureBuilder(
                    future: grammar,
                    builder: (ctx, snapshot) {
                      if (snapshot.hasError) {
                        return TextButton(
                          onPressed: () => setState(
                            () => grammar = widget.repository.grammar(key),
                          ),
                          child: Text(t('Retry', 'ደግመው ይሞክሩ')),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const LinearProgressIndicator();
                      }
                      return Column(
                        children: [
                          for (final line in snapshot.requireData)
                            if (line.split('\t') case [
                              _,
                              final String token,
                              final String type,
                              final String features,
                            ])
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  token,
                                  textDirection: TextDirection.rtl,
                                  style: const TextStyle(
                                    fontFamily: 'Uthmanic',
                                    fontSize: 26,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    type,
                                    ...features.split('|'),
                                  ].map(grammarLabel).join(' · '),
                                ),
                              ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
            Text(
              t(
                'Study preview · Independent review pending',
                'የሙከራ ስሪት · ግምገማ ይጠበቃል',
              ),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

String grammarLabel(String tag) =>
    const {
      'N': 'Noun',
      'V': 'Verb',
      'P': 'Particle',
      'PN': 'Proper noun',
      'DET': 'Article',
      'PREF': 'Prefix',
      'SUFF': 'Suffix',
      'GEN': 'Genitive',
      'NOM': 'Nominative',
      'ACC': 'Accusative',
      'ADJ': 'Adjective',
      'PRON': 'Pronoun',
      'IMPF': 'Imperfect',
      'PERF': 'Perfect',
      'CONJ': 'Conjunction',
      'M': 'Masculine',
      'F': 'Feminine',
      'MS': 'Masculine singular',
      'FS': 'Feminine singular',
    }[tag] ??
    tag
        .replaceFirst('ROOT:', 'Root ')
        .replaceFirst('LEM:', 'Lemma ')
        .replaceFirst('VF:', 'Verb form ');

class StudyComparison extends StatefulWidget {
  const StudyComparison({
    super.key,
    required this.reading,
    required this.repository,
    required this.ayah,
    required this.catalog,
    required this.size,
  });
  final Reading reading;
  final TafsirRepository repository;
  final Ayah ayah;
  final List<Edition> catalog;
  final double size;
  @override
  State<StudyComparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<StudyComparison> {
  late final choices =
      widget.catalog.where((e) => e != widget.reading.edition).toList()
        ..sort((a, b) => rank(a).compareTo(rank(b)));
  int rank(Edition e) =>
      (e.work == widget.reading.edition.work ? 2 : 0) +
      (e.language == widget.reading.edition.language ? 0 : 1);
  late final second = StudyController(
    widget.repository,
    widget.ayah,
    widget.reading.edition.language,
    ownsRepository: false,
  )..catalog = choices;
  @override
  void initState() {
    super.initState();
    second.load(scholar: choices.first.work);
  }

  @override
  void dispose() {
    second.dispose();
    super.dispose();
  }

  String filter = '';
  Widget pane(Reading reading) {
    final rows = reading.paragraphs
        .where((p) => filter.isEmpty || searchKey(p).contains(filter))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Text(
            '${reading.edition.work} · ${reading.edition.label}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        Expanded(
          child: rows.isEmpty
              ? Center(child: Text(words(context, 'No matches', 'አልተገኘም')))
              : ListView.builder(
                  key: ValueKey((reading.edition.slug, filter)),
                  primary: false,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: rows.length,
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: SelectableText(
                      rows[i],
                      textDirection: reading.edition.rtl
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      style: TextStyle(
                        height: 1.75,
                        fontSize: widget.size,
                        fontFamily: reading.edition.language == 'arabic'
                            ? 'Uthmanic'
                            : null,
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    return Scaffold(
      appBar: AppBar(title: Text(t('Compare Tafsir', 'ተፍሲር አወዳድር'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: TextField(
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search),
                  hintText: t('Find paragraphs', 'አንቀጾችን ፈልግ'),
                ),
                onChanged: (v) => setState(() => filter = searchKey(v)),
              ),
            ),
            Expanded(
              child: Flex(
                direction: wide ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(child: pane(widget.reading)),
                  if (wide) const VerticalDivider() else const Divider(),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: second,
                      builder: (context, _) {
                        final reading = second.selected;
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: DropdownButton<String>(
                                      isExpanded: true,
                                      value: second.work,
                                      items: [
                                        for (final work in second.works)
                                          DropdownMenuItem(
                                            value: work,
                                            child: Text(
                                              work,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (work) {
                                        if (work != null) {
                                          second.load(scholar: work);
                                        }
                                      },
                                    ),
                                  ),
                                  if (second.available.length > 1)
                                    PopupMenuButton<Reading>(
                                      icon: const Icon(Icons.language),
                                      tooltip: t('Languages', 'ቋንቋዎች'),
                                      onSelected: second.choose,
                                      itemBuilder: (_) => [
                                        for (final r in second.available)
                                          PopupMenuItem(
                                            value: r,
                                            child: Text(
                                              '${r.edition.label} · ${r.edition.title}',
                                            ),
                                          ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                            if (second.loading) const LinearProgressIndicator(),
                            if (reading != null)
                              Expanded(child: pane(reading))
                            else if (!second.loading)
                              Expanded(
                                child: Center(
                                  child: second.failed
                                      ? TextButton(
                                          onPressed: () => second.load(),
                                          child: Text(t('Retry', 'እንደገና ሞክር')),
                                        )
                                      : Text(
                                          t(
                                            'No entry for this verse',
                                            'ለዚህ አንቀጽ ተፍሲር የለም።',
                                          ),
                                        ),
                                ),
                              ),
                          ],
                        );
                      },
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
