import 'package:flutter/services.dart';
import 'package:baraka30/screens/dhikr_screen.dart';
import 'package:baraka30/screens/azkar_screen.dart';
import 'package:baraka30/screens/calendar_screen.dart';
import 'package:baraka30/screens/journal_screen.dart';
import 'package:baraka30/screens/local_goals.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:baraka30/screens/recall.dart';
import 'package:baraka30/screens/source_status.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget shell(Widget screen, {double scale = 1}) => AppLanguageScope(
  controller: AppLanguageController(),
  child: MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(scale)),
      child: screen,
    ),
  ),
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences p;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'quran_current_page': 16,
      'quran_rounds_goal': 2,
    });
    p = await SharedPreferences.getInstance();
  });
  testWidgets(
    'personal counter persists, supports undo and hides pending wording',
    (tester) async {
      await p.setBool('dhikr_vibration_enabled', false);
      await p.setInt('tasbih.personal.count', 0);
      await tester.pumpWidget(shell(const DhikrScreen(), scale: 2));
      await tester.pumpAndSettle();
      expect(find.text('SubhanAllah'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('tasbih-add')));
      await tester.pumpAndSettle();
      expect(p.getInt('tasbih.personal.count'), 1);
      await tester.ensureVisible(find.text('Undo'));
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(p.getInt('tasbih.personal.count'), 0);
    },
  );
  test(
    'custom schedules partition rounds exactly, excluding completed ranges',
    () {
      for (final days in [1, 7, 13, 29, 30, 90, 365, 604]) {
        final pages = <int>[];
        for (int i = 1; i <= days; i++) {
          final (first, last) = pageRange(i, days, 2);
          pages.addAll([for (int n = first; n <= last; n++) n]);
        }
        expect(pages, List.generate(1208, (i) => i + 1));
        pages.removeWhere((n) => n % 5 == 0);
        final plan = redistribute(pages, days);
        expect(plan.expand((e) => e), orderedEquals(pages));
        expect(plan.first.length - plan.last.length, lessThanOrEqualTo(1));
      }
      expect(
        pageGroups([1, 2, 5, 604, 605, 606], 2),
        '1 • 1–2, 1 • 5, 1 • 604, 2 • 1–2',
      );
      expect(redistribute([4], 3), [
        [4],
        [],
        [],
      ]);
      expect(() => redistribute([], 0), throwsArgumentError);
    },
  );
  testWidgets(
    'changing duration and previewing missed days preserve the old schedule',
    (tester) async {
      // Configuring a plan also refreshes the native home-screen widget.
      const channel = MethodChannel('baraka30/khatmah');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'sync');
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await p.setBool('schedule.2.30.1', true);
      await tester.pumpWidget(shell(const ReadingPlan()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '13');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(p.getInt('schedule.days'), 13);
      await tester.ensureVisible(find.text('Replan unread pages'));
      await tester.tap(find.text('Replan unread pages'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Preview'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Preview only'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(p.getBool('schedule.2.30.1'), true);
      expect(p.getInt('quran_current_page'), 16);
    },
  );
  testWidgets('Hijri adjustment is separate from reading dates', (
    tester,
  ) async {
    await p.setString('quran_progress_date', 'fixture');
    await tester.pumpWidget(shell(const CalendarScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Calendar settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+1'));
    await tester.pumpAndSettle();
    expect(p.getInt('calendar.shift'), 1);
    expect(p.getString('quran_progress_date'), 'fixture');
    await tester.ensureVisible(find.byTooltip('Next day'));
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(find.text('Journal for this date'), findsNothing);
  });
  testWidgets('pausing preserves prior entries and other days', (tester) async {
    await p.setStringList('journal.2024-02-29', ['fast', 'voluntary']);
    await tester.pumpWidget(
      shell(JournalScreen(initial: DateTime(2024, 2, 29))),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Month to date'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Month to date'));
    await tester.pumpAndSettle();
    expect(find.text('2024-02-01 – 2024-02-29'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Pause this day'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause this day'));
    await tester.pumpAndSettle();
    expect(p.getStringList('journal.2024-02-29'), [
      'fast',
      'voluntary',
      'paused',
    ]);
    expect(p.containsKey('journal.2024-03-01'), false);
  });
  test('decimal records and whole page totals have separate validation', () {
    for (final s in ['-1', '1.234', 'NaN', '1e5', '0.00', '0', '12,1,2', '']) {
      expect(parseGoal(s, pages: false), isNull);
    }
    expect(parseGoal('3,09', pages: false), 309);
    expect(parseGoal('3.1', pages: false), 310);
    expect(parseGoal('3.1', pages: true), isNull);
    expect(parseGoal('3', pages: true), 3);
  });
  testWidgets('currency and household records remain isolated', (tester) async {
    for (final family in [false, true]) {
      await tester.pumpWidget(
        shell(LocalGoals(key: ValueKey(family), family: family)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(family ? 'Add pages' : 'Record a gift'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), family ? '7' : '8.15');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text(family ? '7 pages' : '8.15 SAR'), findsNWidgets(2));
      if (!family) {
        await tester.tap(find.text('ETB'));
        await tester.pumpAndSettle();
        expect(find.text('8.15 SAR'), findsNothing);
        expect(find.text('0.00 ETB'), findsOneWidget);
      }
    }
    final day = dayKey(DateTime.now()), month = day.substring(0, 7);
    await p.reload();
    expect(p.getStringList('local.v1.SAR.$month'), ['$day|815']);
    expect(p.getStringList('local.v1.household.$month'), ['$day|7']);
    expect(p.getInt('quran_current_page'), 16);
  });
  testWidgets('recall works locally and clears input without saving it', (
    tester,
  ) async {
    final before = p.getKeys();
    await tester.pumpWidget(
      shell(const RecallScreen(reference: 'test', arabic: 'أَلِف باء جيم')),
    );
    await tester.enterText(find.byType(TextField), 'ألف باء مختلف');
    await tester.tap(find.text('Show and compare'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Matching opening words · 2'), findsOneWidget);
    await tester.ensureVisible(find.text('Clear and retry'));
    await tester.tap(find.text('Clear and retry'));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(p.getKeys(), before);
  });
  testWidgets('review notice remains accessible at double text size', (
    tester,
  ) async {
    expect(dailyContentReady, isFalse);
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(shell(const SourceStatus(), scale: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('Independent review'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
