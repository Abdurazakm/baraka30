import 'package:baraka30/widgets/reference_link.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:baraka30/data/tasbih.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/dhikr_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('baraka30/practice_voice');
  final bead = find.byKey(const ValueKey('tasbih-add'));
  final key = GlobalKey();
  Future<SharedPreferences> open(
    WidgetTester tester, {
    int n = 0,
    int set = 0,
    double scale = 1,
    Size size = const Size(390, 844),
    bool free = false,
    bool dark = false,
  }) async {
    final target = free ? freeSet : guidedSets[set];
    SharedPreferences.setMockInitialValues({
      target.key: n,
      'tasbih.set': target.id,
      'dhikr_vibration_enabled': false,
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: barakaTheme(dark: dark),
            home: Builder(
              builder: (ctx) => MediaQuery(
                data: MediaQuery.of(
                  ctx,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: const DhikrScreen(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return SharedPreferences.getInstance();
  }

  test(
    'imported entries and guided sets have sources, with exact transitions',
    () {
      expect(
        tasbihPhrases.map((v) => v.id).toSet().length,
        tasbihPhrases.length,
      );
      expect(
        tasbihPhrases.every(
          (p) =>
              p.origin.startsWith(
                'https://github.com/fitrahive/dua-dhikr/blob/',
              ) &&
              p.source.isNotEmpty,
        ),
        isTrue,
      );
      expect(tasbihPhrases.map((p) => p.group).toSet().length, 5);
      expect(guidedSets.length, 8);
      for (final set in guidedSets) {
        var n = 0;
        for (final e in set.targets.entries) {
          final step = set.position(n)!;
          expect(step.count, 0);
          expect(step.phrase.id, e.key);
          expect(step.phrase.source, isNotEmpty);
          n += e.value;
          expect(set.position(n - 1)!.count, e.value - 1);
        }
        expect(set.position(n)!.count, set.targets.values.last);
        expect(set.position(n + 1), set.position(n));
      }
      expect(guidedSets.first.targets.values, [33, 33, 33, 1]);
      expect(guidedSets[3].targets.values, [34, 33, 33]);
      expect(guidedSets[4].targets.values, [100, 100]);
    },
  );
  testWidgets('a tap and a pull each count once, undo crosses the boundary', (
    tester,
  ) async {
    final p = await open(tester, n: 32);
    await tester.tap(bead);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('praise')), findsOneWidget);
    expect(find.text('0 / 33'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('32 / 33'), findsOneWidget);
    await tester.drag(bead, const Offset(-158, 0));
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 33);
    await tester.drag(bead, const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 33);
  });
  testWidgets('100 advances, rapid taps stop at the final target', (
    tester,
  ) async {
    final p = await open(tester, set: 4, n: 99);
    await tester.tap(bead);
    await tester.pumpAndSettle();
    expect(find.text('0 / 100'), findsOneWidget);
    for (var i = 0; i < 103; i++) {
      await tester.tap(bead);
    }
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets[4].key), 200);
    expect(find.text('Set complete'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);
    expect(find.text('Tap to count'), findsNothing);
    await tester.ensureVisible(find.text('Undo'));
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('99 / 100'), findsOneWidget);
  });
  testWidgets('missing Arabic voice keeps manual counting available', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final p = await open(tester, n: 12);
    await tester.tap(find.byKey(const ValueKey('listen')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Play voice'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Voice unavailable'), findsOneWidget);
    expect(p.getInt(guidedSets.first.key), 12);
    await tester.tap(bead);
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 13);
  });
  testWidgets('voice requires consent and does not change the count', (
    tester,
  ) async {
    final calls = <MethodCall>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final p = await open(tester, n: 12);
    await tester.tap(find.byKey(const ValueKey('tasbih-options')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slow voice'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(12, 12));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('listen')));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Play voice'));
    await tester.pumpAndSettle();
    expect(calls.single.arguments['slow'], true);
    expect(calls.single.arguments['text'], tasbihPhrases.first.arabic);
    expect(p.getInt(guidedSets.first.key), 12);
  });
  testWidgets('search finds unvowelled Arabic and shows upstream provenance', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('choose-set')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('My list'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'يا مقلب القلوب');
    await tester.pumpAndSettle();
    final button = find.byKey(const ValueKey('add-fh-selected-dua-1'));
    expect(button, findsOneWidget);
    await tester.ensureVisible(find.text('Source'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Source'));
    await tester.pumpAndSettle();
    expect(find.text('Fitrahive · MIT'), findsOneWidget);
    expect(
      tester.widget<ReferenceLink>(find.byType(ReferenceLink)).url,
      '$fitrahiveUrl/selected-dua/en.json',
    );
  });
  testWidgets('personal list preserves chosen order and separate totals', (
    tester,
  ) async {
    final p = await open(tester, n: 16);
    await tester.tap(find.byKey(const ValueKey('choose-set')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('My list'));
    await tester.pumpAndSettle();
    for (final id in ['praise', 'glory']) {
      final add = find.byKey(ValueKey('add-$id'));
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '1');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.textContaining('Use my list'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('praise')), findsOneWidget);
    await tester.tap(bead);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('glory')), findsOneWidget);
    expect(p.getInt(guidedSets.first.key), 16);
  });
  testWidgets('long phrase at double text scale can still be counted', (
    tester,
  ) async {
    final p = await open(tester, n: 99, scale: 2);
    await tester.ensureVisible(bead);
    await tester.pumpAndSettle();
    await tester.tap(bead);
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 100);
  });
  testWidgets('number and outer tap area count, options stay out of the way', (
    tester,
  ) async {
    final p = await open(tester, n: 12);
    expect(find.text('Source'), findsNothing);
    expect(find.text('Slow voice'), findsNothing);
    expect(find.text('Change set'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.tap(find.text('12 / 33'));
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 13);
    await tester.tapAt(tester.getCenter(bead) + const Offset(180, 0));
    await tester.pumpAndSettle();
    expect(p.getInt(guidedSets.first.key), 14);
    await tester.tap(find.byKey(const ValueKey('tasbih-options')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vibration'));
    await tester.pumpAndSettle();
    expect(p.getBool('dhikr_vibration_enabled'), isTrue);
    await tester.tap(find.text('Source'));
    await tester.pumpAndSettle();
    expect(find.text('Sahih Muslim 597a'), findsOneWidget);
    expect(p.getInt(guidedSets.first.key), 14);
  });

  testWidgets('free count has no target and reset requires confirmation', (
    tester,
  ) async {
    final p = await open(tester, free: true, n: 1234, dark: true);
    expect(find.text('1234'), findsOneWidget);
    expect(find.byKey(const ValueKey('listen')), findsNothing);
    await tester.tap(bead);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(p.getInt(freeSet.key), 1235);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.pumpAndSettle();
    expect(p.getInt(freeSet.key), 0);
  });

  for (final size in [const Size(320, 568), const Size(640, 320)]) {
    testWidgets('long reading scrolls independently at $size', (tester) async {
      final p = await open(tester, n: 98, size: size, scale: 2);
      final center = tester.getCenter(bead);
      await tester.tap(bead);
      await tester.pumpAndSettle();
      expect(tester.getCenter(bead), center);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(tester.getCenter(bead), center);
      expect(p.getInt(guidedSets.first.key), 99);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(p.getInt(guidedSets.first.key), 100);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(p.getInt(guidedSets.first.key), 99);
    });
  }

  if (const bool.fromEnvironment('BEAD_PREVIEW')) {
    testWidgets('render internal preview', (tester) async {
      await tester.runAsync(() async {
        for (final entry in {
          'Roboto':
              'C:/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
          'NotoNaskhArabic': 'assets/fonts/NotoNaskhArabic.ttf',
          'MaterialIcons':
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          'Uthmanic': 'assets/fonts/KFGQPC Uthmanic Script HAFS Regular.otf',
        }.entries) {
          final loader = FontLoader(entry.key)
            ..addFont(
              File(
                entry.value,
              ).readAsBytes().then((v) => ByteData.sublistView(v)),
            );
          await loader.load();
        }
      });
      Future<void> capture(String name) async {
        await tester.runAsync(() async {
          final image =
              await (key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1.5);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/tasbih-$name.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      await open(tester, n: 13);
      await capture('preview');
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, free: true, n: 145, dark: true);
      await capture('free');
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, n: 99, size: const Size(360, 640));
      await capture('long');
      await tester.tap(bead);
      await tester.pumpAndSettle();
      await capture('complete');
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, n: 50, size: const Size(740, 360));
      await capture('wide');
    });
  }
}
