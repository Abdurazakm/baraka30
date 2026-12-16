import 'package:baraka30/screens/calendar_screen.dart';
import 'package:baraka30/screens/azkar_screen.dart' show dayKey;
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/baraka_calendar.dart';
import 'package:baraka30/widgets/dual_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget shell(Widget body, {AppLanguageController? language}) =>
    AppLanguageScope(
      controller: language ?? AppLanguageController(),
      child: MaterialApp(home: body),
    );

Finder day(DateTime date) => find.byKey(ValueKey('calendar-${dayKey(date)}'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'next holidays follow the adjusted date and roll over once per year',
    () {
      final anchor = DateTime(2026, 12, 16, 15);
      for (var shift = -2; shift <= 2; shift++) {
        final dates = upcomingDates(anchor, shift);
        expect(dates.map((e) => e.$2).toList(), [
          'Ramadan',
          'Eid al-Fitr',
          'Day of Arafah',
          'Eid al-Adha',
          'Ashura',
        ]);
        for (final (d, name) in dates) {
          final h = hijriOn(d, shift);
          expect(observances(h.hMonth, h.hDay), contains(name));
          expect(
            upcomingDates(DateTime(d.year, d.month, d.day, 23), shift).first,
            (d, name),
          );
          final after = upcomingDates(calendarDay(d, 1), shift);
          expect(after.last.$2, name);
          expect(hijriOn(after.last.$1, shift).hYear, h.hYear + 1);
        }
      }
      expect(
        upcomingDates(
          DateTime(2050, 12, 31),
          0,
        ).every((e) => e.$1.year <= 2050),
        true,
      );
    },
  );

  testWidgets(
    'Eids are visible, all dates expand and the countdown stays based on today',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final now = DateTime(2026, 12, 16);
      final fitr = upcomingDates(
        now,
        0,
      ).firstWhere((e) => e.$2 == 'Eid al-Fitr').$1;
      await tester.pumpWidget(shell(CalendarScreen(now: () => now)));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('occasion-Eid al-Fitr'));
      expect(row.hitTestable(), findsOneWidget);
      expect(find.text('Eid al-Adha'), findsOneWidget);
      expect(find.text('Ramadan begins'), findsNothing);
      expect(find.text('In ${daysBetween(now, fitr)} days'), findsOneWidget);
      await tester.tap(find.text('All dates'));
      await tester.pumpAndSettle();
      expect(find.text('Ramadan begins'), findsOneWidget);
      expect(find.text('Day of Arafah'), findsOneWidget);
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(
        find.text(CalendarText(AppLanguage.english, 0).full.format(fitr)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: day(fitr),
          matching: find.byIcon(Icons.star_rounded),
        ),
        findsOneWidget,
      );
      expect(find.text('In ${daysBetween(now, fitr)} days'), findsOneWidget);
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(day(now), findsOneWidget);
    },
  );

  testWidgets(
    'countdown refreshes at midnight and a future selection stays in place',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final holiday = upcomingDates(
        DateTime(2026, 12, 16),
        0,
      ).firstWhere((e) => isEid(e.$2)).$1;
      var now = holiday.subtract(const Duration(seconds: 1));
      final future = calendarDay(holiday, 12);
      await tester.pumpWidget(
        shell(CalendarScreen(initial: future, now: () => now)),
      );
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('occasion-Eid al-Fitr'));
      expect(row.hitTestable(), findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.text('Tomorrow')),
        findsOneWidget,
        reason: tester
            .widgetList<Text>(
              find.descendant(of: row, matching: find.byType(Text)),
            )
            .map((t) => t.data)
            .join(' / '),
      );
      now = holiday;
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: row, matching: find.text('Today')),
        findsOneWidget,
      );
      expect(
        find.text(CalendarText(AppLanguage.english, 0).full.format(future)),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'start of week survives reopening and changes the week boundary',
    (tester) async {
      final now = DateTime(2024, 2, 29);
      await tester.pumpWidget(shell(CalendarScreen(initial: now)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Calendar settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Monday'));
      await tester.pumpAndSettle();
      expect(calendarWeekStart(await SharedPreferences.getInstance()), 1);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(shell(CalendarScreen(initial: now)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Week view'));
      await tester.pumpAndSettle();
      expect(day(DateTime(2024, 2, 25)), findsNothing);
      expect(day(DateTime(2024, 3, 3)), findsOneWidget);
      expect(
        tester.getCenter(find.text('Mon')).dx,
        lessThan(tester.getCenter(find.text('Tue')).dx),
      );
      expect(
        tester.getCenter(day(now)).dx,
        closeTo(tester.getCenter(find.text('Thu')).dx, 1),
      );
    },
  );

  test(
    'civil fields survive month changes, leap days and sighting adjustments',
    () {
      final jan = CalendarMonth(
        DateTime.utc(2024, 1, 31),
        hijri: false,
        shift: 2,
      );
      expect(jan.move(1), DateTime(2024, 2, 29));
      expect(jan.move(-1), DateTime(2023, 12, 31));
      expect(daysBetween(DateTime.utc(2024, 2, 28), DateTime(2024, 3)), 2);
      for (var shift = -2; shift <= 2; shift++) {
        for (var year = 2000; year <= 2050; year++) {
          for (var m = 1; m <= 12; m++) {
            final d = DateTime(year, m, 20);
            final period = CalendarMonth(d, hijri: true, shift: shift);
            expect(period.jump(period.year, period.month), d);
            expect(period.length, anyOf(29, 30));
            expect(hijriOn(period.first, shift).hDay, 1);
            expect(hijriOn(period.last, shift).hDay, period.length);
            final next = CalendarMonth(
              period.move(1),
              hijri: true,
              shift: shift,
            );
            expect(next.first, calendarDay(period.last, 1));
            expect(next.month, period.month % 12 + 1);
            expect(next.day, period.day.clamp(1, next.length));
          }
        }
      }
    },
  );

  testWidgets('weekdays align in month and week views, even in a Hijri month', (
    tester,
  ) async {
    final leap = DateTime(2024, 2, 29);
    await tester.pumpWidget(shell(CalendarScreen(initial: leap)));
    await tester.pumpAndSettle();
    for (final name in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']) {
      expect(find.text(name), findsOneWidget);
    }
    void checkLeap() {
      expect(
        tester.getCenter(day(leap)).dx,
        closeTo(tester.getCenter(find.text('Thu')).dx, 1),
      );
      expect(find.text('Thursday, February 29, 2024'), findsOneWidget);
      expect(
        find.descendant(of: day(leap), matching: find.text('29')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: day(leap),
          matching: find.text('${hijriOn(leap, 0).hDay}'),
        ),
        findsOneWidget,
      );
    }

    checkLeap();
    await tester.tap(find.text('Hijri'));
    await tester.pumpAndSettle();
    checkLeap();
    final month = CalendarMonth(leap, hijri: true, shift: 0);
    expect(day(month.first), findsOneWidget);
    expect(day(month.last), findsOneWidget);
    expect(day(calendarDay(month.first, -1)), findsNothing);
    await tester.tap(find.byTooltip('Week view'));
    await tester.pumpAndSettle();
    checkLeap();
    expect(day(DateTime(2024, 2, 25)), findsOneWidget);
    expect(day(DateTime(2024, 3, 2)), findsOneWidget);
    expect(day(DateTime(2024, 3, 3)), findsNothing);
    await tester.tap(day(DateTime(2024, 3)));
    await tester.pumpAndSettle();
    expect(find.text('Friday, March 1, 2024'), findsOneWidget);
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('Friday, March 8, 2024'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    expect(day(DateTime.now()), findsOneWidget);
  });

  testWidgets(
    'month header jumps and swipes navigate in the visible calendar',
    (tester) async {
      await tester.pumpWidget(
        shell(CalendarScreen(initial: DateTime(2024, 1, 31))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('January 2024'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('February'));
      await tester.pumpAndSettle();
      expect(find.text('Thursday, February 29, 2024'), findsOneWidget);
      await tester.fling(find.byType(Table).first, const Offset(-200, 0), 850);
      await tester.pumpAndSettle();
      expect(find.text('March 2024'), findsOneWidget);
      await tester.tap(find.text('Hijri'));
      await tester.pumpAndSettle();
      final month = CalendarMonth(DateTime(2024, 3, 29), hijri: true, shift: 0);
      await tester.tap(find.byTooltip('Next month'));
      await tester.pumpAndSettle();
      expect(day(month.move(1)), findsOneWidget);
      expect(day(month.first), findsNothing);
    },
  );

  testWidgets('bounded picker returns only a confirmed civil date', (
    tester,
  ) async {
    DateTime? picked;
    final from = DateTime.utc(2024, 2, 27), through = DateTime.utc(2024, 2, 29);
    await tester.pumpWidget(
      shell(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                picked = await showBarakaDatePicker(
                  context: context,
                  initialDate: from,
                  firstDate: from,
                  lastDate: through,
                  today: through,
                  shift: 1,
                  hijriFirst: true,
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(day(DateTime(2024, 3, 1)));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday, February 27, 2024'), findsOneWidget);
    await tester.tap(day(through));
    await tester.pumpAndSettle();
    expect(picked, isNull);
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(picked, DateTime(2024, 2, 29));
  });

  testWidgets(
    'Arabic weekday headers and dates stay aligned at large text sizes',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final language = AppLanguageController();
      await language.setLanguage(AppLanguage.arabic);
      final date = DateTime(2024, 2, 29);
      await tester.pumpWidget(
        shell(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: CalendarScreen(initial: date),
            ),
          ),
          language: language,
        ),
      );
      await tester.pumpAndSettle();
      final text = CalendarText(AppLanguage.arabic, 0);
      expect(text.weekdayNames[4], 'الخميس');
      expect(
        tester.getCenter(day(date)).dx,
        closeTo(tester.getCenter(find.text(text.weekdays[4])).dx, 1),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
