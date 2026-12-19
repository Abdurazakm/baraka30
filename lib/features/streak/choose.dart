import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart' show QuranLanguage;
import 'package:shared_preferences/shared_preferences.dart';

import '../../screens/azkar_screen.dart' show dailyChanges;
import '../../screens/hadith_library.dart';
import '../../screens/passage_screen.dart';
import '../../screens/quran_screen.dart';
import '../../screens/routine_settings.dart' show readChapter;
import '../../screens/seerah.dart';
import '../../services/app_errors.dart';
import '../../services/app_language.dart';
import '../../services/daily_checklist.dart';
import '../../services/interface_text.dart';
import '../../widgets/recovery.dart';
import '../library/catalog.dart';
import '../library/hub.dart';
import '../library/subjects.dart';
import 'records.dart';
import 'store.dart';

/// What completes each activity, in the reader's own words.
String streakGuidance(StreakActivity activity) => switch (activity) {
  StreakActivity.quran => 'Read one page, with or without a plan.',
  StreakActivity.listening => 'Listen for five minutes in one day.',
  StreakActivity.morning => 'Complete the morning session.',
  StreakActivity.evening => 'Complete the evening session.',
  StreakActivity.tasbih => 'Complete a counting target.',
  StreakActivity.salah => 'Mark a prayer after you have prayed it.',
  StreakActivity.hadith => 'Read one Hadith, then tap Finish reading.',
  StreakActivity.tafsir => 'Read a passage, then tap Finish reading.',
  StreakActivity.seerah => 'Complete one episode or reading session.',
  StreakActivity.essentials => 'Complete one lesson.',
  StreakActivity.sahaba ||
  StreakActivity.prophets => 'Complete one reading session.',
  StreakActivity.night => 'Mark the night prayer after you have prayed it.',
};

Future<void> chooseStreakActivity(
  BuildContext context,
  SharedPreferences prefs, {
  ValueChanged<int>? openTab,
}) async {
  final store = StreakStore(prefs);
  final done = store.day(StreakStore.today).activities.toSet();
  final offered = await _offered();
  if (!context.mounted) return;
  final chosen = await showModalBottomSheet<StreakActivity>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                interfaceText(context, 'Choose an activity'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                interfaceText(
                  context,
                  'Any one of these completes today. Choose what suits you.',
                ),
              ),
            ),
            for (final activity in offered)
              ListTile(
                key: ValueKey('streak-${activity.name}'),
                leading: Icon(activity.icon),
                title: Text(interfaceText(context, activity.label)),
                subtitle: Text(
                  interfaceText(context, streakGuidance(activity)),
                ),
                trailing: done.contains(activity)
                    ? Icon(
                        Icons.check_circle,
                        semanticLabel: interfaceText(
                          context,
                          'Completed today',
                        ),
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.pop(sheet, activity),
              ),
          ],
        ),
      ),
    ),
  );
  if (chosen == null || !context.mounted) return;
  await openStreakActivity(context, prefs, chosen, openTab: openTab);
}

/// The last passage studied, or the opening of the Quran.
(int, int) _lastStudied(SharedPreferences prefs) {
  final saved = prefs.get('reader.studied');
  final parts = saved is String
      ? saved.split(':').map(int.tryParse).toList()
      : const <int?>[];
  if (parts case [
    final int surah,
    final int ayah,
  ] when surah >= 1 && surah <= 114 && ayah >= 1 && ayah <= 286) {
    return (surah, ayah);
  }
  return (1, 1);
}

Future<void> openStreakActivity(
  BuildContext context,
  SharedPreferences prefs,
  StreakActivity activity, {
  ValueChanged<int>? openTab,
}) async {
  Future<void> push(Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  switch (activity) {
    case StreakActivity.quran:
      if (openTab == null) {
        await Navigator.pushNamed(context, '/quran');
      } else {
        Navigator.of(context).popUntil((route) => route.isFirst);
        openTab(1);
      }
    case StreakActivity.listening:
      await push(const QuranScreen(tool: ReaderTool.listen));
    case StreakActivity.morning || StreakActivity.evening:
      try {
        await readChapter(
          context,
          prefs,
          activity == StreakActivity.morning ? 133 : 134,
        );
      } catch (_) {
        if (context.mounted) showProblem(context, AppProblem.load);
      }
    case StreakActivity.tasbih:
      await Navigator.pushNamed(context, '/dhikr');
    case StreakActivity.salah || StreakActivity.night:
      await markPrayers(
        context,
        prefs,
        night: activity == StreakActivity.night,
      );
    case StreakActivity.hadith:
      await push(const HadithLibrary());
    case StreakActivity.tafsir:
      final at = _lastStudied(prefs);
      await push(
        PassageScreen(
          surah: at.$1,
          ayah: at.$2,
          prefs: prefs,
          language: AppStrings.of(context).language == AppLanguage.amharic
              ? QuranLanguage.amharic
              : QuranLanguage.english,
          tafsir: true,
        ),
      );
    case StreakActivity.seerah:
      await push(const Seerah());
    case StreakActivity.essentials:
      await openLibraryArea(context, LibraryArea.essentials);
    case StreakActivity.sahaba:
      await openLibraryArea(context, LibraryArea.sahaba);
    case StreakActivity.prophets:
      await openLibraryArea(context, LibraryArea.prophets);
  }
}

/// Offer a library activity only once something has been published for it.
Future<Set<StreakActivity>> _offered() async {
  final areas = <LibraryArea>{};
  try {
    final catalog = await LibraryCatalog.load();
    areas.addAll(catalog.editions.map((e) => e.area));
  } on Exception {
    // The other activities never depend on the library.
  }
  return {
    for (final activity in StreakActivity.values)
      if (switch (activity) {
        StreakActivity.essentials => areas.contains(LibraryArea.essentials),
        StreakActivity.sahaba => areas.contains(LibraryArea.sahaba),
        StreakActivity.prophets => areas.contains(LibraryArea.prophets),
        _ => true,
      })
        activity,
  };
}

/// Edits the same daily checklist shown on Home. The streak only follows it.
Future<void> markPrayers(
  BuildContext context,
  SharedPreferences prefs, {
  bool night = false,
}) {
  final strings = AppStrings.of(context);
  final items = night
      ? {'taraweeh': strings.checklistTaraweeh()}
      : {
          'fajr': strings.prayerFajr(),
          'dhuhr': strings.prayerDhuhr(),
          'asr': strings.prayerAsr(),
          'maghrib': strings.prayerMaghrib(),
          'isha': strings.prayerIsha(),
        };
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheet) => StatefulBuilder(
      builder: (sheet, update) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  interfaceText(
                    context,
                    night ? 'Mark the night prayer' : 'Mark your prayers',
                  ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final item in items.entries)
                CheckboxListTile(
                  title: Text(item.value),
                  value: DailyChecklist.checked(
                    prefs,
                    StreakStore.today,
                    item.key,
                  ),
                  onChanged: (value) async {
                    try {
                      await DailyChecklist.write(
                        prefs,
                        StreakStore.today,
                        item.key,
                        value ?? false,
                        ((prefs.getInt('quran_rounds_goal') ?? 1) * 604 / 150)
                            .ceil(),
                      );
                      dailyChanges.value++;
                    } catch (_) {
                      if (context.mounted) {
                        showProblem(context, AppProblem.storage);
                      }
                    }
                    if (sheet.mounted) update(() {});
                  },
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Text(
                  interfaceText(
                    context,
                    'These are the same private checklist entries shown on Home.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
