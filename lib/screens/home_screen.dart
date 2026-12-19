import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../services/app_errors.dart';
import 'hadith_library.dart';
import 'seerah.dart';
import '../services/study_lessons.dart' show studies;
import '../widgets/passage_view.dart' show readingFeedback;
import '../features/khatmah/dashboard.dart';
import '../features/khatmah/journey.dart';
import '../features/khatmah/schedule.dart';
import '../widgets/app_tool.dart';
import 'calendar_screen.dart';
import 'more_screen.dart';
import 'quran_screen.dart';
import 'recitation_downloads_screen.dart';
import 'study_downloads.dart';
import 'routine_settings.dart';
import '../features/adhkar/feelings.dart';
import 'library_search.dart';
import 'source_status.dart';
import '../services/daily_checklist.dart';
import '../services/notification_service.dart';
import '../appearance.dart';
import '../widgets/sky_panel.dart';
import 'setup_screen.dart';
import '../widgets/home_shortcuts.dart';
import '../features/khatmah/store.dart';
import '../features/streak/store.dart';
import '../features/streak/widgets.dart';
import 'azkar_screen.dart';
import 'prayer_screen.dart';
import 'prayer_alerts.dart';
import 'qibla_screen.dart';
import '../services/translation_review.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:adhan/adhan.dart';

import '../services/baraka_calendar.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../services/prayer_location.dart';
import 'dart:async';
import 'dart:math';

// Core Data Imports
import '../data/duas.dart';
import '../data/hadith.dart';
import '../data/daily_text.dart';
import '../services/app_language.dart';
import '../services/progress_reset_service.dart';

