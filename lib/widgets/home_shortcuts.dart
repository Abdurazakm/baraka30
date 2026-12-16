import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/azkar_screen.dart';
import 'app_tool.dart';
import 'collection_cards.dart';

const shortcutKey = 'home.shortcuts.v1';
const defaultShortcuts = ['/qibla', '/alerts', '/dhikr', '/listen'];

List<String> visibleShortcuts(List<String>? saved, Iterable<AppTool> tools) {
  final available = tools.map((tool) => tool.shortcutId).toSet();
  return (saved ?? defaultShortcuts).where(available.contains).toSet().toList();
}

class HomeShortcuts extends StatefulWidget {
  const HomeShortcuts({
    super.key,
    required this.prefs,
    required this.tools,
    this.showCollections = false,
  });
  final bool showCollections;
  final SharedPreferences prefs;
  final List<AppTool> tools;

  @override
  State<HomeShortcuts> createState() => _HomeShortcutsState();
}

class _HomeShortcutsState extends State<HomeShortcuts> {
  Future<void> _edit(List<String> selected) async {
    final result = await Navigator.push<List<String>>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            FeatureDirectory(tools: widget.tools, selected: selected),
      ),
    );
    if (result == null || !mounted) return;
    final ok = await widget.prefs.setStringList(shortcutKey, result);
    if (!mounted) return;
    if (ok) {
      setState(() {});
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            words(context, 'Could not save shortcuts', 'አቋራጮችን ማስቀመጥ አልተቻለም'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byId = {for (final tool in widget.tools) tool.shortcutId: tool};
    final selected = visibleShortcuts(
      widget.prefs.getStringList(shortcutKey),
      widget.tools,
    );
    final collections = [
      for (final tool in widget.tools)
        if (tool.collection != null && !selected.contains(tool.shortcutId))
          tool,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                words(context, 'Shortcuts', 'አቋራጮች'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => _edit(selected),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: Text(
                    words(context, 'Edit shortcuts', 'አቋራጮችን ያስተካክሉ'),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (selected.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
              final width = constraints.maxWidth / scale;
              final columns = width >= 280 ? 4 : (width >= 152 ? 2 : 1);
              return Wrap(
                alignment: WrapAlignment.start,
                runSpacing: 8,
                children: [
                  for (final id in selected)
                    SizedBox(
                      width: constraints.maxWidth / columns,
                      child: _ShortcutTile(tool: byId[id]!),
                    ),
                ],
              );
            },
          ),
        if (widget.showCollections && collections.isNotEmpty) ...[
          const SizedBox(height: 12),
          CollectionCards(tools: collections),
        ],
      ],
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.tool});
  final AppTool tool;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: InkWell(
        onTap: tool.open,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Column(
            children: [
              _ToolIcon(tool, size: 50),
              const SizedBox(height: 7),
              Text(
                tool.collection?.name ?? tool.title,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontSize: 13,
                  height: 1.25,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon(this.tool, {this.size = 40});
  final AppTool tool;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final color = switch (tool.id) {
      'alerts' => colors.tertiary,
      'dhikr' => dark ? const Color(0xffcbb7ff) : const Color(0xff7145ad),
      _ => switch (tool.group) {
        ToolGroup.worship =>
          dark ? const Color(0xff78decf) : const Color(0xff006c60),
        ToolGroup.learn => colors.tertiary,
        ToolGroup.daily => colors.secondary,
        ToolGroup.quran || ToolGroup.settings => colors.primary,
      },
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: dark ? .16 : .11),
          colors.surfaceContainerLow,
        ),
        borderRadius: BorderRadius.circular(size * .34),
      ),
      child: Icon(tool.icon, color: color, size: size * .54),
    );
  }
}

// Browsing and choosing shortcuts use the same searchable list. Return the
// selection to Home first so a tab switch never leaves the directory on top.
class FeatureDirectory extends StatefulWidget {
  const FeatureDirectory({super.key, required this.tools, this.selected});
  final List<AppTool> tools;
  final List<String>? selected;

  @override
  State<FeatureDirectory> createState() => _FeatureDirectoryState();
}

