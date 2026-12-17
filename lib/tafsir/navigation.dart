import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../screens/azkar_screen.dart' show words;
import 'controller.dart';
import 'models.dart';

enum StudySection {
  meaning('Core meaning & context', 'ትርጉምና አውድ', Icons.lightbulb_outline),
  revelation('Asbab al-Nuzul', 'የወረደበት ምክንያት', Icons.history_edu_outlined),
  tafsir('Primary Tafsir', 'ዋና ተፍሲር', Icons.menu_book_outlined),
  scholars('Scholars & commentary', 'የሊቃውንት ማብራሪያ', Icons.school_outlined),
  hadith('Hadith & reports', 'ሐዲሶች', Icons.format_quote_outlined),
  related('Related Quran verses', 'ተዛማጅ አንቀጾች', Icons.hub_outlined),
  lessons('Lessons & practice', 'ትምህርትና ተግባር', Icons.spa_outlined);

  const StudySection(this.en, this.am, this.icon);
  final String en, am;
  final IconData icon;
  String title(BuildContext context) => words(context, en, am);
  String get number => (index + 1).toString().padLeft(2, '0');
}

class SectionMarks {
  SectionMarks(this.prefs, this.ref);
  final SharedPreferences prefs;
  final String ref;
  static const prefix = 'study.sections.';
  String get key => '$prefix$ref';
  List<String> get marks => prefs.getStringList(key) ?? [];
  String _id(StudySection section, bool highlight) =>
      '${highlight ? "mark" : "save"}.${section.name}';
  bool has(StudySection section, {bool highlight = false}) =>
      marks.contains(_id(section, highlight));
  Future<bool> toggle(StudySection section, {bool highlight = false}) async {
    final values = marks.toSet();
    final id = _id(section, highlight);
    if (!values.add(id)) values.remove(id);
    try {
      final ok = await (values.isEmpty
          ? prefs.remove(key)
          : prefs.setStringList(key, values.toList()));
      if (ok) return true;
    } catch (_) {
      /* Restore the last committed state. */
    }
    await prefs.reload();
    return false;
  }
}

String scholarFocus(BuildContext context, String work) {
  String t(String en, String am) => words(context, en, am);
  return switch (work) {
    'Ibn Kathir' => t('Quran & Hadith', 'ቁርአንና ሐዲስ'),
    'Al-Tabari' => t('Reports & language', 'ዘገባና ቋንቋ'),
    "As-Sa'di" => t('Meaning & reflection', 'ትርጉምና ተደብሮ'),
    'Al-Jalalayn' => t('Concise word study', 'አጭር ትርጉም'),
    'Al-Qurtubi' => t('Fiqh & legal views', 'ፊቅህና ድንጋጌ'),
    _ => t('Further reading', 'ተጨማሪ ንባብ'),
  };
}

class ScholarBar extends StatefulWidget {
  const ScholarBar({super.key, required this.study, required this.select});
  final StudyController study;
  final ValueChanged<String> select;
  @override
  State<ScholarBar> createState() => _ScholarBarState();
}

