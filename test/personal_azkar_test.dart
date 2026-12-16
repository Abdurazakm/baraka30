import 'package:baraka30/screens/page_map.dart';
import 'package:baraka30/screens/personal_azkar.dart';
import 'package:baraka30/screens/azkar_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'reading map excludes completed pages and returns selected page',
    (tester) async {
      int? picked;
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    picked = await Navigator.push<int>(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) =>
                            const PageMap(read: {1, 2, 4}, current: 1),
                      ),
                    );
                  },
                  child: const Text('Map'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Map'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finish this month'));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      expect(find.textContaining('601 pages left'), findsOneWidget);
      await tester.tap(find.text('Finish this month'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Unread only'));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsNothing);
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.text('First unread page • 3'));
      await tester.pumpAndSettle();
      expect(picked, 3);
    },
  );

  test('personal targets persist while counts are date scoped', () {
    const item = PersonalItem('fixture', 8, '2026-12-14', 6);
    final copy = PersonalItem.decode(item.encode());
    expect(copy.goal, 8);
    expect(copy.count('2026-12-14'), 6);
    expect(copy.count('2026-12-15'), 0);
  });
  testWidgets(
    'focus advances, undo restores the previous entry and leaves other sessions alone',
    (tester) async {
      final day = dayKey(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'dhikr_vibration_enabled': false,
        'personal.azkar.0': [
          PersonalItem('First fixture', 1, day, 0).encode(),
          PersonalItem('Second fixture', 2, day, 0).encode(),
        ],
      });
      final p = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            home: PersonalAzkar(label: 'Morning', session: 0, prefs: p),
          ),
        ),
      );
      await tester.tap(find.text('Focus mode'));
      await tester.pumpAndSettle();
      expect(find.text('Second fixture'), findsNothing);
      await tester.tap(find.text('0 / 1'));
      await tester.pumpAndSettle();
      expect(find.text('Second fixture'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('First fixture'), findsOneWidget);
      expect(
        PersonalItem.decode(p.getStringList('personal.azkar.0')!.first).tally,
        0,
      );
      expect(p.containsKey('personal.azkar.1'), isFalse);
    },
  );
}
