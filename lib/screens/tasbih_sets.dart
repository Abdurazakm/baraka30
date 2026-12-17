import '../widgets/reference_link.dart';
import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import '../data/tasbih.dart';
import 'azkar_screen.dart';
import '../features/adhkar/reading_type.dart';

String referenceLabel(String ref) => ref
    .replaceFirst('muslim:', 'Sahih Muslim ')
    .replaceFirst('bukhari:', 'Sahih al-Bukhari ');

Future<void> showReferences(
  BuildContext context,
  Iterable<String> refs,
  Phrase phrase,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (ctx) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            words(ctx, 'Sources', 'ምንጮች'),
            style: Theme.of(ctx).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            words(
              ctx,
              'Preview. Arabic, pronunciation aids and counts await independent review. Personal targets are your own choices.',
              'የሙከራ ስሪት። ጽሑፍና ቁጥሮች ግምገማ ይጠብቃሉ። የግል ግቦች የራስዎ ምርጫ ናቸው።',
            ),
          ),
          for (final ref in refs.toSet()) ...[
            const Divider(height: 30),
            Text(
              referenceLabel(ref),
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            if (ref.startsWith('muslim:') || ref.startsWith('bukhari:'))
              SelectableText('https://sunnah.com/$ref'),
          ],
          const Divider(),
          Text(
            interfaceText(context, "Fitrahive · {v0} · #{v1}", [
              phrase.group.replaceAll('-', ' '),
              int.parse(phrase.index) + 1,
            ]),
          ),
          ReferenceLink(phrase.origin),
          ExpansionTile(
            title: Text(interfaceText(context, "Fitrahive · MIT")),
            children: const [SelectableText(fitrahiveLicense)],
          ),
        ],
      ),
    ),
  ),
);

class TasbihSets extends StatefulWidget {
  final BeadSet active;
  final BeadSet? personal;
  final AdhkarType? readingType;
  const TasbihSets({
    super.key,
    required this.active,
    this.personal,
    this.readingType,
  });
  @override
  State<TasbihSets> createState() => _SetsState();
}

