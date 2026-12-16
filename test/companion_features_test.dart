import 'dart:convert';
import 'dart:io';
import 'package:adhan/adhan.dart';
import 'package:baraka30/screens/word_study.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/prayer_schedule.dart';
import 'package:baraka30/services/study_index.dart';
import 'package:baraka30/widgets/journal_month.dart';
import 'package:baraka30/widgets/sky_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('The sky follows actual city prayer and daylight transitions', () {
    final method = CalculationMethod.muslim_world_league;
    final times = calculate(
      Coordinates(24.71, 46.68),
      DateTime.utc(2026, 12, 16),
      false,
      method: method,
    )!;
    final light = Daylight.from(times, method)!;
    SkyPhase phase(DateTime now) => skyPhase(now, times, light);
    expect(
      phase(times.fajr.subtract(const Duration(seconds: 1))),
      SkyPhase.night,
    );
    expect(phase(times.fajr), SkyPhase.dawn);
    expect(phase(light.sunrise), SkyPhase.sunrise);
    expect(phase(times.dhuhr), SkyPhase.day);
    expect(phase(times.asr), SkyPhase.afternoon);
    expect(phase(light.sunset), SkyPhase.sunset);
    expect(phase(times.isha), SkyPhase.night);
  });

  test(
    'Study questions keep source IDs, rank synonyms, and allow no match',
    () {
      final index = StudyIndex()
        ..insert(5, 'be patient')
        ..insert(2, 'mercy')
        ..insert(3, 'prayer and patience');
      expect(index.find('What does the Quran say about patience?'), [3, 5]);
      expect(index.find('How do I pray?'), [3]);
      expect(index.find('unlisted terms'), isEmpty);
      expect(index.find(''), isEmpty);
    },
  );

  test('Every word lesson is keyed to one verse, with no empty glosses', () {
    final seen = <String>{};
    int count = 0;
    for (final line in File('assets/data/word_study.txt').readAsLinesSync()) {
      final parts = line.split('\t');
      expect(seen.add(parts.first), isTrue);
      final words = (jsonDecode(parts.last) as List)[1] as List;
      expect(words, isNotEmpty);
      expect(
        words.every(
          (p) =>
              p.length == 2 &&
              (p[0] as String).trim().isNotEmpty &&
              (p[1] as String).trim().isNotEmpty,
        ),
        isTrue,
      );
      count += words.length;
    }
    expect(seen.length, 6236);
    expect(count, 77430);
    expect(
      LessonWords.day(DateTime(2026, 2, 1)) -
          LessonWords.day(DateTime(2026, 1, 31)),
      1,
    );
  });

  testWidgets(
    'Calendar reflects only saved days and supports leap day selection',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'journal.2024-02-03': ['fajr'],
        'journal.2024-02-04': ['paused'],
      });
      final prefs = await SharedPreferences.getInstance();
      DateTime? selected;
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: Scaffold(
              body: JournalMonth(
                date: DateTime(2024, 2),
                hijri: false,
                onHijriChanged: (_) {},
                prefs: prefs,
                select: (d) => selected = d,
              ),
            ),
          ),
        ),
      );
      expect(
        find.textContaining('Days with entries this month · 1'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('calendar-2024-02-29')));
      expect(selected, DateTime(2024, 2, 29));
    },
  );

  testWidgets(
    'All draft language choices persist and return English for missing strings',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      for (final l in AppLanguage.values.skip(2)) {
        await AppLanguageController().setLanguage(l);
        final restored = AppLanguageController();
        await restored.load();
        expect(restored.language, l);
        expect(l.localize('Prayer'), isNot('Prayer'));
        expect(l.localize('Unknown label'), 'Unknown label');
      }
    },
  );
}
