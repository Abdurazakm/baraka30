import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:baraka30/widgets/madani_page.dart';
import 'package:baraka30/widgets/edition_page.dart';
import 'package:quran_flutter/quran_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'every printed verse opens on the same page as search and audio',
    () async {
      await Quran.initialize();
      final pages = jsonDecode(
        File('assets/madani/index.json').readAsStringSync(),
      )['pages'];
      final seen = <String>{};
      for (int page = 1; page <= 604; page++) {
        final rows = pages['$page'][3] as List;
        expect(rows, isNotEmpty);
        for (final row in rows) {
          if (seen.add('${row[0]}:${row[1]}')) {
            expect(
              Quran.getPageNumber(surahNumber: row[0], verseNumber: row[1]),
              page,
              reason: '${row[0]}:${row[1]}',
            );
          }
        }
      }
      expect(seen, hasLength(6236));
    },
  );
  testWidgets('whole printed page fits and swipes right to advance', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int current = 1;
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageView.builder(
            reverse: true,
            itemCount: 604,
            onPageChanged: (i) => current = i + 1,
            itemBuilder: (_, i) => MadaniPage(
              number: i + 1,
              options: taps.add,
              highlights: const {},
            ),
          ),
        ),
      ),
    );
    for (
      int i = 0;
      i < 100 && find.byType(EditionPage).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    final page = find.byType(EditionPage);
    final image = find.descendant(of: page, matching: find.byType(Image));
    final rect = tester.getRect(image);
    expect(rect.width, lessThanOrEqualTo(360));
    expect(rect.height, lessThanOrEqualTo(640));
    final r = tester.widget<EditionPage>(page).regions.first.bounds.center;
    await tester.longPressAt(
      rect.topLeft + Offset(rect.width * r.dx, rect.height * r.dy),
    );
    expect(taps, ['1:1']);
    await tester.dragFrom(rect.center, const Offset(0, -300));
    await tester.pump();
    expect(tester.getRect(image), rect);
    await tester.dragFrom(rect.center, const Offset(300, 0));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(current, 2);
  });
}
