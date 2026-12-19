import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../widgets/app_tool.dart';
import '../services/khatmah.dart';

import 'backup_screen.dart';
import 'seerah.dart';
import 'hadith_library.dart';
import 'source_status.dart';
import 'privacy_screen.dart';
import 'local_goals.dart';
import 'calendar_screen.dart';
import '../appearance.dart';
import 'setup_screen.dart';
import 'feature_tour.dart';
import '../services/tour_copy.dart';
import 'journal_screen.dart';
import 'journal_gate.dart';
import 'routine_settings.dart';
import 'reminders_screen.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import 'azkar_screen.dart';
import 'downloads_screen.dart';
import '../features/library/hub.dart';
import '../features/streak/screen.dart';

(int, int) pageRange(int day, int days, int rounds) {
  if (days < 1 || rounds < 1 || day < 1 || day > days) throw ArgumentError();
  final total = 604 * rounds;
  final extra = total % days;
  final start = (day - 1) * (total ~/ days) + (day - 1).clamp(0, extra);
  return (start + 1, start + total ~/ days + (day <= extra ? 1 : 0));
}

List<AppTool> readingCollections(BuildContext context) {
  String t(String en, String am) => words(context, en, am);
  Future<void> push(WidgetBuilder builder) =>
      Navigator.push(context, MaterialPageRoute(builder: builder));
  return [
    AppTool(
      'hadith',
      ToolGroup.learn,
      Icons.library_books_outlined,
      t('Hadith & library search', 'ሐዲስና የቤተ መጻሕፍት ፍለጋ'),
      () => push((_) => const HadithLibrary()),
      collection: (name: t('Hadith', 'ሐዲስ'), detail: t('4 books', '4 መጻሕፍት')),
      keywords:
          'hadith hadth hadit hadeeth hadis hadees ahadith ḥadīth sunnah bukhari muslim nawawi riyad salihin حديث أحاديث الحديث البخاري مسلم ሐዲስ ሀዲስ',
    ),
    AppTool(
      'seerah',
      ToolGroup.learn,
      Icons.history_edu,
      t('Seerah & Islamic history', 'ሲራና የእስልምና ታሪክ'),
      () => push((_) => const Seerah()),
      collection: (
        name: t('Seerah', 'ሲራ'),
        detail: t('36 chapters', '36 ምዕራፎች'),
      ),
      keywords:
          'seerah sira sirah seera sirat sīrah biography prophet life muhammad mohammed islamic history السيرة النبوية سيرة النبي محمد ሲራ',
    ),
  ];
}

