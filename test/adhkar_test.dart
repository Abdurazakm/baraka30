import 'package:quran_flutter/quran_flutter.dart' show Quran;
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:baraka30/appearance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:baraka30/features/adhkar/home.dart';
import 'package:baraka30/features/adhkar/visuals.dart';
import 'package:baraka30/features/adhkar/reader.dart';
import 'package:baraka30/features/adhkar/reading_type.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'complete offline chapters, isolated views, recitations and instructions',
    () async {
      final cats = (await AdhkarRepository.load()).categories;
      final entries = cats.take(132).expand((c) => c.entries).toList();
      expect(entries.map((e) => e.id).toSet().length, 267);
      final parts = entries.expand((e) => e.items).toList();
      expect(
        parts
            .where((p) => p.recitable)
            .every(
              (p) =>
                  p.arabic.isNotEmpty &&
                  p.latin.isNotEmpty &&
                  p.english.isNotEmpty,
            ),
        isTrue,
      );
      expect(parts.map((p) => p.id).toSet().length, parts.length);
      expect(parts.map((p) => p.audio).whereType<String>().toSet().length, 249);
      expect(
        parts.where((p) => p.kind != 'recitation').every((p) => p.target == 0),
        isTrue,
      );
      expect(
        parts.map((p) => p.target).toSet(),
        containsAll([1, 3, 7, 33, 100]),
      );
      expect(
        cats[132].entries
            .expand((e) => e.items)
            .any((p) => p.id.contains('evening')),
        isFalse,
      );
      expect(
        cats[133].entries
            .expand((e) => e.items)
            .any((p) => p.id.contains('morning')),
        isFalse,
      );
      expect(cats[134].entries.single.items.first.id, contains('milk'));
      expect(cats.map((c) => c.image).toSet().length, 138);
      expect(SearchText('ٱلْحَمْدُ').match('الحمد'), isNotNull);
      expect(SearchText('Al-ḥamdu').match('hamdu'), isNotNull);
    },
  );
  test('progress survives reopening until local midnight', () async {
    final p = await SharedPreferences.getInstance();
    final a = ReadingStore(p);
    final now = DateTime(2026, 12, 31, 23, 59);
    await a.star('a');
    await a.change('one', 3, now);
    final b = ReadingStore(p);
    expect(b.count('one', now), 3);
    expect(b.count('one', now.add(const Duration(minutes: 2))), 0);
    expect(b.favorites, contains('a'));
  });
  testWidgets('all fallback scenes paint', (t) async {
    final repo = (await t.runAsync(AdhkarRepository.load))!;
    await t.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final c in repo.categories)
              SizedBox(width: 48, height: 32, child: AdhkarScene(c)),
          ],
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'hub search matches synonyms, Arabic and opens the chosen entry',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.runAsync(AdhkarRepository.load);
      await t.pumpWidget(const MaterialApp(home: AdhkarHomeScreen()));
      await t.pumpAndSettle();
      for (final query in ['WC', 'washroom', 'bathroom']) {
        await t.enterText(find.byType(TextField), query);
        await t.pumpAndSettle();
        expect(find.text('Enter restroom'), findsOneWidget);
        expect(find.text('Leave restroom'), findsOneWidget);
      }
      await t.enterText(find.byType(TextField), 'notarealphrase');
      await t.pumpAndSettle();
      expect(find.text('Browse all'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'احيانا بعد ما اماتنا');
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Wake up · Hisn').first);
      await t.pumpAndSettle();
      expect(find.byType(AdhkarDetailScreen), findsOneWidget);
      await t.tap(find.byTooltip('Bookmark').first);
      await t.pumpAndSettle();
      expect(find.byTooltip('Remove bookmark'), findsWidgets);
      final count = find.text('Count · 0/1').first;
      await t.ensureVisible(count);
      await t.pumpAndSettle();
      await t.tap(count);
      await t.pumpAndSettle();
      expect(find.text('Complete · 1/1'), findsOneWidget);
      await t.tap(find.byTooltip('Undo count').first);
      await t.pumpAndSettle();
      expect(count, findsOneWidget);
    },
  );

  testWidgets(
    'reading choices persist across morning, evening and other chapters',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final repo = (await t.runAsync(AdhkarRepository.load))!;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('adhkar.size', 28);
      await prefs.setString('ui.script', 'Uthmanic');
      Future<void> open(int i) async {
        await t.pumpWidget(
          MaterialApp(
            home: AdhkarDetailScreen(
              key: ValueKey(i),
              category: repo.categories[i],
              store: ReadingStore(prefs),
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await open(132);
      await t.tap(find.byTooltip('Reading settings').first);
      await t.pumpAndSettle();
      final preview = find.byKey(const ValueKey('adhkar-font-preview'));
      Text sample() => t.widget<Text>(preview);
      expect(sample().style!.fontFamily, AdhkarType.naskh);
      expect(sample().style!.fontSize, 28);
      final before = sample().data;
      await t.tap(find.text('Amiri'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Increase Arabic size'));
      await t.tap(
        find.byTooltip('Increase Translation & transliteration size'),
      );
      await t.pumpAndSettle();
      expect(sample().style!.fontFamily, AdhkarType.amiri);
      expect(sample().style!.fontSize, 30);
      expect(sample().data, before);
      await t.ensureVisible(find.text('Extra line spacing'));
      await t.pumpAndSettle();
      await t.tap(find.text('Extra line spacing'));
      await t.pumpAndSettle();
      expect(sample().style!.height, greaterThan(2));
      Navigator.of(t.element(preview)).pop();
      await t.pumpAndSettle();
      for (final i in [133, 0, 135]) {
        await open(i);
        final item = repo.categories[i].entries.first.items.firstWhere(
          (x) => x.arabic.isNotEmpty,
        );
        final text = t.widget<SelectableText>(
          find
              .byWidgetPredicate(
                (w) => w is SelectableText && w.data == item.arabic,
              )
              .first,
        );
        expect(text.style!.fontFamily, AdhkarType.amiri);
        expect(text.style!.fontSize, 30);
        expect(text.textDirection, TextDirection.rtl);
        expect(AdhkarType(prefs).bodySize, 20);
      }
      expect(prefs.getString('ui.script'), 'Uthmanic');
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'longest reading with large text on a small phone stays scrollable',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final repo = (await t.runAsync(AdhkarRepository.load))!;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(AdhkarType.sizeKey, 44);
      await prefs.setDouble(AdhkarType.bodyKey, 26);
      await prefs.setBool(AdhkarType.spacingKey, true);
      final longest = [
        for (final c in repo.categories)
          for (final e in c.entries)
            for (final x in e.items)
              if (x.recitable) (c, e, x),
      ].reduce((a, b) => a.$3.arabic.length > b.$3.arabic.length ? a : b);
      await t.pumpWidget(
        MaterialApp(
          theme: barakaTheme(dark: true),
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.6),
            ),
            child: AdhkarDetailScreen(
              category: longest.$1,
              initial: longest.$2,
              store: ReadingStore(prefs),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();

      final counter = find.textContaining('Count ·').last;
      expect(counter.hitTestable(), findsOneWidget);
      final counterPosition = t.getCenter(counter);
      // The pinned counter reduces the initial viewport. Scroll the lazy sliver
      // until the passage itself has been built, as a reader would.
      final passage = find.byWidgetPredicate(
        (w) => w is SelectableText && w.data == longest.$3.arabic,
      );
      for (var i = 0; i < 10 && passage.evaluate().isEmpty; i++) {
        await t.drag(
          find.byType(CustomScrollView).first,
          const Offset(0, -240),
        );
        await t.pumpAndSettle();
      }
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -240));
      await t.pumpAndSettle();
      expect(t.getCenter(counter), counterPosition);
      final text = passage.first;
      final widget = t.widget<SelectableText>(text);
      expect(widget.maxLines, isNull);
      expect(widget.style!.fontSize, 44);
      expect(t.getSize(text).height, greaterThan(640));
      await t.ensureVisible(find.textContaining('Count ·').last);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );

  if (const bool.fromEnvironment('ADHKAR_PREVIEW')) {
    testWidgets('render hub and reader previews', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.runAsync(() async {
        await AdhkarRepository.load();
        await Quran.initialize();
        for (final x in {
          'Roboto': 'C:/Windows/Fonts/arial.ttf',
          'Segoe UI Emoji': 'C:/Windows/Fonts/seguiemj.ttf',
          'MaterialIcons':
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
          'Amiri': 'assets/fonts/Amiri-Regular.ttf',
          AdhkarType.naskh: 'assets/fonts/NotoNaskhArabic.ttf',
        }.entries) {
          final loader = FontLoader(x.key)
            ..addFont(
              File(x.value).readAsBytes().then((b) => ByteData.sublistView(b)),
            );
          await loader.load();
        }
      });
      final k = GlobalKey();
      await t.pumpWidget(
        RepaintBoundary(
          key: k,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: barakaTheme(),
            home: const AdhkarHomeScreen(),
          ),
        ),
      );
      for (final name in [
        'hub',
        'feelings',
        'suggestions',
        'reader',
        'settings',
      ]) {
        await t.pumpAndSettle();
        await t.runAsync(() async {
          final image =
              await (k.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary)
                  .toImage(pixelRatio: 1.2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = await Directory(
            'build/adhkar-feelings',
          ).create(recursive: true);
          await File(
            '${dir.path}/$name.png',
          ).writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
        if (name == 'hub') await t.tap(find.text('What are you feeling?'));
        if (name == 'feelings') await t.tap(find.text('Worried'));
        if (name == 'suggestions') {
          Navigator.of(t.element(find.text('Change feeling'))).pop();
          await t.pumpAndSettle();
          await t.tap(find.text('Before sleep'));
        }
        if (name == 'reader') {
          await t.tap(find.byTooltip('Reading settings').first);
        }
      }
    });
  }
}