class _ScholarBarState extends State<ScholarBar> {
  final active = GlobalKey();
  String? previous;
  @override
  Widget build(BuildContext context) {
    final study = widget.study;
    final scheme = Theme.of(context).colorScheme;
    final styles = Theme.of(context).textTheme;
    if (previous != study.work) {
      previous = study.work;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = active.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            alignment: .5,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    }
    final authors = {for (final e in Edition.core) e.work, study.work};
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            primary: false,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 5, 8, 5),
            child: Row(
              spacing: 8,
              children: [
                for (final work in authors)
                  Builder(
                    builder: (context) {
                      final selected = study.work == work;
                      final ink = selected
                          ? scheme.onPrimary
                          : scheme.onSurface;
                      return Semantics(
                        key: selected ? active : null,
                        selected: selected,
                        button: true,
                        child: Material(
                          color: selected
                              ? scheme.primary
                              : scheme.surfaceContainerLow,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                            side: BorderSide(
                              color: selected
                                  ? scheme.primary
                                  : scheme.outlineVariant,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(15),
                            onTap: () => widget.select(work),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                                vertical: 8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    work,
                                    style: styles.titleSmall?.copyWith(
                                      color: ink,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    scholarFocus(context, work),
                                    style: styles.labelMedium?.copyWith(
                                      color: selected
                                          ? ink
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        Tooltip(
          message: words(context, 'All works', 'ሁሉም መጻሕፍት'),
          child: SizedBox(
            width: 48,
            child: DropdownButton<String>(
              key: const ValueKey('tafsir-work'),
              value: study.work,
              menuWidth: MediaQuery.sizeOf(context).width.clamp(0, 320),
              menuMaxHeight: 420,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              icon: const Padding(
                padding: EdgeInsetsDirectional.only(end: 12),
                child: Icon(Icons.library_books_outlined),
              ),
              selectedItemBuilder: (_) => [
                for (final _ in study.works) const SizedBox.shrink(),
              ],
              items: [
                for (final work in study.works)
                  DropdownMenuItem(
                    value: work,
                    child: Text(work, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) {
                if (value != null) widget.select(value);
              },
            ),
          ),
        ),
      ],
    );
  }
}

class SectionBar extends StatelessWidget {
  const SectionBar({
    super.key,
    required this.section,
    required this.marks,
    required this.select,
    required this.toggle,
  });
  final StudySection section;
  final SectionMarks marks;
  final ValueChanged<StudySection> select;
  final ValueChanged<bool> toggle;
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final theme = Theme.of(context), scheme = theme.colorScheme;
    final marked = marks.has(section, highlight: true),
        saved = marks.has(section);
    return Material(
      color: marked ? scheme.tertiaryContainer : scheme.surface,
      child: Row(
        children: [
          Expanded(
            child: Tooltip(
              message: t('Study sections', 'የጥናት ክፍሎች'),
              child: InkWell(
                onTap: () async {
                  final choice = await showModalBottomSheet<StudySection>(
                    context: context,
                    useSafeArea: true,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (ctx) => SafeArea(
                      child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              '${t("Study sections", "የጥናት ክፍሎች")}  ·  ${marks.ref}',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          for (final item in StudySection.values)
                            ListTile(
                              key: ValueKey('section-${item.name}'),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              selected: item == section,
                              selectedTileColor: scheme.primaryContainer,
                              selectedColor: scheme.onPrimaryContainer,
                              leading: Icon(item.icon),
                              title: Text(
                                '${item.number}   ${item.title(ctx)}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (marks.has(item, highlight: true))
                                    const Icon(Icons.border_color, size: 18),
                                  if (marks.has(item))
                                    const Icon(Icons.bookmark, size: 20),
                                ],
                              ),
                              onTap: () => Navigator.pop(ctx, item),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (context.mounted && choice != null) select(choice);
                },
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 0, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.toc_rounded,
                        color: marked
                            ? scheme.onTertiaryContainer
                            : scheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${section.number}   ${section.title(context)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: marked
                                ? scheme.onTertiaryContainer
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                      const Icon(Icons.expand_more, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: marked
                ? t('Remove highlight', 'ምልክት አስወግድ')
                : t('Highlight section', 'ክፍሉን አድምቅ'),
            onPressed: () => toggle(true),
            icon: Icon(
              marked ? Icons.border_color : Icons.border_color_outlined,
              size: 21,
            ),
          ),
          IconButton(
            tooltip: saved
                ? t('Unsave section', 'ከተቀመጡ አስወግድ')
                : t('Save section', 'ክፍሉን አስቀምጥ'),
            onPressed: () => toggle(false),
            icon: Icon(
              saved ? Icons.bookmark : Icons.bookmark_outline,
              color: saved ? scheme.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}