List<AppTool> moreTools(BuildContext context, SharedPreferences? p) {
  final s = AppStrings.of(context);
  final theme = Theme.of(context);
  String t(String a, String b) => words(context, a, b);
  Future<void> push(WidgetBuilder builder) =>
      Navigator.push(context, MaterialPageRoute(builder: builder));
  return [
    AppTool(
      'study',
      ToolGroup.learn,
      Icons.manage_search,
      t('Study assistant', 'የጥናት ረዳት'),
      () => Navigator.pushNamed(context, '/assistant'),
    ),
    AppTool(
      'lesson',
      ToolGroup.learn,
      Icons.auto_stories_outlined,
      t('Daily lesson', 'ዕለታዊ ትምህርት'),
      () => Navigator.pushNamed(context, '/lesson'),
    ),
    ...readingCollections(context),
    AppTool(
      'islamic-library',
      ToolGroup.learn,
      Icons.local_library_outlined,
      interfaceText(context, 'Islamic Library'),
      () => push((_) => const LibraryHub()),
      keywords:
          'islamic library essentials lessons learn prophets sahaba companions seerah books biography ኢስላማዊ ቤተ መጻሕፍት المكتبة الإسلامية الأنبياء الصحابة',
    ),
    AppTool(
      'streak',
      ToolGroup.daily,
      Icons.local_florist_outlined,
      interfaceText(context, 'Daily Baraka Streak'),
      () => push((_) => const StreakScreen()),
      keywords:
          'streak habit consistency daily activity freeze milestone badge',
    ),
    AppTool(
      'calendar',
      ToolGroup.daily,
      Icons.calendar_month_outlined,
      t('Calendar', 'የቀን መቁጠሪያ'),
      () => push((_) => const CalendarScreen()),
    ),
    AppTool(
      'planner',
      ToolGroup.quran,
      Icons.event_note,
      s.navPlanner(),
      () => Navigator.pushNamed(context, '/planner'),
    ),
    AppTool(
      'schedule',
      ToolGroup.quran,
      Icons.auto_stories,
      t('Khatmah schedule', 'የቁርአን ንባብ መርሐ ግብር'),
      () => push((_) => const ReadingPlan()),
    ),
    AppTool(
      'journal',
      ToolGroup.daily,
      Icons.book_outlined,
      t('My journal', 'የግል ማስታወሻ'),
      () => push((_) => const JournalScreen()),
    ),
    AppTool(
      'charity',
      ToolGroup.daily,
      Icons.volunteer_activism_outlined,
      t('Charity journal', 'የሰደቃ መዝገብ'),
      () => push((_) => const JournalGate(child: LocalGoals())),
    ),
    AppTool(
      'family',
      ToolGroup.daily,
      Icons.groups_outlined,
      t('Family reading', 'የቤተሰብ ንባብ'),
      () => push((_) => const LocalGoals(family: true)),
    ),
    AppTool(
      'travel',
      ToolGroup.daily,
      Icons.route_outlined,
      t('Pilgrimage counters', 'የሐጅ ቆጣሪዎች'),
      () => push((_) => const TravelCounters()),
    ),
    if (p != null)
      AppTool(
        'routine',
        ToolGroup.daily,
        Icons.schedule,
        t('Daily routines', 'ዕለታዊ ተግባራት'),
        () => push((_) => RoutineSettings(p)),
      ),
    AppTool(
      'reminders',
      ToolGroup.daily,
      Icons.notifications_outlined,
      t('Daily reminders', 'ዕለታዊ ማሳሰቢያዎች'),
      () => push((_) => const RemindersScreen()),
    ),
    AppTool(
      'downloads',
      ToolGroup.settings,
      Icons.download_outlined,
      s.offlineDownloads(),
      () => push((_) => const DownloadsScreen()),
    ),
    if (theme.platform == TargetPlatform.android)
      AppTool(
        'backup',
        ToolGroup.settings,
        Icons.lock_outline,
        t('Reading backup', 'የንባብ መጠባበቂያ'),
        () => push((_) => const BackupScreen()),
      ),
    AppTool(
      'appearance',
      ToolGroup.settings,
      Icons.palette_outlined,
      t('Appearance', 'ገጽታ'),
      () => push((_) => const AppearanceSettings()),
    ),
    if (p != null)
      AppTool(
        'setup',
        ToolGroup.settings,
        Icons.tune,
        t('Quick setup', 'ፈጣን ቅንብር'),
        () => push((_) => SetupScreen(prefs: p)),
      ),
    AppTool(
      'tour',
      ToolGroup.settings,
      Icons.auto_awesome_outlined,
      TourCopy.forLanguage(s.language).tour,
      () => push((_) => const FeatureTour()),
    ),
    AppTool(
      'privacy',
      ToolGroup.settings,
      Icons.privacy_tip_outlined,
      t('Privacy and data', 'ግላዊነት እና ውሂብ'),
      () => push((_) => const PrivacyScreen()),
    ),
    AppTool(
      'sources',
      ToolGroup.settings,
      Icons.fact_check_outlined,
      t('Sources and review', 'ምንጮች እና ግምገማ'),
      () => push((_) => const SourceStatus()),
    ),
  ];
}

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});
  @override
  State<MoreScreen> createState() => _HubState();
}

