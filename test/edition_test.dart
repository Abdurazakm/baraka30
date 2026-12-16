import 'package:baraka30/widgets/edition_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one commentary per range without language or edition substitution', () {
    const group = CommentaryPassage(
      edition: 'fixture',
      language: 'en',
      source: 'test',
      text: 'fixture only',
      surah: 108,
      first: 1,
      last: 3,
    );
    for (final verse in [1, 2, 3]) {
      expect(commentaryFor([group], 'fixture', 'en', 108, verse), same(group));
    }
    expect(commentaryFor([group], 'fixture', 'am', 108, 2), isNull);
    expect(commentaryFor([group], 'other', 'en', 108, 2), isNull);
    expect(commentaryFor([group, group], 'fixture', 'en', 108, 2), isNull);
  });
  testWidgets(
    'printed page fits without stretching and both line segments select the same ayah',
    (tester) async {
      final taps = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: EditionPage(
            edition: 'fixture',
            number: 3,
            aspectRatio: 0.5,
            artwork: const ColoredBox(key: Key('paper'), color: Colors.white),
            regions: const [
              VerseRegion('2:6', Rect.fromLTWH(0.2, 0.2, 0.7, 0.1)),
              VerseRegion('2:6', Rect.fromLTWH(0.6, 0.3, 0.3, 0.1)),
            ],
            options: taps.add,
          ),
        ),
      );
      final page = tester.getRect(find.byKey(const Key('paper')));
      expect(page.width / page.height, 0.5);
      for (final pos in [
        const Offset(.5, .25),
        const Offset(.7, .35),
        const Offset(.1, .9),
      ]) {
        await tester.longPressAt(
          page.topLeft + Offset(page.width * pos.dx, page.height * pos.dy),
        );
      }
      expect(taps, ['2:6', '2:6']);
    },
  );
}