class _FeatureDirectoryState extends State<FeatureDirectory> {
  final _search = TextEditingController();
  late final _draft = widget.selected?.toList();
  final _scroll = ScrollController();
  ToolGroup? _group;

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _filter(String value) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() => _group = null);
  }

  Widget _categories() {
    String t(String en, String am) => words(context, en, am);
    final labels = {
      ToolGroup.worship: t('Prayer', 'ሰላት'),
      ToolGroup.quran: t('Quran', 'ቁርአን'),
      ToolGroup.learn: t('Study', 'ጥናት'),
      ToolGroup.daily: t('Daily', 'ዕለታዊ'),
      ToolGroup.settings: t('Settings', 'ቅንብሮች'),
    };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
        final columns = (box.maxWidth / (64 * scale)).floor().clamp(1, 5);
        return Wrap(
          children: [
            for (final MapEntry(key: group, value: label) in labels.entries)
              SizedBox(
                width: box.maxWidth / columns,
                child: Semantics(
                  selected: group == _group,
                  child: TextButton(
                    onPressed: () =>
                        setState(() => _group = group == _group ? null : group),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      foregroundColor: group == _group
                          ? colors.onPrimaryContainer
                          : colors.primary,
                      backgroundColor: group == _group
                          ? colors.primaryContainer
                          : null,
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontSize: 13,
                      ),
                    ),
                    child: Text(label, textAlign: TextAlign.center),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _item(AppTool tool) {
    final draft = _draft;
    final id = tool.shortcutId;
    if (draft == null) {
      return ListTile(
        key: ValueKey(id),
        leading: _ToolIcon(tool),
        title: Text(tool.collection?.name ?? tool.title),
        subtitle: tool.collection == null
            ? null
            : Text(tool.collection!.detail),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.pop(context, tool),
      );
    }
    final index = draft.indexOf(id);
    final large =
        MediaQuery.textScalerOf(context).scale(16) > 21 ||
        MediaQuery.sizeOf(context).width < 360;
    return Flex(
      key: ValueKey(id),
      direction: large ? Axis.vertical : Axis.horizontal,
      crossAxisAlignment: large
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.center,
      children: [
        Builder(
          builder: (context) {
            final box = CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              title: Text(tool.collection?.name ?? tool.title),
              value: index >= 0,
              onChanged: (checked) => setState(() {
                if (checked == true) {
                  draft.add(id);
                } else {
                  draft.remove(id);
                }
              }),
            );
            return large ? box : Expanded(child: box);
          },
        ),
        if (index >= 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              for (final delta in [-1, 1])
                IconButton(
                  tooltip: delta < 0
                      ? words(context, 'Move up', 'ወደ ላይ')
                      : words(context, 'Move down', 'ወደ ታች'),
                  icon: Icon(
                    delta < 0 ? Icons.arrow_upward : Icons.arrow_downward,
                  ),
                  onPressed: index + delta < 0 || index + delta >= draft.length
                      ? null
                      : () => setState(() {
                          draft.removeAt(index);
                          draft.insert(index + delta, id);
                        }),
                ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String t(String en, String am) => words(context, en, am);
    final draft = _draft;
    final query = _search.text.trim().toLowerCase();
    final matches = widget.tools.where((tool) => tool.matches(query)).toList();
    final featured = [
      if (draft == null &&
          query.isEmpty &&
          (_group == null || _group == ToolGroup.learn))
        for (final tool in matches)
          if (tool.collection != null) tool,
    ];
    final groups = <String, List<AppTool>>{
      if (draft != null && query.isEmpty)
        t('On Home', 'በመነሻ ገጽ'): [
          for (final id in draft)
            widget.tools.firstWhere((e) => e.shortcutId == id),
        ],
      for (final group in ToolGroup.values)
        if (_group == null || group == _group)
          group.label(context): [
            for (final tool in matches)
              if (tool.group == group &&
                  !featured.contains(tool) &&
                  (query.isNotEmpty ||
                      draft == null ||
                      !draft.contains(tool.shortcutId)))
                tool,
          ],
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          draft == null
              ? t('All features', 'ሁሉም ባህሪያት')
              : t('Home shortcuts', 'የመነሻ አቋራጮች'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                  child: TextField(
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: t('Find a feature', 'መሣሪያ ፈልግ'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: t('Clear search', 'ፍለጋ አጽዳ'),
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                _filter('');
                              },
                            ),
                    ),
                    onChanged: _filter,
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scroll,
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    children: [
                      if (draft == null && query.isEmpty) _categories(),
                      if (featured.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 10),
                          child: CollectionCards(
                            tools: featured,
                            onOpen: (tool) => Navigator.pop(context, tool),
                          ),
                        ),
                      if (matches.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Text(
                            t('No matches', 'ምንም አልተገኘም'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      if (draft != null && query.isEmpty)
                        Text(
                          t(
                            'Select what to show. Use the arrows to change the order.',
                            'የሚታዩትን ይምረጡ። ቅደም ተከተሉን በቀስቶቹ ይቀይሩ።',
                          ),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      for (final group in groups.entries)
                        if (group.value.isNotEmpty) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Semantics(
                                    header: true,
                                    child: Text(
                                      group.key,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                  ),
                                ),
                                if (_group != null)
                                  Flexible(
                                    child: Align(
                                      alignment: AlignmentDirectional.centerEnd,
                                      child: TextButton(
                                        onPressed: () =>
                                            setState(() => _group = null),
                                        child: Text(t('Show all', 'ሁሉንም አሳይ')),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                for (final (i, tool)
                                    in group.value.indexed) ...[
                                  if (i > 0)
                                    Divider(
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                      color: theme.colorScheme.outlineVariant,
                                    ),
                                  _item(tool),
                                ],
                              ],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
                if (draft != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 6,
                      children: [
                        TextButton(
                          onPressed: () {
                            draft
                              ..clear()
                              ..addAll(visibleShortcuts(null, widget.tools));
                            _search.clear();
                            _filter('');
                          },
                          child: Text(t('Reset', 'መልስ')),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(t('Cancel', 'ይቅር')),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, draft),
                          child: Text(t('Save', 'አስቀምጥ')),
                        ),
                      ],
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