class _SetsState extends State<TasbihSets> {
  late final selected = Map<String, int>.of(widget.personal?.targets ?? {});
  bool custom = false;
  String query = '';
  int limit = 8;
  String searchable(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[\u0640\u064B-\u065F\u0670]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), '');
  String t(String en, String am) => words(context, en, am);
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = tasbihPhrases.length;
    final entries = tasbihPhrases
        .where(
          (p) => searchable(
            '${p.title} ${p.latin} ${p.arabic} ${referenceLabel(p.source)}',
          ).contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(t('Choose a set', 'ስብስብ ይምረጡ'))),
      body: SafeArea(
        child: SingleChildScrollView(
          key: ValueKey(custom),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(t('Guided sets', 'ዝግጁ ስብስቦች')),
                    selected: !custom,
                    onSelected: (_) => setState(() => custom = false),
                  ),
                  ChoiceChip(
                    label: Text(
                      t(
                        interfaceText(context, "My list · {v0} phrases", [
                          count,
                        ]),
                        'የእኔ ዝርዝር · $count ጽሑፎች',
                      ),
                    ),
                    selected: custom,
                    onSelected: (_) => setState(() {
                      custom = true;
                      limit = 8;
                      query = '';
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!custom) ...[
                Text(
                  t(
                    'Each set resumes where you left it. Choose one after-prayer version.',
                    'እያንዳንዱ ስብስብ ካቆሙበት ይቀጥላል። ከሰላት በኋላ አንዱን ይምረጡ።',
                  ),
                ),
                for (final set in [
                  ...guidedSets,
                  if (widget.personal != null) widget.personal!,
                  freeSet,
                ])
                  Card(
                    child: ListTile(
                      selected: widget.active.id == set.id,
                      title: Text(t(set.en, set.am)),
                      subtitle: Text(
                        [
                          if (set.targets.isNotEmpty)
                            set.targets.values.join(' → '),
                          if (set.source.isNotEmpty) referenceLabel(set.source),
                          if (set.id == 'daily')
                            t(
                              'Two separate daily counts in a practice order',
                              'ሁለት የተለያዩ ዕለታዊ ቁጥሮች',
                            ),
                          if (set.id == 'free') t('No target', 'ያለ ግብ'),
                        ].join('\n'),
                      ),
                      trailing: Icon(
                        widget.active.id == set.id
                            ? Icons.check_circle
                            : Icons.chevron_right,
                      ),
                      onTap: () => Navigator.pop(context, set),
                    ),
                  ),
              ] else ...[
                Text(
                  t(
                    'Pick phrases in the order you want. Tap a number to edit your personal target. These are practice choices.',
                    'በፈለጉት ቅደም ተከተል ይምረጡ። የግል ግብ ለመቀየር ቁጥሩን ይጫኑ።',
                  ),
                ),
                if (selected.isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(selected.clear),
                      child: Text(t('Clear selection', 'ምርጫ አጽዳ')),
                    ),
                  ),
                TextField(
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t(
                      'Find a phrase or reference',
                      'ጽሑፍ ወይም ምንጭ ፈልግ',
                    ),
                  ),
                  onChanged: (v) => setState(() {
                    query = searchable(v);
                    limit = 8;
                  }),
                ),
                if (entries.isEmpty)
                  Text(t('No matching phrase', 'ምንም አልተገኘም')),
                for (final p in entries.take(limit))
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(p.title, style: theme.textTheme.titleMedium),
                          Text(
                            p.arabic,
                            textDirection: TextDirection.rtl,
                            style:
                                widget.readingType?.arabic(
                                  context,
                                  fontSize: (widget.readingType!.size * .8)
                                      .clamp(22.0, 32.0),
                                ) ??
                                const TextStyle(
                                  fontFamily: AdhkarType.naskh,
                                  fontSize: 25,
                                  height: 1.75,
                                ),
                          ),
                          Text(p.latin, style: theme.textTheme.titleSmall),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              TextButton(
                                onPressed: () =>
                                    showReferences(context, [p.source], p),
                                child: Text(t('Source', 'ምንጭ')),
                              ),
                              if (selected.containsKey(p.id)) ...[
                                ActionChip(
                                  label: Text(
                                    '#${selected.keys.toList().indexOf(p.id) + 1} · ×${selected[p.id]}',
                                  ),
                                  onPressed: () => target(p),
                                ),
                                IconButton(
                                  tooltip: t('Remove', 'አስወግድ'),
                                  onPressed: () =>
                                      setState(() => selected.remove(p.id)),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                              ] else
                                OutlinedButton.icon(
                                  key: ValueKey('add-${p.id}'),
                                  onPressed: () => target(p),
                                  icon: const Icon(Icons.add),
                                  label: Text(t('Add', 'ጨምር')),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (entries.length > limit)
                  OutlinedButton(
                    onPressed: () => setState(() => limit += 8),
                    child: Text(t('Show more', 'ተጨማሪ አሳይ')),
                  ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: !custom
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(
                          context,
                          BeadSet(
                            'custom',
                            'My practice',
                            'የእኔ ልምምድ',
                            Map.of(selected),
                            '',
                          ),
                        ),
                  child: Text(
                    t(
                      interfaceText(context, "Use my list · {v0}", [
                        selected.length,
                      ]),
                      'ዝርዝሬን ተጠቀም · ${selected.length}',
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Future<void> target(Phrase phrase) async {
    var value = selected[phrase.id]?.toString() ?? '';
    final form = GlobalKey<FormState>();
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(t('Personal target', 'የግል ግብ')),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(hintText: '1–9999'),
            validator: (s) {
              final i = int.tryParse(s ?? '') ?? 0;
              return i < 1 || i > 9999 ? '1–9999' : null;
            },
            onChanged: (v) => value = v,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, int.parse(value));
              }
            },
            child: Text(t('Save', 'አስቀምጥ')),
          ),
        ],
      ),
    );
    if (mounted && n != null) setState(() => selected[phrase.id] = n);
  }
}
