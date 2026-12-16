import 'package:baraka30/services/interface_text.dart';
import '../features/khatmah/plan.dart';
import '../services/reading_targets.dart';
import 'package:flutter/material.dart';
import 'azkar_screen.dart';

class PageMap extends StatefulWidget {
  final Set<int> read;
  final KhatmahPlan? plan;
  final int current;
  final int round, rounds;
  const PageMap({
    super.key,
    this.plan,
    this.round = 1,
    this.rounds = 1,
    required this.read,
    required this.current,
  });
  @override
  State<PageMap> createState() => _PageMapState();
}

class _PageMapState extends State<PageMap> {
  bool remaining = false;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String t(String en, String am) => words(context, en, am);
    final pages = [
      for (int i = widget.plan?.roundStart ?? 1; i <= 604; i++)
        if (!remaining || !widget.read.contains(i)) i,
    ];
    final count = widget.read.where((i) => i > 0 && i <= 604).length;
    final now = DateTime.now();
    final pace = ReadingPace.forMonth(
      now,
      widget.rounds,
      (widget.round - 1) * 604 + count,
    );
    final size = 605 - (widget.plan?.roundStart ?? 1);
    final next = widget.plan != null
        ? (widget.plan!.next == null
              ? null
              : KhatmahPlan.number(widget.plan!.next!))
        : List.generate(
            604,
            (n) => n + 1,
          ).where((i) => !widget.read.contains(i)).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(t('Reading map', 'የንባብ ካርታ'))),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      widget.rounds == 1 && widget.plan == null
                          ? t('Pages marked this month', 'በዚህ ወር የተነበቡ ገጾች')
                          : t(
                              interfaceText(context, "Round {v0} of {v1}", [
                                widget.round,
                                widget.rounds,
                              ]),
                              'ዙር ${widget.round} / ${widget.rounds}',
                            ),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$count / $size',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(value: count / size),
                    const SizedBox(height: 16),
                    if (next != null)
                      FilledButton.icon(
                        onPressed: () => Navigator.pop(context, next),
                        icon: const Icon(Icons.auto_stories_outlined),
                        label: Text(
                          t(
                            interfaceText(context, "First unread page • {v0}", [
                              next,
                            ]),
                            'ያልተነበበ ገጽ • $next',
                          ),
                        ),
                      ),
                    if (widget.plan case final plan?)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('Khatmah goal', 'የኸትማ ግብ')),
                        subtitle: Text(
                          t(
                            interfaceText(
                              context,
                              "{v0} left today · {v1} pages left",
                              [plan.on(now).left, plan.remaining],
                            ),
                            'ዛሬ ${plan.on(now).left} · ቀሪ ${plan.remaining} ገጾች',
                          ),
                        ),
                      )
                    else if (pace.remaining > 0)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_month_outlined),
                        title: Text(t('Finish this month', 'በዚህ ወር ያጠናቅቁ')),
                        subtitle: Text(
                          t(
                            interfaceText(
                              context,
                              "{v0} more today · {v1} pages left",
                              [pace.today, pace.remaining],
                            ),
                            'ዛሬ ተጨማሪ ${pace.today} ገጾች · ቀሪ ${pace.remaining} ገጾች',
                          ),
                        ),
                        children: [
                          Text(
                            t(
                              'This suggestion spreads all remaining pages over the days left. Your saved plan stays the same.',
                              'ይህ ምክር ቀሪዎቹን ገጾች ለቀሪዎቹ ቀናት ያከፋፍላል። የተቀመጠው ዕቅድ አይቀየርም።',
                            ),
                          ),
                          for (final day in pace.schedule.asMap().entries)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                day.key == 0
                                    ? t('Today', 'ዛሬ')
                                    : MaterialLocalizations.of(
                                        context,
                                      ).formatShortDate(
                                        DateTime(
                                          now.year,
                                          now.month,
                                          now.day + day.key,
                                        ),
                                      ),
                              ),
                              trailing: Text(
                                t(
                                  day.value == 1
                                      ? '1 page'
                                      : interfaceText(context, "{v0} pages", [
                                          day.value,
                                        ]),
                                  '${day.value} ገጾች',
                                ),
                              ),
                            ),
                        ],
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(t('Monthly goal complete', 'የወሩ ግብ ተጠናቋል')),
                      ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: remaining,
                      onChanged: (v) => setState(() => remaining = v),
                      title: Text(t('Unread only', 'ያልተነበቡ ብቻ')),
                    ),
                    Text(
                      t(
                        'A check means read. The outline shows your open page. Tap a number to open it.',
                        'ምልክቱ የተነበበ ገጽን ያሳያል። ለመክፈት ቁጥሩን ይጫኑ።',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: MediaQuery.textScalerOf(
                    context,
                  ).scale(82),
                  mainAxisExtent: MediaQuery.textScalerOf(context).scale(72),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                ),
                itemCount: pages.length,
                itemBuilder: (ctx, index) {
                  final page = pages[index];
                  final marked = widget.read.contains(page);
                  final current = widget.current == page;
                  return Semantics(
                    selected: current,
                    label: marked ? t('Read', 'ተነቧል') : t('Unread', 'ያልተነበበ'),
                    child: Material(
                      color: marked
                          ? scheme.primaryContainer
                          : scheme.surfaceContainerHighest,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: current
                            ? BorderSide(color: scheme.primary, width: 2)
                            : BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(ctx, page),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$page',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: marked
                                    ? scheme.onPrimaryContainer
                                    : scheme.onSurface,
                              ),
                            ),
                            if (marked)
                              Icon(
                                Icons.check,
                                size: 18,
                                color: scheme.onPrimaryContainer,
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