class _HubState extends State<MoreScreen> with RecoverableLoad {
  SharedPreferences? prefs;
  String query = '';
  AppLanguage? _queryLanguage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final selected = AppLanguageScope.of(context).language;
    if (_queryLanguage != selected) {
      _queryLanguage = selected;
      query = '';
    }
  }

  @override
  void initState() {
    super.initState();
    loadSafely(refresh);
  }

  Future<void> refresh() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => prefs = p);
  }

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    final s = AppStrings.of(context);
    String t(String a, String b) => words(context, a, b);
    final theme = Theme.of(context), colors = theme.colorScheme;
    if (loadFailure != null) return Scaffold(body: loadFailure);
    final tools = moreTools(context, p);
    final byId = {for (final e in tools) e.id: e};
    final starred = (p?.getStringList('more.pins') ?? [])
        .where(byId.containsKey)
        .toSet();
    final recent = (p?.getStringList('more.recent') ?? [])
        .where(byId.containsKey)
        .toList();
    Future<void> visit(String id, {bool resume = false}) async {
      final entry = byId[id]!;
      final nav = Navigator.of(context);
      final store = p ?? await SharedPreferences.getInstance();
      await store.setStringList('more.recent', [
        id,
        ...recent.where((x) => x != id).take(3),
      ]);
      if (!mounted) return;
      if (resume) {
        await nav.push(
          MaterialPageRoute(builder: (_) => const Seerah(resume: true)),
        );
      } else {
        await entry.open();
      }
      await refresh();
    }

    Widget shortcuts(String title, Iterable<String> ids) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              for (final id in ids)
                ActionChip(
                  avatar: Icon(byId[id]!.icon, size: 18),
                  label: Text(byId[id]!.title, overflow: TextOverflow.ellipsis),
                  onPressed: () => visit(id),
                ),
            ],
          ),
        ],
      ),
    );
    final split = tools.indexWhere((e) => e.id == 'travel') + 1;
    final groups = [
      (t('Reading & worship', 'ንባብ እና ኢባዳ'), tools.take(split)),
      (t('Preferences', 'ቅንብሮች'), tools.skip(split)),
    ];
    bool match(String name) =>
        name.toLowerCase().contains(query.trim().toLowerCase());
    final complete = (p?.getStringList('seerah.read') ?? [])
        .toSet()
        .where((s) => (int.tryParse(s) ?? -1) >= 0 && int.parse(s) < 36)
        .length;
    final last = ((p?.getInt('seerah.last') ?? 0).clamp(0, 35)) + 1;
    return Scaffold(
      appBar: AppBar(title: Text(t('More', 'ተጨማሪ'))),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
              children: [
                TextField(
                  key: ValueKey(s.language),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: t('Find a tool', 'መሣሪያ ፈልግ'),
                  ),
                  onChanged: (v) => setState(() => query = v),
                ),
                const SizedBox(height: 12),
                if (query.isEmpty) ...[
                  Semantics(
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => visit('seerah', resume: true),
                      child: ReadingBanner(
                        'السِّيرَة النَّبَوِيَّة',
                        byId['seerah']!.title,
                        footer: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              '$complete / 36 · ${t("chapters read", "የተነበቡ ምዕራፎች")}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(
                              value: complete / 36,
                              color: const Color(0xffffd68b),
                              backgroundColor: Colors.white24,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    p?.containsKey('seerah.last') == true
                                        ? '${t("Continue reading", "ንባብ ቀጥል")} · $last'
                                        : t('Begin', 'ጀምር'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 17,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward,
                                  color: Colors.white,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (starred.isNotEmpty)
                    shortcuts(t('Favorites', 'ተወዳጆች'), starred),
                  if (recent.any((id) => !starred.contains(id)))
                    shortcuts(
                      t('Recently used', 'በቅርብ የተጠቀሙባቸው'),
                      recent.where((id) => !starred.contains(id)).take(3),
                    ),
                ],
                const SizedBox(height: 14),
                if (!tools.any((e) => e.matches(query)) &&
                    !match(s.languageLabel()))
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(t('No matches', 'ምንም አልተገኘም')),
                  ),
                for (final (heading, items) in groups)
                  if (items.any((e) => e.matches(query))) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 20, 6, 6),
                      child: Text(heading, style: theme.textTheme.titleMedium),
                    ),
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final AppTool(:id, :icon, :title) in items.where(
                            (e) => e.matches(query),
                          ))
                            ListTile(
                              leading: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.primaryContainer,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: Icon(
                                    icon,
                                    color: colors.onPrimaryContainer,
                                    size: 21,
                                  ),
                                ),
                              ),
                              title: Text(title),
                              onTap: () => visit(id),
                              trailing: IconButton(
                                tooltip: starred.contains(id)
                                    ? t('Remove favorite', 'ከተወዳጆች አስወግድ')
                                    : t('Add favorite', 'ተወዳጅ አድርግ'),
                                icon: Icon(
                                  starred.contains(id)
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  color: starred.contains(id)
                                      ? colors.tertiary
                                      : colors.outline,
                                ),
                                onPressed: p == null
                                    ? null
                                    : () async {
                                        if (!starred.add(id)) {
                                          starred.remove(id);
                                        }
                                        await p.setStringList(
                                          'more.pins',
                                          starred.toList(),
                                        );
                                        await refresh();
                                      },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                if (match(s.languageLabel()))
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.translate),
                      title: Text(s.languageLabel()),
                      subtitle: DropdownButton<AppLanguage>(
                        isExpanded: true,
                        value: s.language,
                        items: [
                          for (final language in AppLanguage.values)
                            DropdownMenuItem(
                              value: language,
                              child: Text(language.label),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            AppLanguageScope.of(context).setLanguage(v);
                          }
                        },
                      ),
                    ),
                  ),
                if (query.isEmpty) ...[
                  const JournalPrivacy(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      t(
                        'Preview · Content review pending',
                        'የሙከራ ስሪት · ይዘቱ በግምገማ ላይ ነው።',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ReadingPlan extends StatefulWidget {
  const ReadingPlan({super.key});
  @override
  State<ReadingPlan> createState() => _PlanState();
}

List<List<int>> redistribute(List<int> remaining, int days) {
  if (days < 1 || days > 604) throw ArgumentError.value(days);
  var cursor = 0;
  return List.generate(days, (i) {
    final start = cursor;
    cursor += remaining.length ~/ days + (i < remaining.length % days ? 1 : 0);
    return remaining.sublist(start, cursor);
  });
}

String pageGroups(List<int> pages, int rounds) {
  final groups = <String>[];
  for (int i = 0; i < pages.length; i++) {
    final start = pages[i];
    while (i + 1 < pages.length &&
        pages[i] % 604 != 0 &&
        pages[i + 1] == pages[i] + 1) {
      i++;
    }
    final first = (start - 1) % 604 + 1, last = (pages[i] - 1) % 604 + 1;
    final prefix = rounds > 1 ? '${(start - 1) ~/ 604 + 1} • ' : '';
    groups.add('$prefix$first${first == last ? '' : '–$last'}');
  }
  return groups.join(', ');
}

class _PlanState extends State<ReadingPlan> with RecoverableLoad {
  SharedPreferences? prefs;
  int days = 30, rounds = 1;
  int? preview;
  String key(int day) => 'schedule.$rounds.$days.$day';
  @override
  void initState() {
    super.initState();
    loadPreferences((p) {
      prefs = p;
      days = (p.getInt('schedule.days') ?? 30).clamp(1, 604);
      rounds = (p.getInt('quran_rounds_goal') ?? 1).clamp(1, 100);
    });
  }

  Future<void> choose(int n, {bool replan = false}) async {
    final plan = Khatmah(prefs!);
    await plan.start(n, completed(plan), replan: replan);
    if (!mounted) return;
    setState(() {
      days = n;
      preview = null;
    });
  }

  Set<int> completed(Khatmah plan) {
    final done = plan.done;
    if (!plan.active) {
      for (int i = 1; i <= days; i++) {
        if (prefs!.getBool(key(i)) == true) {
          final (a, b) = pageRange(i, days, rounds);
          for (int j = a; j <= b; j++) {
            done.add(j);
          }
        }
      }
    }
    return done;
  }

  Future<void> ask(bool redistributing) async {
    String t(String a, String b) => words(context, a, b);
    final form = GlobalKey<FormState>();
    var input = days.toString();
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(
          redistributing
              ? t('Days left', 'የቀሩ ቀናት')
              : t('Custom duration', 'የቀናት ብዛት'),
        ),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: input,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: t('Days (1–604)', 'ቀናት (1–604)'),
            ),
            validator: (v) {
              final n = int.tryParse(v ?? '');
              return n == null || n < 1 || n > 604
                  ? t('Use 1–604 days', 'ከ1 እስከ 604 ይምረጡ')
                  : null;
            },
            onChanged: (v) => input = v,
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
                Navigator.pop(ctx, int.parse(input));
              }
            },
            child: Text(
              redistributing ? t('Preview', 'ቅድመ ዕይታ') : t('Save', 'አስቀምጥ'),
            ),
          ),
        ],
      ),
    );
    if (!mounted || value == null) return;
    if (redistributing) {
      setState(() => preview = value);
    } else {
      choose(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final p = prefs;
    if (p == null) {
      return Scaffold(
        body: loadFailure ?? const Center(child: CircularProgressIndicator()),
      );
    }
    final plan = Khatmah(p);
    final done = completed(plan);
    final remaining = plan.excluding(done);
    final rows = redistribute(
      preview == null ? plan.baseline : remaining,
      preview ?? days,
    );
    final today = DateTime.now();

    final l = AppStrings.of(context);
    final total = plan.store.plan.total, read = total - remaining.length;
    return Scaffold(
      appBar: AppBar(title: Text(t('Khatmah schedule', 'የንባብ መርሐ ግብር'))),
      body: SafeArea(
        child: ListView.builder(
          key: ValueKey('guide-$days-$preview'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          itemCount: rows.length + 1,
          itemBuilder: (ctx, i) {
            if (i == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    color: Theme.of(ctx).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              interfaceText(context, "{v0} of {v1} pages", [
                                read,
                                total,
                              ]),
                              '$read ከ$total ገጾች',
                            ),
                            style: Theme.of(ctx).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: read / total,
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            t(
                              interfaceText(context, "{v0} · {v1} days", [
                                AppStrings.of(ctx).roundLabel(rounds),
                                days,
                              ]),
                              '$rounds ዙር · $days ቀናት',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (preview == null) ...[
                    Text(
                      '${remaining.length} ${t("pages left", "የቀሩ ገጾች")} · ${plan.streak(today)} ${t("day streak", "ተከታታይ ቀናት")}',
                    ),
                    Text(
                      [
                            l.prayerFajr(),
                            l.prayerDhuhr(),
                            l.prayerAsr(),
                            l.prayerMaghrib(),
                            l.prayerIsha(),
                          ].indexed
                          .map(
                            (e) =>
                                '${e.$2} ${plan.paused ? 0 : plan.store.plan.on(today).quotas[e.$1]}',
                          )
                          .join(' · '),
                    ),
                    if (plan.active)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t('Pause plan', 'ዕቅድ አቁም')),
                        value: plan.paused,
                        onChanged: (v) async {
                          await plan.pause(v);
                          if (mounted) setState(() {});
                        },
                      )
                    else
                      TextButton(
                        onPressed: () => choose(days),
                        child: Text(
                          t('Start plan with current progress', 'በአሁኑ ንባብ ጀምር'),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final n in {7, 15, 29, 30, 60, 90, days})
                          ChoiceChip(
                            label: Text('$n ${t("days", "ቀናት")}'),
                            selected: days == n,
                            onSelected: (_) => choose(n),
                          ),
                        ActionChip(
                          label: Text(t('Custom', 'ብጁ')),
                          avatar: const Icon(Icons.edit_calendar_outlined),
                          onPressed: () => ask(false),
                        ),
                      ],
                    ),
                    if (remaining.isNotEmpty)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_month),
                        label: Text(
                          t('Replan unread pages', 'ያልተነበቡ ገጾችን እንደገና አቅድ'),
                        ),
                        onPressed: () => ask(true),
                      ),
                  ] else ...[
                    Text(
                      t(
                        interfaceText(
                          context,
                          "Preview only · {v0} pages over {v1} days. Your plan is unchanged.",
                          [remaining.length, preview],
                        ),
                        'ቅድመ ዕይታ · ${remaining.length} ገጾች በ$preview ቀናት። ዕቅድዎ አልተቀየረም።',
                      ),
                    ),
                    FilledButton(
                      onPressed: () => choose(preview!, replan: true),
                      child: Text(t('Apply schedule', 'መርሐ ግብሩን ተግብር')),
                    ),
                    FilledButton.tonal(
                      onPressed: () => setState(() => preview = null),
                      child: Text(t('Back to plan', 'ወደ ዕቅድ ተመለስ')),
                    ),
                  ],
                  const Divider(),
                ],
              );
            }
            final pages = rows[i - 1];
            final title = Text(
              t(interfaceText(context, "Day {v0}", [i]), 'ቀን $i'),
            );
            final subtitle = Text(
              pages.isEmpty
                  ? t('Rest day', 'የእረፍት ቀን')
                  : pageGroups(pages, rounds),
            );
            if (preview != null) {
              return ListTile(title: title, subtitle: subtitle);
            }
            return CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: pages.every(done.contains),
              title: title,
              subtitle: subtitle,
              onChanged: plan.paused || pages.isEmpty
                  ? null
                  : (v) async {
                      if (!plan.active) await plan.start(days, done);
                      await plan.store.setPages(pages, v == true);
                      if (mounted) setState(() {});
                    },
            );
          },
        ),
      ),
    );
  }
}
