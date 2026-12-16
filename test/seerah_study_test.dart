import 'dart:io';
import 'dart:ui' as ui;
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/reading_archive.dart';
import 'package:baraka30/services/reading_privacy.dart';
import 'package:baraka30/services/seerah_catalog.dart';
import 'package:baraka30/services/seerah_narratives.dart';
import 'package:baraka30/services/seerah_progress.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final text = File('assets/data/seerah.txt').readAsStringSync();
  final chapters = Chapter.parse(text);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'all stories have two translated readings and valid paragraph references',
    () {
      expect(
        seerahEras.expand((s) => s.ids),
        List.generate(chapters.length, (i) => i),
      );
      expect(seerahNarratives.length, chapters.length);
      expect(reflectionPrompts.length, chapters.length);
      for (final (id, chapter) in chapters.indexed) {
        final translations = seerahNarratives[id];
        expect(translations, hasLength(2));
        for (int j = 0; j < chapter.body.length; j++) {
          expect(translations[0][j], matches(RegExp('[ء-ي]')));
          expect(translations[1][j], matches(RegExp('[ሀ-ፐ]')));
          expect(
            passageSources(id, chapter.sources, j),
            hasLength(passageLinks[id][j].length),
            reason: 'chapter $id paragraph $j',
          );
        }
      }
      for (final topic in [...virtues, ...companions.map((e) => e.$1)]) {
        expect(topic.ids, everyElement(inInclusiveRange(0, 35)));
      }
    },
  );
  test(
    'review date advances only on due days, a miss resets it, old completions can be studied again',
    () async {
      final p = await SharedPreferences.getInstance();
      var now = DateTime(2026, 12, 31, 23, 59);
      final s = SeerahProgress(p, clock: () => now);
      await p.setStringList('seerah.read', ['1']);
      expect(s.week, 0);
      expect(s.due(3), [1]);
      await s.finish(0);
      await s.rate(0, true);
      expect(s.week, 1);
      expect(studyDay(s.review(0)!.due), '2027-01-01');
      for (final delay in [3, 7, 14, 30, 30]) {
        now = s.review(0)!.due;
        expect(s.due(3), contains(0));
        await s.rate(0, true);
        await s.rate(0, true);
        expect(s.review(0)!.due.difference(now).inDays, delay);
      }
      await s.rate(0, false);
      expect(s.review(0)!.due.difference(now).inDays, 1);
      expect(s.completed(0, 4), isTrue);
      now = now.add(const Duration(days: 8));
      expect(s.week, 0);
      expect(s.completed(0, 4), isFalse);
    },
  );
  test(
    'private notes and group progress survive a validated archive',
    () async {
      final p = await SharedPreferences.getInstance();
      await SeerahProgress(p).finish(4);
      await p.setString('seerah.note.4', 'My reflection');
      await p.setStringList('seerah.group', ['2', '5', 'Reader|${"0" * 36}']);
      final snapshot = ReadingArchive.snapshot(p);
      final restored = ReadingArchive.parse(
        ReadingArchive.encode(snapshot),
        {},
        {},
      );
      expect(restored, contains('seerah.note.4'));
      expect(restored, contains('seerah.group'));
      expect(restored, contains('seerah.review.4'));
      expect(PrivateStore.protects('flutter.seerah.note.4'), isTrue);
      expect(PrivateStore.protects('flutter.seerah.group'), isTrue);
      for (final bad in [
        {
          'seerah.group': ['1', '2', 'bad'],
        },
        {
          'seerah.review.5': ['2026-11-31', '8', 'read'],
        },
        {'seerah.note.99': 'malformed'},
      ]) {
        expect(
          () => ReadingArchive.parse(ReadingArchive.encode(bad), {}, {}),
          throwsFormatException,
        );
      }
    },
  );

  Widget app(Widget child) => AppLanguageScope(
    controller: AppLanguageController(),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: barakaTheme(),
      home: child,
    ),
  );
  void size(WidgetTester t, Size size) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f.first);
    await t.pumpAndSettle();
    await t.tap(f.first);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Seerah reading, evidence, review and reflection on a small screen',
    (t) async {
      size(t, const Size(340, 760));
      final p = await SharedPreferences.getInstance();
      await t.pumpWidget(
        app(Seerah(loadText: () async => text, initialChapter: 4)),
      );
      await t.pumpAndSettle();
      expect(SeerahProgress(p).week, 0);
      await tap(t, find.text('Related evidence'));
      expect(find.text('Bukhari 3'), findsOneWidget);
      await tap(t, find.text('Mark sources studied'));
      expect(SeerahProgress(p).completed(4, 1), isTrue);
      await tap(t, find.text('Review'));
      await tap(t, find.text('Show answer'));
      expect(find.text('Khadijah'), findsOneWidget);
      await tap(t, find.text('I remembered'));
      expect(p.getStringList('seerah.quiz'), contains('4'));
      await tap(t, find.text('Practise again'));
      expect(find.text('Show answer'), findsOneWidget);
      await tap(t, find.byTooltip('Chapter note'));
      await t.enterText(find.byType(TextField), 'A reminder of kindness');
      await t.pump();
      await tap(t, find.text('Save note'));
      expect(p.getString('seerah.note.4'), 'A reminder of kindness');
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Seerah hub navigation, topic results and study together', (
    t,
  ) async {
    size(t, const Size(390, 850));
    final p = await SharedPreferences.getInstance();
    await t.pumpWidget(app(Seerah(loadText: () async => text)));
    await t.pumpAndSettle();
    await tap(t, find.byIcon(Icons.route_outlined));
    await tap(t, find.text('Hijrah'));
    expect(find.text('Two companions in the cave'), findsOneWidget);
    await tap(t, find.byIcon(Icons.explore_outlined));
    await tap(t, find.text('Mercy'));
    expect(find.text('A child of Banu Hashim'), findsOneWidget);
    await tap(t, find.byIcon(Icons.bookmarks_outlined));
    await tap(t, find.text('Chapter notes'));
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.byIcon(Icons.insights_outlined));
    await t.dragUntilVisible(
      find.text('Study together').hitTestable(),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    await t.pumpAndSettle();
    await tap(t, find.text('Study together'));
    await t.enterText(find.byType(TextFormField), 'A, B');
    await t.pumpAndSettle();
    await tap(t, find.text('Save plan'));
    await tap(t, find.text('A'));
    await tap(t, find.byType(Checkbox));
    expect(p.getStringList('seerah.group')![2], startsWith('A|1'));
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Seerah phone layouts', (t) async {
    size(t, const Size(400, 860));
    const preview = bool.fromEnvironment('SEERAH_PREVIEW');
    if (preview) {
      await t.runAsync(() async {
        for (final entry in {
          'Roboto': 'C:/Windows/Fonts/segoeui.ttf',
          'serif': 'C:/Windows/Fonts/georgia.ttf',
          'Amiri': 'assets/fonts/Amiri-Regular.ttf',
          'MaterialIcons':
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        }.entries) {
          if (!File(entry.value).existsSync()) continue;
          final loader = FontLoader(entry.key)
            ..addFont(
              File(
                entry.value,
              ).readAsBytes().then((s) => ByteData.sublistView(s)),
            );
          await loader.load();
        }
      });
    }
    final key = GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: app(Seerah(loadText: () async => text)),
      ),
    );
    Future<void> capture(String label) async {
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (preview) {
        await t.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1.5);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/seerah-$label.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }
    }

    await capture('today');
    await tap(t, find.textContaining('Begin ·'));
    await capture('story');
    await tap(t, find.text('Sources'));
    await capture('sources');
    await tap(t, find.text('Review'));
    await capture('review');
    await t.pumpWidget(const SizedBox());
  });
}
