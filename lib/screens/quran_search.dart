import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/quran_finder.dart';
import 'azkar_screen.dart' show words;

String languageLabel(QuranLanguage language) =>
    language == QuranLanguage.amharic ? 'አማርኛ' : language.value;
bool rtlMeaning(QuranLanguage language) =>
    language.isRTL && language != QuranLanguage.bengali;

Future<QuranLanguage?> chooseStudyLanguage(
  BuildContext context,
  QuranLanguage selected,
) {
  String filter = '';
  String t(String e, String a) => words(context, e, a);
  return showModalBottomSheet<QuranLanguage>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final choices =
            {
                  selected,
                  QuranLanguage.english,
                  QuranLanguage.amharic,
                  ...QuranLanguage.values,
                }
                .where(
                  (l) => '${l.value} ${languageLabel(l)}'
                      .toLowerCase()
                      .contains(filter),
                )
                .toList();
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * .68,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: TextField(
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.translate),
                      hintText: t('Find a language', 'ቋንቋ ፈልግ'),
                    ),
                    onChanged: (v) =>
                        update(() => filter = v.trim().toLowerCase()),
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: choices.length,
                    itemBuilder: (_, i) {
                      final l = choices[i];
                      return ListTile(
                        title: Text(languageLabel(l)),
                        selected: l == selected,
                        trailing: l == selected
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => Navigator.pop(ctx, l),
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
}

typedef SearchChoice = ({QuranHit hit, StudyText text});

class QuranSearch extends StatefulWidget {
  const QuranSearch({
    super.key,
    required this.text,
    required this.prefs,
    this.initial = '',
    this.initialScope = Lookup.any,
    this.onQuery,
  });
  final StudyText text;
  final SharedPreferences prefs;
  final String initial;
  final Lookup initialScope;
  final void Function(String, Lookup)? onQuery;
  @override
  State<QuranSearch> createState() => _QuranSearchState();
}

class _QuranSearchState extends State<QuranSearch> {
  late final field = TextEditingController(text: widget.initial);
  late Lookup scope = widget.initialScope;
  late StudyText selected = widget.text;
  QuranFinder? finder;
  List<QuranHit> hits = [];
  List<String> speech = [];
  Timer? debounce;
  int token = 0;
  bool busy = true, listening = false;
  String? problem;
  String t(String en, String am) => words(context, en, am);
  @override
  void initState() {
    super.initState();
    load(selected.language);
  }

  Future<void> load(QuranLanguage lang) async {
    final request = ++token;
    setState(() {
      busy = true;
      problem = null;
      finder = null;
      hits = [];
    });
    try {
      final text = lang == widget.text.language
          ? widget.text
          : await StudyText.open(lang);
      if (!mounted || request != token) return;
      selected = text;
      final result = await QuranFinder.build(
        text,
        cancelled: () => !mounted || token != request,
      );
      if (!mounted || request != token || result == null) return;
      finder = result;
      busy = false;
      run();
    } catch (_) {
      if (mounted && token == request) {
        setState(() {
          busy = false;
          problem = t(
            'Could not load the selected translation.',
            'የተመረጠውን ትርጉም መጫን አልተቻለም።',
          );
        });
      }
    }
  }

  void run() {
    debounce?.cancel();
    final q = field.text.trim();
    final list = speech.isNotEmpty
        ? finder?.recited(speech)
        : finder?.find(
            q,
            scope,
            note: (key) => widget.prefs.getString('note.$key'),
          );
    widget.onQuery?.call(q, scope);
    setState(() => hits = list ?? []);
  }

  Future<void> voice() async {
    if (listening) return;
    FocusScope.of(context).unfocus();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('Recite a few words', 'ጥቂት ቃላት ያንብቡ')),
        content: Text(
          t(
            'Recite in Arabic. Android’s speech service may process audio online. Baraka searches the returned words on this device and does not save a recording.',
            'በዐረብኛ ያንብቡ። የAndroid የድምፅ አገልግሎት በይነመረብ ሊጠቀም ይችላል። Baraka ድምፅ አያስቀምጥም።',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Start', 'ጀምር')),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    setState(() => listening = true);
    try {
      final result = await const MethodChannel(
        'baraka30/reader',
      ).invokeListMethod<String>('reciteSearch');
      if (!mounted || result == null) return;
      if (result.isEmpty) throw const FormatException();
      speech = result;
      field.value = TextEditingValue(
        text: result.first,
        selection: TextSelection.collapsed(offset: result.first.length),
      );
      scope = Lookup.arabic;
      run();
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Arabic voice input unavailable. Try again or type the words.',
                'የዐረብኛ ድምፅ ፍለጋ አይገኝም። ቃላቱን ይጻፉ።',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  @override
  void dispose() {
    token++;
    debounce?.cancel();
    field.dispose();
    super.dispose();
  }

  Widget snippet(QuranHit hit) {
    final body = hit.text;
    final span = hit.span;
    final rtl =
        hit.arabic ||
        (hit.kind == Lookup.translated && rtlMeaning(selected.language));
    final style = TextStyle(
      fontSize: hit.arabic ? 22 : 16,
      fontFamily: hit.arabic ? 'Uthmanic' : null,
      height: 1.7,
    );
    final color = Theme.of(context).colorScheme;
    if (span == null) {
      return Text(
        body,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        style: style,
      );
    }
    final (start, end) = span;
    final prefix = body.substring(0, start).split(' ');
    final before = prefix.length <= 5
        ? body.substring(0, start)
        : '… ${prefix.skip(prefix.length - 5).join(' ')}';
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(
            text: body.substring(start, end),
            style: TextStyle(
              backgroundColor: color.secondaryContainer,
              color: color.onSecondaryContainer,
            ),
          ),
          TextSpan(text: body.substring(end)),
        ],
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      style: style,
      maxLines: 4,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scopes = {
      Lookup.any: t('All', 'ሁሉም'),
      Lookup.exact: t('Exact Arabic', 'ትክክለኛ ዐረብኛ'),
      Lookup.arabic: t('Arabic', 'ዐረብኛ'),
      Lookup.translated: languageLabel(selected.language),
      Lookup.notes: t('Notes', 'ማስታወሻዎች'),
    };
    final query = field.text.trim();
    final rtl = RegExp('[ء-ي]').hasMatch(query);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Search all surahs', 'ሁሉንም ሱራዎች ፈልግ')),
        actions: [
          IconButton(
            tooltip: t('Search language', 'የፍለጋ ቋንቋ'),
            icon: const Icon(Icons.translate),
            onPressed: () async {
              final lang = await chooseStudyLanguage(
                context,
                selected.language,
              );
              if (!mounted || lang == null) return;
              scope = Lookup.translated;
              speech = [];
              if (lang != selected.language || problem != null) {
                await load(lang);
              } else {
                run();
              }
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
                  child: TextField(
                    controller: field,
                    autofocus: query.isEmpty,
                    textInputAction: TextInputAction.search,
                    enableIMEPersonalizedLearning: false,
                    enableSuggestions: false,
                    autocorrect: false,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    decoration: InputDecoration(
                      filled: true,
                      hintText: t('Words or 2:255', 'ቃላት ወይም 2:255'),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (query.isNotEmpty)
                            IconButton(
                              tooltip: MaterialLocalizations.of(
                                context,
                              ).deleteButtonTooltip,
                              onPressed: () {
                                speech = [];
                                field.clear();
                                run();
                              },
                              icon: const Icon(Icons.close),
                            ),
                          IconButton(
                            tooltip: t('Search by recitation', 'በድምፅ ፈልግ'),
                            onPressed: listening ? null : voice,
                            icon: const Icon(Icons.mic_none_rounded),
                          ),
                        ],
                      ),
                    ),
                    onSubmitted: (_) => run(),
                    onChanged: (_) {
                      speech = [];
                      debounce?.cancel();
                      setState(() => hits = []);
                      debounce = Timer(const Duration(milliseconds: 160), run);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
                  child: Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      for (final e in scopes.entries)
                        ChoiceChip(
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 5,
                          ),
                          labelPadding: const EdgeInsets.symmetric(
                            horizontal: 4,
                          ),
                          label: Text(
                            e.value,
                            style: const TextStyle(fontSize: 13),
                          ),
                          selected: scope == e.key,
                          onSelected: (_) {
                            scope = e.key;
                            speech = [];
                            run();
                          },
                        ),
                    ],
                  ),
                ),
                if (busy || listening)
                  const LinearProgressIndicator(minHeight: 2),
                Expanded(
                  child: problem != null
                      ? Center(
                          child: TextButton(
                            onPressed: () => load(selected.language),
                            child: Text(problem!),
                          ),
                        )
                      : query.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(24),
                          children: [
                            Text(
                              scope == Lookup.exact
                                  ? t(
                                      'Match whole Arabic words in order. Vowel marks are optional.',
                                      'ሙሉ የዐረብኛ ቃላትን በቅደም ተከተል ይጻፉ።',
                                    )
                                  : t(
                                      interfaceText(
                                        context,
                                        "Search Arabic, {v0} or your notes. Tap the microphone to recite.",
                                        [languageLabel(selected.language)],
                                      ),
                                      'በዐረብኛ፣ በትርጉም ወይም በማስታወሻ ይፈልጉ። በድምፅ ለመፈለግ ማይክ ይጫኑ።',
                                    ),
                              style: Theme.of(
                                context,
                              ).textTheme.bodyLarge?.copyWith(height: 1.6),
                            ),
                          ],
                        )
                      : busy
                      ? const SizedBox()
                      : hits.isEmpty
                      ? Center(
                          child: Text(
                            t(
                              'No matches. Try fewer words.',
                              'ውጤት የለም። በጥቂት ቃላት ይሞክሩ።',
                            ),
                          ),
                        )
                      : ListView.separated(
                          key: ValueKey((scope, query, selected.language)),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: hits.length + 1,
                          separatorBuilder: (_, i) => i == 0
                              ? const SizedBox()
                              : const Divider(height: 1),
                          itemBuilder: (_, i) {
                            if (i == 0) {
                              return Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  '${hits.length} ${hits.first.possible ? t("possible matches", "ሊሆኑ የሚችሉ ውጤቶች") : t("matches", "ውጤቶች")}',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              );
                            }
                            final hit = hits[i - 1];
                            return ListTile(
                              key: ValueKey('hit-${address(hit.ref)}'),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                              title: Text(
                                '${surahTitle(context, Quran.getSurah(hit.ref.$1))}  ·  ${address(hit.ref)}${hit.kind == Lookup.notes ? '  ·  ${t("Note", "ማስታወሻ")}' : ''}',
                                style: Theme.of(context).textTheme.titleSmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                    ),
                              ),
                              subtitle: snippet(hit),
                              onTap: () => Navigator.pop(context, (
                                hit: hit,
                                text: selected,
                              )),
                            );
                          },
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
