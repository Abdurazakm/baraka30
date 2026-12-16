import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../screens/azkar_screen.dart';
import 'data/library.dart';
import 'visuals.dart';
import 'reader.dart';
import 'reading_type.dart';
import 'daily_sessions.dart';
import 'entry_actions.dart';
import 'feelings.dart';

class AdhkarHomeScreen extends StatefulWidget {
  const AdhkarHomeScreen({super.key});
  @override
  State<AdhkarHomeScreen> createState() => _Hub();
}

class _Hub extends State<AdhkarHomeScreen> {
  late Future<AdhkarRepository> library = load();
  late ReadingStore store;
  final input = TextEditingController();
  String q = '', filter = 'All';
  String? folder;
  Future<AdhkarRepository> load() async {
    store = ReadingStore(await SharedPreferences.getInstance());
    return AdhkarRepository.load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void reset() {
    input.clear();
    setState(() {
      q = '';
      filter = 'All';
      folder = null;
    });
  }

  Future<void> open(AdhkarCategory c, [Entry? e]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AdhkarDetailScreen(category: c, store: store, initial: e),
      ),
    );
    if (mounted) {
      setState(() {
        if (folder != null &&
            !AdhkarFolders(store.prefs).all.containsKey(folder)) {
          folder = null;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(interfaceText(context, "Adhkar & duas")),
        actions: [
          IconButton(
            tooltip: interfaceText(context, "Personal routines"),
            icon: const Icon(Icons.checklist_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AzkarScreen()),
            ),
          ),
          IconButton(
            tooltip: interfaceText(context, "Open Tasbih"),
            icon: const Icon(Icons.blur_circular_rounded),
            onPressed: () => Navigator.pushNamed(context, '/dhikr'),
          ),
          IconButton(
            tooltip: interfaceText(context, "Sources & credits"),
            icon: const Icon(Icons.info_outline),
            onPressed: () => credits(context),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<AdhkarRepository>(
          future: library,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => library = load()),
                  child: Text(
                    interfaceText(context, "Library could not load. Try again"),
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snapshot.data!.categories;
            final bedtime = all.firstWhere((c) => c.id == 28);
            final storedFolders = AdhkarFolders(store.prefs).read();
            final folders = storedFolders ?? const <String, List<String>>{};
            final saved = folder == null
                ? store.favorites
                : (folders[folder] ?? []).toSet();
            final browsing = q.isEmpty && filter != 'Favorites';
            final cards = <AdhkarCategory>[];
            final matches =
                <({AdhkarCategory c, Entry? e, SearchText? field})>[];
            final seen = <String>{};
            for (final c in [
              all[132],
              all[133],
              ...all.take(132),
              ...all.skip(134),
            ]) {
              if (filter == 'Morning & evening' &&
                  ![27, 133, 134].contains(c.id)) {
                continue;
              }
              if (!['Favorites', 'All', 'Morning & evening'].contains(filter) &&
                  c.group != filter) {
                continue;
              }
              if (browsing) {
                if (filter == 'All' && c == bedtime) continue;
                if (c.id != 133 && c.id != 134) cards.add(c);
                continue;
              }
              final title = [
                SearchText(interfaceText(context, c.title)),
                ...c.terms,
              ].where((x) => x.match(q) != null).firstOrNull;
              if (title != null && filter != 'Favorites') {
                matches.add((c: c, e: null, field: title));
              }
              if ((c.id == 133 || c.id == 134 || c.id == 135) &&
                  filter != 'Morning & evening') {
                continue;
              }
              for (final e in c.entries) {
                if (filter == 'Favorites' && !saved.contains(e.id)) {
                  continue;
                }
                final hit = q.isEmpty
                    ? null
                    : e.fields.where((x) => x.match(q) != null).firstOrNull;
                if (q.isNotEmpty &&
                    hit == null &&
                    (filter != 'Favorites' || title == null)) {
                  continue;
                }
                if (seen.add(e.id)) {
                  matches.add((
                    c: c,
                    e: e,
                    field: hit ?? title ?? e.fields.first,
                  ));
                }
              }
            }
            final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
            final tiny =
                MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom <
                400;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                  child: TextField(
                    controller: input,
                    onChanged: (x) =>
                        setState(() => q = SearchText(x.trim()).text),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: interfaceText(
                        context,
                        "Search duas or occasions",
                      ),
                      filled: true,
                      suffixIcon: input.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: interfaceText(context, "Clear search"),
                              onPressed: () {
                                input.clear();
                                setState(() => q = '');
                              },
                              icon: const Icon(Icons.close),
                            ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (!tiny)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        for (final f in [
                          'All',
                          'Favorites',
                          'Morning & evening',
                          'Prayer',
                          'Home & food',
                          'Protection',
                          'Daily',
                          'Travel & nature',
                          'Family & life',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 7),
                            child: ChoiceChip(
                              label: Text(interfaceText(context, f)),
                              selected: filter == f,
                              onSelected: (_) => setState(() {
                                filter = f;
                                folder = null;
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                Expanded(
                  child: CustomScrollView(
                    key: ValueKey((filter, q, folder)),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      if (filter == 'Favorites' && storedFolders == null)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              interfaceText(
                                context,
                                "Saved folders could not be opened. Your bookmarks are still available.",
                              ),
                            ),
                          ),
                        ),
                      if (filter == 'Favorites' && folders.isNotEmpty)
                        SliverToBoxAdapter(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 6,
                            ),
                            child: Row(
                              children: [
                                for (final name in <String?>[
                                  null,
                                  ...folders.keys,
                                ])
                                  Padding(
                                    padding: const EdgeInsetsDirectional.only(
                                      end: 8,
                                    ),
                                    child: ChoiceChip(
                                      avatar: Icon(
                                        name == null
                                            ? Icons.bookmark_border
                                            : Icons.folder_outlined,
                                        size: 18,
                                      ),
                                      label: Text(
                                        name ??
                                            interfaceText(context, 'Bookmarks'),
                                      ),
                                      selected: folder == name,
                                      onSelected: (_) =>
                                          setState(() => folder = name),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (browsing) ...[
                        if (filter == 'All' || filter == 'Morning & evening')
                          SliverToBoxAdapter(
                            child: DailySessions(
                              store: store,
                              sessions: [all[132], all[133]],
                              bedtime: filter == 'All' ? bedtime : null,
                              open: (c) {
                                if (c == bedtime) {
                                  open(c);
                                  return;
                                }
                                final now = DateTime.now();
                                final first = c.entries
                                    .where((e) => !store.complete(c, e, now))
                                    .firstOrNull;
                                final resume = c.entries[store.resume(c, now)];
                                open(
                                  c,
                                  store.complete(c, resume, now)
                                      ? first ?? c.entries.first
                                      : resume,
                                );
                              },
                            ),
                          ),
                        if (filter == 'All')
                          SliverToBoxAdapter(
                            child: FeelingsCard(categories: all, open: open),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                          sliver: SliverToBoxAdapter(
                            child: Text(
                              filter == 'All'
                                  ? interfaceText(
                                      context,
                                      "Hisn al-Muslim · 132 chapters + daily picks",
                                    )
                                  : '${interfaceText(context, filter)} · ${cards.length + (filter == "Morning & evening" ? 2 : 0)}',
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 30),
                          sliver: SliverGrid.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount:
                                      scale > 1.35 ||
                                          MediaQuery.sizeOf(context).width < 350
                                      ? 1
                                      : MediaQuery.sizeOf(context).width >= 720
                                      ? 4
                                      : 2,
                                  mainAxisSpacing: 12,
                                  crossAxisSpacing: 12,
                                  mainAxisExtent: 110 + 73 * scale,
                                ),
                            itemCount: cards.length,
                            itemBuilder: (ctx, i) {
                              final c = cards[i];
                              return Card(
                                margin: EdgeInsets.zero,
                                clipBehavior: Clip.antiAlias,
                                elevation: 0,
                                child: InkWell(
                                  onTap: () => open(c),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        height: 98,
                                        child: AdhkarScene(c),
                                      ),
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            12,
                                            6,
                                            10,
                                            7,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Align(
                                                  alignment:
                                                      Alignment.centerLeft,
                                                  child: Text(
                                                    interfaceText(
                                                      context,
                                                      c.title,
                                                    ),
                                                    style: theme
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ),
                                              DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: theme
                                                      .colorScheme
                                                      .secondaryContainer,
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 2,
                                                      ),
                                                  child: Text(
                                                    (c.id == 133 || c.id == 134)
                                                        ? interfaceText(
                                                            context,
                                                            "{v0} / {v1} today",
                                                            [
                                                              store.completed(
                                                                c,
                                                                DateTime.now(),
                                                              ),
                                                              c.entries.length,
                                                            ],
                                                          )
                                                        : c.entries.length == 1
                                                        ? interfaceText(
                                                            context,
                                                            '1 entry',
                                                          )
                                                        : interfaceText(
                                                            context,
                                                            '{v0} entries',
                                                            [c.entries.length],
                                                          ),
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: theme
                                                              .colorScheme
                                                              .onSecondaryContainer,
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ] else if (matches.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(30),
                            child: Column(
                              children: [
                                Icon(
                                  filter == 'Favorites'
                                      ? Icons.bookmark_outline
                                      : Icons.search_off,
                                  size: 44,
                                ),
                                Text(
                                  filter == 'Favorites' && q.isEmpty
                                      ? folder == null
                                            ? interfaceText(
                                                context,
                                                'Bookmark an entry or choose Save to folder in the reader.',
                                              )
                                            : interfaceText(
                                                context,
                                                'This folder is empty. Choose Save to folder in the reader.',
                                              )
                                      : interfaceText(
                                          context,
                                          "No results. Try rain, food or mosque.",
                                        ),
                                  textAlign: TextAlign.center,
                                ),
                                TextButton(
                                  onPressed: reset,
                                  child: Text(
                                    interfaceText(context, "Browse all"),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        SliverList.builder(
                          itemCount: matches.length,
                          itemBuilder: (ctx, i) {
                            final m = matches[i];
                            return ListTile(
                              onTap: () => open(m.c, m.e),
                              leading: SizedBox(
                                width: 62,
                                height: 54,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: AdhkarScene(m.c),
                                ),
                              ),
                              title: Text(
                                m.e == null
                                    ? interfaceText(context, m.c.title)
                                    : '${interfaceText(context, m.c.title)} · ${m.e!.reference}',
                                style: theme.textTheme.titleSmall,
                              ),
                              subtitle: _Excerpt(
                                m.field!,
                                q,
                                AdhkarType(store.prefs),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                            );
                          },
                        ),
                    ],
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

class _Excerpt extends StatelessWidget {
  final SearchText field;
  final String query;
  final AdhkarType type;
  const _Excerpt(this.field, this.query, this.type);
  @override
  Widget build(BuildContext context) {
    final text = field.original;
    final rtl = AdhkarType.isArabic(text);
    final direction = rtl ? TextDirection.rtl : TextDirection.ltr;
    final style = rtl
        ? type.arabic(context, fontSize: (type.size * .75).clamp(20.0, 30.0))
        : type.body(context).copyWith(fontSize: type.bodySize - 1);
    final hit = field.match(query);
    if (hit == null) {
      return Text(
        text,
        textDirection: direction,
        style: style,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }
    final i = hit.$1, j = hit.$2;
    // Keep Arabic vowel marks with their base letters at the start of a snippet.
    final start = i > 19 ? text.indexOf(' ', i - 18) : -1;
    final first = start >= 0 && start < i ? start + 1 : 0;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: (first > 0 ? '…' : '') + text.substring(first, i)),
          TextSpan(
            text: text.substring(i, j),
            style: TextStyle(
              backgroundColor: Color(0xffffdc87),
              color: Color(0xff30240a),
              fontWeight: rtl ? FontWeight.normal : FontWeight.bold,
            ),
          ),
          TextSpan(text: text.substring(j)),
        ],
      ),
      style: style,
      textDirection: direction,
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}