// Widgets
import '../widgets/ayah_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.roundsGoalListenable,
    this.openTab,
    this.openReader,
  });
  final ValueChanged<ReaderTool>? openReader;
  final ValueChanged<int>? openTab;

  final ValueListenable<int>? roundsGoalListenable;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen>
    with WidgetsBindingObserver, RecoverableLoad {
  late SharedPreferences _prefs;
  bool _prefsReady = false;
  Timer? _timer;

  int _quranPagesPerPrayer = 4; // Dynamic based on Planner Goal
  int _lastRoundsGoal = 1;
  int? _dailyAyahSurah;
  int? _dailyAyahVerse;
  late final PageController _inspirationController;
  int _inspirationPage = 0;

  double? _lat;
  double? _lng;
  PrayerLocation? _location;

  final List<_ChecklistEntry> _checklist = [];

  @override
  void initState() {
    super.initState();
    dailyChanges.addListener(_reloadChecklist);
    locationChanges.addListener(_reloadPlace);
    loadSafely(_loadData);
    WidgetsBinding.instance.addObserver(this);
    _tickAtMinute();
    widget.roundsGoalListenable?.addListener(_onRoundsGoalChanged);
    _inspirationController = PageController();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    dailyChanges.removeListener(_reloadChecklist);
    locationChanges.removeListener(_reloadPlace);
    _location?.removeListener(_reloadPlace);
    _location?.stopWatching();
    _timer?.cancel();

    widget.roundsGoalListenable?.removeListener(_onRoundsGoalChanged);
    _inspirationController.dispose();
    super.dispose();
  }

  void _tickAtMinute() {
    _timer?.cancel();
    final now = DateTime.now();
    _timer = Timer(
      Duration(milliseconds: 60000 - now.millisecondsSinceEpoch % 60000),
      () {
        if (!mounted) return;
        _tickAtMinute();
        _refreshNow();
      },
    );
  }

  Future<void> _refreshNow() async {
    await _refreshCalendarProgressIfNeeded();
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tickAtMinute();
      _refreshNow();
    } else {
      _timer?.cancel();
    }
  }

  Future<void> _loadData() async {
    _prefs = await SharedPreferences.getInstance();
    // 1. Calculate Dynamic Quran Goal
    int rounds = _prefs.getInt('quran_rounds_goal') ?? 1;
    _lastRoundsGoal = rounds;
    // Retain the original preference keys so saved checkmarks survive upgrades.
    _quranPagesPerPrayer = ((604 * rounds) / 30 / 5).ceil();

    await ProgressResetService.ensureCalendarProgressCurrent(
      prefs: _prefs,
      rounds: rounds,
    );

    _updateChecklistItems();
    _readChecklist();
    await _loadDailyAyah();
    if (!mounted) return;
    _prefsReady = true;
    _location = PrayerLocation.of(_prefs)..addListener(_reloadPlace);
    _reloadPlace();
    _location!.startWatching();
  }

  Future<void> _refreshCalendarProgressIfNeeded() async {
    if (!_prefsReady) {
      return;
    }

    final rounds = _prefs.getInt('quran_rounds_goal') ?? _lastRoundsGoal;
    final result = await ProgressResetService.ensureCalendarProgressCurrent(
      prefs: _prefs,
      rounds: rounds,
    );

    if (result.dailyReset) {
      _quranPagesPerPrayer = ((604 * rounds) / 30 / 5).ceil();
      _updateChecklistItems();
      _readChecklist();
      await _loadDailyAyah();
    }
  }

  Future<void> _showLanguageSheet() async {
    final controller = AppLanguageScope.of(context);
    final selected = await showModalBottomSheet<AppLanguage>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final language in AppLanguage.values)
              ListTile(
                title: Text(language.label),

                trailing: controller.language == language
                    ? const Icon(Icons.check_circle)
                    : null,
                onTap: () => Navigator.pop(ctx, language),
              ),
          ],
        ),
      ),
    );
    if (selected != null) {
      await controller.setLanguage(selected);
    }
  }

  Future<void> _loadDailyAyah() async {
    final today = _formatDate(DateTime.now());
    final savedDate = _prefs.getString('daily_ayah_date');
    int surah = _prefs.getInt('daily_ayah_surah') ?? 1;
    int ayah = _prefs.getInt('daily_ayah_ayah') ?? 1;

    if (savedDate != today) {
      final seed =
          int.tryParse(today.replaceAll('-', '')) ?? DateTime.now().day;
      final random = Random(seed);
      final surahs = Quran.getSurahAsList();
      final selectedSurah = surahs[random.nextInt(surahs.length)];
      surah = selectedSurah.number;
      ayah = random.nextInt(selectedSurah.verseCount) + 1;
      await _prefs.setString('daily_ayah_date', today);
      await _prefs.setInt('daily_ayah_surah', surah);
      await _prefs.setInt('daily_ayah_ayah', ayah);
    }

    _dailyAyahSurah = surah;
    _dailyAyahVerse = ayah;
  }

  DailyText? _dailyAyahForLanguage(AppLanguage language) {
    final surah = _dailyAyahSurah;
    final ayah = _dailyAyahVerse;
    if (surah == null || ayah == null) {
      return null;
    }

    final quranLanguage = language == AppLanguage.amharic
        ? QuranLanguage.amharic
        : QuranLanguage.english;

    final verseText = bundledMeaning(quranLanguage, surah, ayah);
    if (verseText == null) return null;

    final localized = AppStrings.forLanguage(language);
    return DailyText(
      title: localized.ayahOfDay(),
      text: verseText,
      source: 'Quran $surah:$ayah',
    );
  }

  void _onRoundsGoalChanged() {
    if (!_prefsReady) {
      loadSafely(_loadData);
      return;
    }

    final rounds = widget.roundsGoalListenable?.value ?? _lastRoundsGoal;
    if (rounds == _lastRoundsGoal) {
      return;
    }

    _applyRoundsUpdate(rounds);
  }

  void _scheduleRoundsSyncIfNeeded() {
    if (!_prefsReady) {
      return;
    }

    final rounds = _prefs.getInt('quran_rounds_goal') ?? 1;
    if (rounds == _lastRoundsGoal) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _applyRoundsUpdate(rounds);
    });
  }

  void _applyRoundsUpdate(int rounds) {
    _lastRoundsGoal = rounds;
    _quranPagesPerPrayer = ((604 * rounds) / 30 / 5).ceil();
    _updateChecklistItems();
    _readChecklist();
    setState(() {});
  }

  void _updateChecklistItems() {
    _checklist.clear();
    _checklist.addAll([
      _ChecklistEntry(id: 'fajr'),
      _ChecklistEntry(id: 'dhuhr'),
      _ChecklistEntry(id: 'asr'),
      _ChecklistEntry(id: 'maghrib'),
      _ChecklistEntry(id: 'isha'),
      _ChecklistEntry(id: 'taraweeh'),
      _ChecklistEntry(id: 'dhikr'),
    ]);
  }

  void _readChecklist() {
    final day = ProgressResetService.formatDate(DateTime.now());
    for (final item in _checklist) {
      item.checked = DailyChecklist.checked(_prefs, day, item.id);
    }
  }

  String _checklistLabel(String id, AppStrings strings, int legacyTarget) {
    final index = const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'].indexOf(id);
    final pagesPerPrayer = index < 0
        ? legacyTarget
        : KhatmahStore(_prefs).plan.on(DateTime.now()).quotas[index];
    switch (id) {
      case 'fajr':
        return strings.checklistFajr(pagesPerPrayer);
      case 'dhuhr':
        return strings.checklistDhuhr(pagesPerPrayer);
      case 'asr':
        return strings.checklistAsr(pagesPerPrayer);
      case 'maghrib':
        return strings.checklistMaghrib(pagesPerPrayer);
      case 'isha':
        return strings.checklistIsha(pagesPerPrayer);
      case 'taraweeh':
        return strings.checklistTaraweeh();
      case 'dhikr':
        return strings.checklistDhikr();
      default:
        return id;
    }
  }

  String _formatDate(DateTime date) {
    return ProgressResetService.formatDate(date);
  }

  // --- 2. ADHAN OFFLINE CALCULATION ---
  void _reloadChecklist() {
    if (mounted && _prefsReady) setState(_readChecklist);
  }

  void _reloadPlace() {
    if (!_prefsReady || !mounted) return;
    final place = selectedPlace(_prefs);
    setState(() {
      _lat = place?.latitude;
      _lng = place?.longitude;
    });
  }

  PrayerTimes? _getPrayerTimes(DateTime now, String? city) {
    if (_lat == null || _lng == null) return null;
    return calculate(
      Coordinates(_lat!, _lng!),
      prayerClock(now, city),
      _prefs.getBool('prayer.hanafi') ?? false,
      method: prayerMethod(_prefs),
    );
  }

  // --- 3. TIMING & NEXT PRAYER LOGIC ---
  Widget _buildTimingSection(ThemeData theme) {
    final strings = AppStrings.of(context);
    final now = DateTime.now();
    final city = _prefs.getString('prayer.city');
    final times = _getPrayerTimes(now, city);
    if (times == null) {
      return _buildLocationRequiredCard();
    }

    final next = upcoming(
      times,
      now,
      Coordinates(_lat!, _lng!),
      _prefs.getBool('prayer.hanafi') ?? false,
      method: prayerMethod(_prefs),
      city: city,
    );
    if (next == null) return _buildLocationRequiredCard();
    final nextName = _localizePrayerName(next.key.name, strings);
    final minutes = (next.value.difference(now).inMilliseconds / 60000).ceil();
    final wall = prayerClock(next.value, city);
    final today = prayerClock(now, city);
    final tomorrow = dayKey(wall) != dayKey(today);
    final daylight = Daylight.from(times, prayerMethod(_prefs));
    String t(String en, String am) => words(context, en, am);
    final countdown = [
      if (minutes >= 60) t('${minutes ~/ 60}h', '${minutes ~/ 60} ሰዓት'),
      if (minutes % 60 != 0) t('${minutes % 60}m', '${minutes % 60} ደቂቃ'),
    ].join(' ');
    void allTimes() => _openTab(2);

    final scale = MediaQuery.textScalerOf(context).scale(14);
    final entries = schedule(times).entries.toList();
    final colors = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 316 || scale > 17;
        final cityName =
            city ??
            (_location?.status == LocationStatus.ready
                ? t('Current location', 'ያሉበት ቦታ')
                : t('Last GPS location', 'የመጨረሻ GPS ቦታ'));
        final sky = SkyPanel(
          compact: compact,
          phase: skyPhase(now, times, daylight),
          dayFraction: daylight?.fraction(now),
          child: Padding(
            padding: EdgeInsetsDirectional.only(end: compact ? 0 : 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  button: true,
                  child: InkWell(
                    onTap: _selectPrayerCity,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 18,
                            color: Color(0xffffdc9b),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              cityName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.expand_more_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    t('Next prayer', 'ቀጣይ ሰላት'),
                    if (tomorrow) t('Tomorrow', 'ነገ'),
                  ].join(' · '),
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xffdae9ff),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  nextName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 26,
                    height: 1.15,
                  ),
                ),
                Text(
                  TimeOfDay.fromDateTime(wall).format(context),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 34,
                    height: 1.18,
                    color: Color(0xffffdc9b),
                    letterSpacing: -.8,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      t(
                        interfaceText(context, "In {v0}", [countdown]),
                        'በ$countdown',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: const Color(0xffffdc9b),
                        foregroundColor: const Color(0xff102641),
                      ),
                      onPressed: allTimes,
                      child: Text(t('All times', 'ሁሉም ሰዓቶች')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
        if (compact) return sky;
        return Material(
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(26),
            side: BorderSide(color: colors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              sky,
              InkWell(
                onTap: allTimes,
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Row(
                    children: [
                      for (final (index, entry) in entries.indexed)
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              final selected =
                                  entry.key == next.key && !tomorrow;
                              final clock = TimeOfDay.fromDateTime(
                                prayerClock(entry.value, city),
                              ).format(context);
                              final label = _localizePrayerName(
                                entry.key.name,
                                strings,
                              );
                              final ink = selected
                                  ? colors.onPrimaryContainer
                                  : colors.onSurface;
                              return Semantics(
                                selected: selected,
                                label: '$label $clock',
                                excludeSemantics: true,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 8,
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? colors.primaryContainer
                                        : null,
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        const [
                                          Icons.wb_twilight,
                                          Icons.wb_sunny_outlined,
                                          Icons.wb_cloudy_outlined,
                                          Icons.brightness_4_outlined,
                                          Icons.dark_mode_outlined,
                                        ][index],
                                        size: 19,
                                        color: selected
                                            ? ink
                                            : colors.secondary,
                                      ),
                                      const SizedBox(height: 3),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          label,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: selected
                                                ? ink
                                                : colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          clock,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: ink,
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
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<bool> _selectPrayerCity() => choosePrayerLocation(context, _prefs);

  Future<void> _openPrayerTool({required bool qibla}) async {
    if (!qibla && selectedPlace(_prefs) == null && !await _selectPrayerCity()) {
      return;
    }
    if (!mounted) return;
    final place = selectedPlace(_prefs);
    if (!qibla && place == null) return;
    final city = _prefs.getString('prayer.city');
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => qibla
            ? QiblaScreen(
                place: place,
                city: places.containsKey(city) ? city : null,
              )
            : PrayerAlerts(_prefs),
      ),
    );
    if (mounted && !qibla) setState(() {});
  }

  Future<void> _openTab(int tab) async {
    if (widget.openTab != null) {
      widget.openTab!(tab);
    } else if (tab == 2) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PrayerScreen()),
      );
    } else {
      await Navigator.pushNamed(context, tab == 3 ? '/azkar' : '/quran');
    }
  }

  Future<void> _openReader(ReaderTool tool) async {
    if (widget.openReader != null) {
      widget.openReader!(tool);
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => QuranScreen(tool: tool)),
      );
    }
  }

  Future<void> _openLibrary() async {
    final collections = readingCollections(context);
    final features = _prefsReady ? _tools() : const <AppTool>[];
    final tool = await Navigator.push<AppTool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LibrarySearch(collections: collections, tools: features),
      ),
    );
    if (mounted && tool != null) await tool.open();
  }

  List<AppTool> _tools() {
    final strings = AppStrings.of(context);
    String t(String en, String am) => words(context, en, am);
    Future<void> push(WidgetBuilder build) =>
        Navigator.push(context, MaterialPageRoute(builder: build));
    return [
      AppTool(
        'prayer',
        ToolGroup.worship,
        Icons.mosque_outlined,
        t('Prayer times', 'የሰላት ሰዓት'),
        () => _openTab(2),
        keywords: 'salah salat namaz schedule',
      ),
      AppTool(
        'qibla',
        ToolGroup.worship,
        Icons.explore_outlined,
        t('Qibla', 'ቂብላ'),
        () => _openPrayerTool(qibla: true),
        keywords: 'compass direction prayer mat saved rooms',
      ),
      AppTool(
        'alerts',
        ToolGroup.worship,
        Icons.notifications_active_outlined,
        t('Azan alerts', 'የአዛን ማሳወቂያዎች'),
        () => _openPrayerTool(qibla: false),
        keywords: 'adhan prayer alarms',
      ),
      AppTool(
        'azkar',
        ToolGroup.worship,
        Icons.wb_twilight_outlined,
        t('Daily Azkar', 'ዕለታዊ አዝካር'),
        () => _openTab(3),
        keywords: 'adhkar dua morning evening',
      ),
      AppTool(
        'dhikr',
        ToolGroup.worship,
        Icons.fingerprint_rounded,
        t('Tasbih', 'ተስቢሕ'),
        () => Navigator.pushNamed(context, '/dhikr'),
        keywords: 'counter beads tasbeeh sets',
      ),
      AppTool(
        'personal',
        ToolGroup.worship,
        Icons.checklist_rounded,
        t('Personal routines', 'የግል ተግባራት'),
        () => push((_) => const AzkarScreen()),
        keywords: 'azkar adhkar',
      ),
      AppTool(
        'city',
        ToolGroup.worship,
        Icons.location_on_outlined,
        t('Choose a city', 'ከተማ ይምረጡ'),
        () async {
          await _selectPrayerCity();
        },
        keywords: 'location prayer',
      ),
      AppTool(
        'quran',
        ToolGroup.quran,
        Icons.menu_book_rounded,
        t('Continue Quran', 'ቁርአን ማንበብ ይቀጥሉ'),
        () => _openTab(1),
        keywords: 'read mushaf',
      ),
      AppTool(
        'listen',
        ToolGroup.quran,
        Icons.headphones_rounded,
        t('Listen', 'ያዳምጡ'),
        () => _openReader(ReaderTool.listen),
        keywords: 'audio player recitation quran',
      ),
      AppTool(
        'lookup',
        ToolGroup.quran,
        Icons.manage_search_rounded,
        strings.goToPage(),
        () => _openReader(ReaderTool.lookup),
        keywords: 'surah juz hizb verse ayah',
      ),
      AppTool(
        'map',
        ToolGroup.quran,
        Icons.map_outlined,
        t('Reading map', 'የንባብ ካርታ'),
        () => _openReader(ReaderTool.map),
        keywords: 'pages progress',
      ),
      AppTool(
        'bookmark',
        ToolGroup.quran,
        Icons.bookmark_border_rounded,
        strings.goToBookmark(),
        () => _openReader(ReaderTool.bookmark),
      ),
      AppTool(
        'ayah',
        ToolGroup.quran,
        Icons.touch_app_outlined,
        t('Ayah actions', 'የአንቀጽ ተግባራት'),
        () => _openReader(ReaderTool.ayah),
        keywords: 'verse tafsir meaning notes highlight',
      ),
      AppTool(
        'translation',
        ToolGroup.quran,
        Icons.translate,
        strings.translationLanguage(),
        () => _openReader(ReaderTool.translation),
      ),
      AppTool(
        'library',
        ToolGroup.learn,
        Icons.search_rounded,
        t('Library search', 'የቤተ መጻሕፍት ፍለጋ'),
        _openLibrary,
        keywords: 'tafsir books',
      ),
      AppTool(
        'verses',
        ToolGroup.learn,
        Icons.school_outlined,
        t('Search and study', 'ፍለጋ እና ጥናት'),
        () => _openReader(ReaderTool.study),
        keywords: 'quran saved practice review memory notes',
      ),
      AppTool(
        'options',
        ToolGroup.quran,
        Icons.text_fields_rounded,
        t('Reader settings', 'የንባብ ቅንብሮች'),
        () => _openReader(ReaderTool.options),
        keywords: 'text layout',
      ),
      AppTool(
        'journey',
        ToolGroup.quran,
        Icons.insights_outlined,
        t('Reading journey', 'የንባብ ጉዞ'),
        () => push((_) => JourneyScreen(KhatmahStore(_prefs))),
        keywords: 'statistics history streak',
      ),
      if (KhatmahStore(_prefs).plan.remaining > 0)
        AppTool(
          'pace',
          ToolGroup.quran,
          Icons.speed_rounded,
          t('Adjust pace', 'ፍጥነት አስተካክል'),
          () => push((_) => RecoveryScreen(KhatmahStore(_prefs))),
        ),
      AppTool(
        'routineReading',
        ToolGroup.quran,
        Icons.schedule,
        t('Reading routine', 'የንባብ ልማድ'),
        () => push((_) => ScheduleSettings(KhatmahStore(_prefs))),
      ),
      AppTool(
        'printLog',
        ToolGroup.quran,
        Icons.edit_note_outlined,
        t('Print log', 'የንባብ መዝገብ'),
        () => push((_) => SessionLog(KhatmahStore(_prefs))),
      ),
      AppTool(
        'revision',
        ToolGroup.quran,
        Icons.repeat_rounded,
        t('Revision', 'ክለሳ'),
        () => push((_) => SessionLog(KhatmahStore(_prefs), revision: true)),
      ),
      AppTool(
        'planAlerts',
        ToolGroup.quran,
        Icons.alarm_outlined,
        t('Reading reminders', 'የንባብ ማሳሰቢያዎች'),
        () => push((_) => AlertOptions(KhatmahStore(_prefs))),
      ),
      AppTool(
        'tasks',
        ToolGroup.daily,
        Icons.task_alt_outlined,
        strings.dailyChecklist(),
        () => showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: StatefulBuilder(
                builder: (_, refresh) => _tasks(strings, refresh: refresh),
              ),
            ),
          ),
        ),
      ),
      ...moreTools(context, _prefs),
      AppTool(
        'language',
        ToolGroup.settings,
        Icons.language,
        strings.languageLabel(),
        _showLanguageSheet,
      ),
      AppTool(
        'customize',
        ToolGroup.settings,
        Icons.dashboard_customize_outlined,
        t('Customize Home', 'መነሻን ያስተካክሉ'),
        _sections,
      ),
      AppTool(
        'recitations',
        ToolGroup.settings,
        Icons.cloud_download_outlined,
        t('Recitation downloads', 'የንባብ ድምፅ ማውረጃ'),
        () => push((_) => const RecitationDownloadsScreen()),
        keywords: 'audio offline',
      ),
      AppTool(
        'commentary',
        ToolGroup.settings,
        Icons.library_books_outlined,
        t('Tafsir downloads', 'የተፍሲር ማውረጃ'),
        () => push((_) => const StudyDownloads()),
        keywords: 'study commentary offline',
      ),
    ];
  }

  Future<void> _allFeatures(List<AppTool> tools) async {
    final tool = await Navigator.push<AppTool>(
      context,
      MaterialPageRoute(builder: (_) => FeatureDirectory(tools: tools)),
    );
    if (tool != null && mounted) await tool.open();
  }

  Widget _cityPrompt(String detail) {
    final checking = _location?.status == LocationStatus.checking;
    return LayoutBuilder(
      builder: (context, box) {
        final compact =
            box.maxWidth < 316 ||
            MediaQuery.textScalerOf(context).scale(14) > 17;
        return SkyPanel(
          phase: SkyPhase.night,
          compact: compact,
          child: Padding(
            padding: EdgeInsetsDirectional.only(
              top: 10,
              end: compact ? 0 : 104,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  words(context, 'Prayer times', 'የሰላት ሰዓት'),
                  style: const TextStyle(
                    color: Color(0xffd6e7ff),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  words(context, 'Set your location', 'ቦታዎን ይምረጡ'),
                  style: const TextStyle(
                    fontSize: 25,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail,
                  style: const TextStyle(fontSize: 14, height: 1.35),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.my_location, size: 19),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffffdc9b),
                    foregroundColor: const Color(0xff102641),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  onPressed: checking
                      ? null
                      : () => usePrayerDevice(context, _prefs),
                  label: Text(
                    checking
                        ? AppStrings.of(context).t('checking')
                        : words(context, 'Use my location', 'ያለሁበትን ቦታ ተጠቀም'),
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.location_city_outlined, size: 18),
                  onPressed: _selectPrayerCity,
                  label: Text(words(context, 'Select city', 'ከተማ ይምረጡ')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _azkarProgress() {
    final now = DateTime.now();
    final day = dayKey(now);
    String t(String a, String b) => words(context, a, b);
    String status(int i) {
      final key = 'azkar.$day.$i';
      final count = _prefs.getInt('$key.count') ?? 0;
      final goal =
          _prefs.getInt('$key.target') ?? _prefs.getInt('azkar.goal.$i') ?? 1;
      if (count >= goal || DailyChecklist.sessionDone(_prefs, day, i)) {
        return t('Completed', 'ተጠናቋል');
      }
      return count == 0
          ? t('Start', 'ጀምር')
          : t(
              interfaceText(context, "Continue {v0}/{v1}", [count, goal]),
              'ቀጥል $count/$goal',
            );
    }

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Theme.of(
          context,
        ).colorScheme.secondary.withValues(alpha: .12),
        foregroundColor: Theme.of(context).colorScheme.secondary,
        child: Icon(
          now.hour < 15 ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined,
        ),
      ),
      title: Text(
        t('Daily Azkar', 'የዕለት አዝካር'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      subtitle: Text(
        "${t('Morning', 'ጠዋት')} · ${status(0)}   ${t('Evening', 'ማታ')} · ${status(1)}",
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => _openTab(3),
    );
  }

  bool _openingReport = false;

  Future<void> _continueHadith() async {
    if (_openingReport) return;
    setState(() => _openingReport = true);
    try {
      await resumeHadith(context, _prefs);
    } finally {
      if (mounted) setState(() => _openingReport = false);
    }
  }

  List<Widget> _continueReading() {
    String t(String en, String am) => words(context, en, am);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final id = lastHadith(_prefs);
    final chapter = _prefs.get('seerah.last');
    final complete = (_prefs.getStringList('seerah.read') ?? const <String>[])
        .toSet()
        .where(
          (s) =>
              int.tryParse(s) != null &&
              int.parse(s) >= 0 &&
              int.parse(s) < studies.length,
        )
        .length;
    return [
      if (id != null)
        ListTile(
          leading: CircleAvatar(
            backgroundColor: colors.secondary.withValues(alpha: .12),
            foregroundColor: colors.secondary,
            child: const Icon(Icons.library_books_outlined),
          ),
          title: Text(
            t('Continue Hadith', 'ሐዲስ ማንበብ ይቀጥሉ'),
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Text(hadithName(id)),
          trailing: _openingReport
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.chevron_right_rounded),
          onTap: _openingReport ? null : _continueHadith,
        ),
      if (chapter is int && chapter >= 0 && chapter < studies.length)
        ListTile(
          leading: CircleAvatar(
            backgroundColor: colors.primaryContainer,
            foregroundColor: colors.onPrimaryContainer,
            child: const Icon(Icons.history_edu),
          ),
          title: Text(
            t('Continue Seerah', 'ሲራ ማንበብ ይቀጥሉ'),
            style: theme.textTheme.titleMedium,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t(
                  interfaceText(context, "Chapter {v0} · {v1} of {v2} read", [
                    chapter + 1,
                    complete,
                    studies.length,
                  ]),
                  'ምዕራፍ ${chapter + 1} · ከ${studies.length} የተነበቡ $complete',
                ),
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: complete / studies.length,
                minHeight: 5,
                borderRadius: BorderRadius.circular(6),
                semanticsLabel: t('Chapters read', 'የተነበቡ ምዕራፎች'),
              ),
            ],
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const Seerah(resume: true)),
          ),
        ),
    ];
  }

  Future<void> _sections() async {
    String t(String a, String b) => words(context, a, b);
    final choices = {
      'resume': t('Continue Quran', 'ቁርአን ማንበብ ይቀጥሉ'),
      'azkar': t('Daily Azkar', 'ዕለታዊ አዝካር'),
      'lesson': t('Daily lesson', 'ዕለታዊ ትምህርት'),
      'collections': t('Seerah and Hadith', 'ሲራ እና ሐዲስ'),
      'tasks': AppStrings.of(context).dailyChecklist(),
    };
    final selected =
        (_prefs.getStringList('home.sections') ?? choices.keys.toList())
            .toSet();
    var guidance = _prefs.getBool('home.guidance') ?? false;
    var feedback = _prefs.getBool('reading.feedback') ?? false;
    var reading = _prefs.getBool('home.libraryResume') ?? true;
    final streakStore = StreakStore(_prefs);
    final streakShown = streakStore.shown;
    var streak = streakShown;
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, update) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  children: [
                    Text(
                      t('Customize Home', 'መነሻን ያስተካክሉ'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final item in choices.entries)
                      CheckboxListTile(
                        value: selected.contains(item.key),
                        title: Text(item.value),
                        onChanged: (v) => update(() {
                          if (v == true) {
                            selected.add(item.key);
                          } else {
                            selected.remove(item.key);
                          }
                        }),
                      ),
                    const Divider(),
                    SwitchListTile(
                      title: Text(
                        interfaceText(context, 'Daily Baraka Streak'),
                      ),
                      subtitle: Text(
                        interfaceText(
                          context,
                          'Hiding it keeps your private history.',
                        ),
                      ),
                      value: streak,
                      onChanged: (v) => update(() => streak = v),
                    ),
                    SwitchListTile(
                      title: Text(t('Resume library reading', 'ንባብ ይቀጥሉ')),
                      subtitle: Text(
                        t(
                          'Show your last Hadith and Seerah chapter on Home.',
                          'የመጨረሻውን ሐዲስና የሲራ ምዕራፍ በመነሻ ገጽ ላይ አሳይ።',
                        ),
                      ),
                      value: reading,
                      onChanged: (v) => update(() => reading = v),
                    ),
                    SwitchListTile(
                      title: Text(
                        t('Time-based Home suggestions', 'ጊዜን የተከተሉ ጥቆማዎች'),
                      ),
                      subtitle: Text(
                        t(
                          'Use your prayer times, Friday and Ramadan settings. Hidden in Simple Home.',
                          'የሰላት ሰዓት፣ የዓርብና የረመዳን ቅንብሮችን ይጠቀማል።',
                        ),
                      ),
                      value: guidance,
                      onChanged: (v) => update(() => guidance = v),
                    ),
                    SwitchListTile(
                      title: Text(t('Reading feedback', 'የንባብ ንዝረት')),
                      subtitle: Text(
                        t(
                          'A gentle vibration for bookmarks and completed items.',
                          'ዕልባት ሲጨመር ወይም ሲጠናቀቅ ቀላል ንዝረት።',
                        ),
                      ),
                      value: feedback,
                      onChanged: (v) => update(() => feedback = v),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                child: FilledButton(
                  onPressed: () => Navigator.pop(sheet, selected.toList()),
                  child: Text(t('Save', 'አስቀምጥ')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (result != null && mounted) {
      await Future.wait([
        _prefs.setStringList('home.sections', result),
        _prefs.setBool('home.guidance', guidance),
        _prefs.setBool('home.libraryResume', reading),
        _prefs.setBool('reading.feedback', feedback),
      ]);
      if (streak != streakShown) {
        try {
          await streakStore.setHidden(!streak);
        } catch (_) {
          if (mounted) showProblem(context, AppProblem.storage);
        }
      }
      if (mounted) setState(() {});
    }
  }

  Widget _lesson() => ListTile(
    leading: CircleAvatar(
      backgroundColor: Theme.of(context).colorScheme.tertiaryContainer,
      child: Icon(
        Icons.auto_stories_outlined,
        color: Theme.of(context).colorScheme.onTertiaryContainer,
      ),
    ),
    title: Text(
      words(context, 'Daily lesson', 'ዕለታዊ ትምህርት'),
      style: Theme.of(context).textTheme.titleMedium,
    ),
    subtitle: Text(
      words(
        context,
        'A word, a verse and a practice session',
        'ቃል፣ አንቀጽ እና ልምምድ',
      ),
    ),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () => Navigator.pushNamed(context, '/lesson'),
  );

  Widget _planCard() => HomeJourney(_prefs);

  Widget _resume() {
    final strings = AppStrings.of(context);
    final page = _prefsReady
        ? (_prefs.getInt('quran_current_page') ?? 1).clamp(1, 604)
        : 1;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: () => _openTab(1),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Icon(Icons.menu_book_rounded, color: scheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(
                        words(context, 'Continue Quran', 'ቁርአን ማንበብ ይቀጥሉ'),
                        style: theme.textTheme.titleMedium,
                      ),
                      Text(
                        strings.pageLabel(page),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: scheme.primary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLocationRequiredCard() => _cityPrompt(
    _lat != null && _lng != null
        ? words(
            context,
            'Check your city and phone time zone.',
            'ከተማዎን እና ሰዓቱን ያረጋግጡ።',
          )
        : words(
            context,
            'Use your location or choose a city for prayer times.',
            'የሰላት ሰዓትን ለማየት ያሉበትን ቦታ ይጠቀሙ ወይም ከተማ ይምረጡ።',
          ),
  );

  String _localizePrayerName(String name, AppStrings strings) {
    switch (name.toLowerCase()) {
      case 'fajr':
        return strings.t('prayer_fajr');
      case 'dhuhr':
        return strings.t('prayer_dhuhr');
      case 'asr':
        return strings.t('prayer_asr');
      case 'maghrib':
        return strings.t('prayer_maghrib');
      case 'isha':
        return strings.t('prayer_isha');
      default:
        return name;
    }
  }

  Widget _header(String date, List<AppTool> tools) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppStrings.of(context);
    final brand = Row(
      children: [
        Container(
          height: 36,
          width: 36,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            color: colors.primary,
          ),
          child: Icon(Icons.mosque_rounded, size: 23, color: colors.onPrimary),
        ),
        const SizedBox(width: 9),
        Flexible(
          child: Text(
            strings.appTitle(),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 23,
              fontWeight: FontWeight.w900,
              letterSpacing: -.8,
            ),
          ),
        ),
      ],
    );
    final search = IconButton(
      tooltip: words(context, 'Library search', 'የቤተ መጻሕፍት ፍለጋ'),
      icon: const Icon(Icons.search_rounded, size: 26),
      onPressed: _openLibrary,
    );
    final allLabel = words(context, 'All features', 'ሁሉም ባህሪያት');
    final all = FilledButton.icon(
      onPressed: _prefsReady ? () => _allFeatures(tools) : null,
      icon: const Icon(Icons.grid_view_rounded, size: 19),
      label: Text(allLabel),
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: const StadiumBorder(),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final labelWidth = TextPainter(
          text: TextSpan(text: allLabel, style: theme.textTheme.labelLarge),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final narrow =
            box.maxWidth < labelWidth.width + 265 ||
            box.maxWidth <
                330 * MediaQuery.textScalerOf(context).scale(14) / 14;
        labelWidth.dispose();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (ModalRoute.of(context)?.canPop == true) const BackButton(),
                Expanded(child: brand),
                search,
                if (!narrow) ...[const SizedBox(width: 4), all],
              ],
            ),
            if (narrow) ...[const SizedBox(height: 8), all],
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    child: InkWell(
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CalendarScreen(),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 48),
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_outlined,
                              size: 16,
                              color: colors.onSurfaceVariant,
                            ),
                            const SizedBox(width: 7),
                            Flexible(
                              child: Text(
                                date,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: colors.onSurfaceVariant,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.chevron_right,
                              color: colors.onSurfaceVariant,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.language_rounded, size: 21),
                  tooltip: strings.languageLabel(),
                  onPressed: _showLanguageSheet,
                ),
                IconButton(
                  icon: const Icon(Icons.info_outline_rounded, size: 21),
                  tooltip: words(context, 'Sources and review', 'ምንጮች እና ግምገማ'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SourceStatus()),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _today(List<Widget> rows) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                words(context, 'Today', 'ዛሬ'),
                style: theme.textTheme.titleMedium,
              ),
            ),
            Flexible(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: _sections,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(words(context, 'Customize Home', 'መነሻን ያስተካክሉ')),
                ),
              ),
            ),
          ],
        ),
        if (rows.isNotEmpty)
          Card(
            clipBehavior: Clip.antiAlias,
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, row) in rows.indexed) ...[
                  if (i != 0)
                    Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: theme.colorScheme.outlineVariant,
                    ),
                  row,
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _tasks(AppStrings strings, {StateSetter? refresh}) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final done = _checklist.where((item) => item.checked).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        strings.dailyChecklist(),
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$done / ${_checklist.length}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: done / _checklist.length,
                  semanticsLabel: strings.dailyChecklist(),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                ),
              ],
            ),
          ),
          for (final item in _checklist)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              value: item.checked,
              title: Text(
                _checklistLabel(item.id, strings, _quranPagesPerPrayer),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: item.checked
                      ? colors.onSurfaceVariant
                      : colors.onSurface,
                  decoration: item.checked ? TextDecoration.lineThrough : null,
                ),
              ),
              onChanged: (val) {
                setState(() => item.checked = val ?? false);
                refresh?.call(() {});
                if (val == true) readingFeedback(_prefs);
                DailyChecklist.write(
                  _prefs,
                  ProgressResetService.formatDate(DateTime.now()),
                  item.id,
                  item.checked,
                  _quranPagesPerPrayer,
                );
              },
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    bool shown(String id) =>
        _prefsReady &&
        (_prefs.getStringList('home.sections')?.contains(id) ?? true);
    final today = DateTime.now();
    final shift = hijriShift(_prefsReady ? _prefs : null);
    final calendar = CalendarText(strings.language, shift);
    final hijri = hijriOn(today, shift);
    final isRamadan = hijri.hMonth == 9;
    final inspirationIndex = hijri.hDay;
    final dailyAyah = _dailyAyahForLanguage(strings.language);
    final duaItems = duasForLanguage(strings.language);
    final hadithItems = hadithForLanguage(strings.language);
    final inspirationItems = <DailyText>[
      dailyAyah == null
          ? DailyText(
              title: strings.t('ayah_of_day'),
              text: strings.t(
                _dailyAyahSurah == null
                    ? 'ayah_loading'
                    : 'meaning_unavailable',
              ),
              source: '',
            )
          : DailyText(
              title: strings.t('ayah_of_day'),
              text: dailyAyah.text,
              source: dailyAyah.source,
            ),
      duaItems[inspirationIndex % duaItems.length],
      hadithItems[inspirationIndex % hadithItems.length],
    ];

    // Re-read the visible positions when a reader above Home closes.
    if (ModalRoute.isCurrentOf(context) != false) _scheduleRoundsSyncIfNeeded();

    if (_prefsReady) {
      _readChecklist();
    }

    final tools = _prefsReady ? _tools() : <AppTool>[];
    final date =
        '${calendar.short.format(today)}\n'
        '${words(context, 'Estimated', 'ግምት')} · ${calendar.lunar(today)}';
    return ValueListenableBuilder(
      valueListenable: simpleHome,
      builder: (context, simple, _) => Scaffold(
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _header(date, tools),
                          const SizedBox(height: 4),
                          if (!_prefsReady)
                            loadFailure ?? const LinearProgressIndicator()
                          else ...[
                            _buildTimingSection(theme),
                            ValueListenableBuilder(
                              valueListenable: NotificationService
                                  .instance
                                  .prayerUpdateFailed,
                              builder: (context, failed, _) {
                                if (!failed ||
                                    (_prefs.getStringList('prayer.alerts') ??
                                            [])
                                        .isEmpty) {
                                  return const SizedBox.shrink();
                                }
                                return ListTile(
                                  leading: Icon(
                                    Icons.notifications_paused_outlined,
                                    color: theme.colorScheme.error,
                                  ),
                                  title: Text(
                                    words(
                                      context,
                                      'Prayer alerts need attention',
                                      'የሰላት ማሳወቂያ ያረጋግጡ',
                                    ),
                                  ),
                                  subtitle: Text(
                                    words(
                                      context,
                                      'The schedule could not be refreshed. Tap to check settings.',
                                      'መርሐ ግብሩ አልታደሰም። ቅንብሩን ያረጋግጡ።',
                                    ),
                                  ),
                                  onTap: () => _openPrayerTool(qibla: false),
                                );
                              },
                            ),
                            if (_prefs.getBool('travel.watch') == true)
                              TravelNotice(_prefs),
                            if (shown('resume')) _resume(),
                            const SizedBox(height: 6),
                            HomeShortcuts(
                              tools: tools,
                              prefs: _prefs,
                              showCollections: !simple && shown('collections'),
                            ),
                            StreakCard(_prefs, openTab: _openTab),
                            const SizedBox(height: 6),
                            _today([
                              if (shown('azkar'))
                                ListTile(
                                  leading: const Icon(
                                    Icons.sentiment_satisfied_alt_rounded,
                                  ),
                                  title: Text(
                                    words(
                                      context,
                                      'What are you feeling?',
                                      'ምን እየተሰማዎት ነው?',
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () => openFeelings(context, _prefs),
                                ),
                              if (!simple &&
                                  _prefs.getBool('home.guidance') == true)
                                if (_getPrayerTimes(
                                      today,
                                      _prefs.getString('prayer.city'),
                                    )
                                    case final times?)
                                  TodayTools(
                                    _prefs,
                                    now: today,
                                    times: times,
                                    embedded: true,
                                  )
                                else
                                  ListTile(
                                    leading: const Icon(
                                      Icons.location_city_outlined,
                                    ),
                                    title: Text(
                                      words(
                                        context,
                                        'Choose a city for suggestions',
                                        'ለጥቆማዎች ከተማ ይምረጡ',
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                    ),
                                    onTap: _selectPrayerCity,
                                  ),
                              if (!simple &&
                                  (_prefs.getBool('home.libraryResume') ??
                                      true))
                                ..._continueReading(),
                              if (shown('azkar')) _azkarProgress(),
                              if (!simple && shown('lesson')) _lesson(),
                            ]),
                            if (shown('resume')) ...[
                              const SizedBox(height: 10),
                              _planCard(),
                            ],
                          ],
                          const SizedBox(height: 12),
                          if (!simple && shown('tasks')) ...[
                            if (dailyContentReady) ...[
                              if (isRamadan) ...[
                                _buildNiyyahCard(theme),
                                const SizedBox(height: 24),
                              ],
                              Text(
                                strings.todaysInspiration(),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 220,
                                child: PageView.builder(
                                  controller: _inspirationController,
                                  itemCount: inspirationItems.length,
                                  onPageChanged: (index) {
                                    setState(() => _inspirationPage = index);
                                  },
                                  itemBuilder: (context, index) {
                                    return SingleChildScrollView(
                                      child: AyahCard(
                                        item: inspirationItems[index],
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 10),
                              _buildInspirationDots(
                                theme,
                                inspirationItems.length,
                              ),
                              const SizedBox(height: 24),
                            ],
                            _tasks(strings),
                            if (dailyContentReady) _buildSunnahTip(),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSunnahTip() {
    final strings = AppStrings.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: Theme.of(context).colorScheme.tertiaryContainer,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.tips_and_updates,
            color: Theme.of(context).colorScheme.tertiary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              DateTime.now().hour > 16
                  ? strings.sunnahTipEvening()
                  : strings.sunnahTipMorning(),
              style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNiyyahCard(ThemeData theme) {
    final strings = AppStrings.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: theme.colorScheme.primaryContainer,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.auto_awesome,
                color: theme.colorScheme.onPrimaryContainer,
                size: 18,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  strings.dailyNiyyah(),
                  style: TextStyle(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            strings.niyyahText(),
            style: TextStyle(
              color: theme.colorScheme.onPrimaryContainer,
              fontSize: 16,
              fontStyle: FontStyle.italic,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspirationDots(ThemeData theme, int count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (index) {
        final isActive = index == _inspirationPage;
        return GestureDetector(
          onTap: () {
            _inspirationController.animateToPage(
              index,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeInOut,
            );
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: isActive ? 18 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: isActive
                  ? theme.colorScheme.primary
                  : theme.colorScheme.primary.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }),
    );
  }
}

class _ChecklistEntry {
  _ChecklistEntry({required this.id});

  final String id;
  bool checked = false;
}
