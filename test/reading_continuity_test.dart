import 'dart:async';
import 'dart:io';
import 'package:baraka30/features/streak/widgets.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/widgets/passage_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Widget app(Widget child) => AppLanguageScope(
    controller: AppLanguageController(),
    child: MaterialApp(theme: barakaTheme(), home: child),
  );

  test('Book references keep edition numbering and support Arabic digits', () {
    expect(hadithReference('Sahih Muslim #42'), (1, '42'));
    expect(hadithReference('البخاري ١٢٣'), (0, '123'));
    expect(hadithReference('Nawawi 1'), (3, '1'));
    expect(hadithReference('patience'), isNull);
  });

  test('Invalid and out-of-range Hadith positions are ignored', () async {
    for (final id in ['-1:0', '3:43', '1:0', '4:22', '3:x', '1:1:1']) {
      await prefs.setString('hadith.last', id);
      expect(lastHadith(prefs), isNull);
    }
    await prefs.setString('hadith.last', '3:42');
    expect(lastHadith(prefs), '3:42');
  });

  testWidgets(
    'Hadith focus mode and scroll position preserve the report and bookmarks',
    (tester) async {
      final record = HadithRecord(3, [
        1,
        1,
        'مثال ' * 100,
        'Example text. ' * 200,
        'Preview',
      ], 'Test chapter');
      await tester.pumpWidget(app(HadithReader(record, prefs)));
      await tester.pumpAndSettle();
      expect(lastHadith(prefs), '3:1');
      await tester.tap(find.byTooltip('Bookmark'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList('hadith.saved'), ['3:1']);
      await tester.tap(find.byTooltip('Focus mode'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Share'), findsNothing);
      expect(find.text('Test chapter'), findsOneWidget);
      // Focus hides the study tools, not the end of the reading.
      expect(find.byType(FinishReading, skipOffstage: false), findsOneWidget);
      await tester.drag(find.byType(PassageView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(prefs.getString('hadith.position'), startsWith('3:1|'));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app(HadithReader(record, prefs)));
      await tester.pumpAndSettle();
      final scroller = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      expect(scroller.position.pixels, greaterThan(300));
      expect(prefs.getStringList('hadith.saved'), ['3:1']);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Seerah restores a paragraph in the same chapter and language only',
    (tester) async {
      final text = File('assets/data/seerah.txt').readAsStringSync();
      await prefs.setInt('seerah.last', 0);
      await prefs.setString('seerah.position', '0:0|1|0.1000');
      await tester.pumpWidget(
        app(Seerah(loadText: () async => text, resume: true)),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 / 36'), findsOneWidget);
      final top = tester
          .getTopLeft(find.text(Chapter.parse(text)[0].body[1]))
          .dy;
      expect(top, lessThan(120));
      await tester.tap(find.byTooltip('Focus mode'));
      await tester.pumpAndSettle();
      expect(find.text('Listen offline'), findsNothing);
      expect(find.text('Sources'), findsOneWidget);
      expect(prefs.getStringList('seerah.read'), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        app(Seerah(loadText: () async => text, initialChapter: 1)),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 36'), findsOneWidget);
      expect(prefs.getInt('seerah.last'), 1);
      expect(
        tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position
            .pixels,
        0,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  test(
    'Offline Hadith search returns a local report and discards superseded queries',
    () async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) async {
        final path = String.fromCharCodes(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (!hadithFiles.any((id) => path == 'assets/data/$id.json')) {
          return null;
        }
        return ByteData.sublistView(File(path).readAsBytesSync());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      final response = Completer<List<HadithRecord>>();
      late final HadithIndex index;
      index = HadithIndex(
        onBook: (n, _) {
          if (n != 3) return;
          index.search('unmatchedquery');
          index.search('motives', book: 3);
        },
        onResults: (count, hits) => response.complete(hits),
        onError: () => response.completeError(StateError('Book unavailable')),
      );
      addTearDown(index.dispose);
      await index.start();
      final results = await response.future;
      expect(results.first.id, '3:1');
      expect(results.first.index, contains('motives'));
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );
}
