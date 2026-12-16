import 'package:baraka30/appearance.dart';
import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:baraka30/features/adhkar/feelings.dart';
import 'package:baraka30/features/adhkar/home.dart';
import 'package:baraka30/features/adhkar/reader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AdhkarRepository library;
  late SharedPreferences prefs;
  setUpAll(() async {
    library = await AdhkarRepository.load();
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> mount(WidgetTester t, {bool large = false}) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = large ? const Size(320, 640) : const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: barakaTheme(dark: large),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(large ? 2 : 1)),
          child: child!,
        ),
        home: const AdhkarHomeScreen(),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test(
    'every feeling resolves to the specified chapter and original source entry',
    () {
      expect(
        Feeling.values.map((f) => f.emoji).toSet().length,
        Feeling.values.length,
      );
      for (final f in Feeling.values) {
        final links = f
            .suggestions(library.categories.reversed.toList())
            .toList();
        expect(links.length, f.links.length);
        expect(links, isNotEmpty);
        for (final (i, link) in links.indexed) {
          expect(link.chapter.id, f.links[i].chapter);
          expect(link.chapter.entries, contains(link.entry));
          expect(link.entry.reference, 'Hisn al-Muslim ${f.links[i].number}');
          expect(link.entry.items, isNotEmpty);
        }
        expect(f.suggestions([]), isEmpty);
      }
    },
  );

  testWidgets(
    'bedtime is under the two sessions and resumes the unchanged 13 readings',
    (t) async {
      await mount(t);
      final sleep = find.text('Before sleep');
      expect(sleep, findsOneWidget);
      for (final label in ['Morning', 'Evening']) {
        expect(
          t.getTopLeft(sleep).dy,
          greaterThan(t.getBottomLeft(find.text(label)).dy),
        );
      }
      expect(
        t.getTopLeft(find.text('What are you feeling?')).dy,
        greaterThan(t.getBottomLeft(sleep).dy),
      );
      await tap(t, 'Before sleep');
      final screen = t.widget<AdhkarDetailScreen>(
        find.byType(AdhkarDetailScreen),
      );
      expect(screen.category.id, 28);
      expect(screen.category.entries.map((e) => e.reference), [
        for (int n = 99; n <= 111; n++) 'Hisn al-Muslim $n',
      ]);
      expect(
        screen.category.entries[11].items.any((x) => x.recitable),
        isFalse,
      );
      await t.tap(find.byTooltip('Next entry'));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.textContaining('Resume at 2'), findsOneWidget);
      await tap(t, 'Before sleep');
      expect(find.text('2 of 13'), findsOneWidget);
      expect(prefs.getString('adhkar.done.0'), isNull);
      expect(prefs.getString('adhkar.done.1'), isNull);
    },
  );

  testWidgets(
    'each labeled emoji opens related readings and switching feelings stores nothing',
    (t) async {
      await mount(t);
      await tap(t, 'What are you feeling?');
      for (final f in Feeling.values) {
        expect(find.text(f.emoji), findsWidgets);
        await tap(t, f.label);
        for (final link in f.links) {
          expect(find.text('Hisn al-Muslim ${link.number}'), findsOneWidget);
        }
        await tap(t, 'Change feeling');
      }
      expect(prefs.getKeys(), isEmpty);
      await tap(t, 'Worried');
      await tap(t, 'Hisn al-Muslim 121');
      final screen = t.widget<AdhkarDetailScreen>(
        find.byType(AdhkarDetailScreen),
      );
      expect(screen.category.id, 34);
      expect(screen.initial!.reference, 'Hisn al-Muslim 121');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Change feeling'), findsOneWidget);
      await t.tap(find.byTooltip('Close'));
      await t.pumpAndSettle();
      await tap(t, 'What are you feeling?');
      expect(find.text('Change feeling'), findsNothing);
      expect(find.text('Angry'), findsOneWidget);
    },
  );

  testWidgets(
    'bedtime is still searchable and available in Daily without duplicate shortcuts',
    (t) async {
      await mount(t);
      await t.enterText(find.byType(TextField), 'bedtime');
      await t.pumpAndSettle();
      expect(find.text('What are you feeling?'), findsNothing);
      expect(find.text('Before sleep'), findsOneWidget);
      await t.tap(find.byTooltip('Clear search'));
      await t.pumpAndSettle();
      await tap(t, 'Daily');
      expect(find.byType(FeelingsCard), findsNothing);
      await t.scrollUntilVisible(
        find.text('Before sleep'),
        380,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Before sleep'), findsOneWidget);
    },
  );

  testWidgets(
    'large text on a compact dark screen keeps the last feeling reachable',
    (t) async {
      await mount(t, large: true);
      await t.scrollUntilVisible(
        find.byType(FeelingsCard),
        300,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(t, 'What are you feeling?');
      await tap(t, 'Restless');
      expect(find.text('Hisn al-Muslim 112'), findsOneWidget);
      await tap(t, 'Hisn al-Muslim 105');
      final screen = t.widget<AdhkarDetailScreen>(
        find.byType(AdhkarDetailScreen),
      );
      expect(screen.category.id, 28);
      expect(screen.initial!.reference, 'Hisn al-Muslim 105');
      expect(t.takeException(), isNull);
    },
  );
}
