import 'dart:io';
import 'dart:ui' as ui;

import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/home_screen.dart';
import 'package:baraka30/screens/seerah.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:baraka30/screens/quran_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/widgets/home_shortcuts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fonts = String.fromEnvironment('PREVIEW_FONTS');
  final boundary = GlobalKey();
  late List<int> tabs;
  late List<ReaderTool> actions;

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(412, 915),
    bool dark = false,
    bool city = true,
    double scale = 1,
    bool simple = false,
    bool rtl = false,
    bool returning = false,
  }) async {
    tabs = [];
    actions = [];
    SharedPreferences.setMockInitialValues({
      if (city) 'prayer.city': 'Riyadh',
      if (returning) ...{
        'home.guidance': true,
        'hadith.last': '1:42',
        'seerah.last': 3,
        'seerah.read': <String>['0', '2'],
      },
      'quran_current_page': 16,
      'daily_ayah_date': DateTime.now().toIso8601String().split('T').first,
      'daily_ayah_surah': 1,
      'daily_ayah_ayah': 1,
    });
    simpleHome.value = simple;
    addTearDown(() => simpleHome.value = false);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (fonts.isNotEmpty) {
      await tester.runAsync(() async {
        for (final entry in {
          'Roboto': [
            'roboto-regular.ttf',
            'roboto-bold.ttf',
            'roboto-medium.ttf',
          ],
          'MaterialIcons': ['materialicons-regular.otf'],
        }.entries) {
          final loader = FontLoader(entry.key);
          for (final name in entry.value) {
            loader.addFont(
              File(
                '$fonts/$name',
              ).readAsBytes().then((data) => ByteData.sublistView(data)),
            );
          }
          await loader.load();
        }
      });
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: barakaTheme(dark: dark),
            builder: (context, child) => Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
            ),
            home: HomeScreen(openTab: tabs.add, openReader: actions.add),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (fonts.isEmpty) return;
    await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage(pixelRatio: 1.25);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/home-$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('Home links all More tools and returns tab and reader actions', (
    tester,
  ) async {
    await show(tester);
    await capture(tester, 'overview');
    expect(find.text('Continue Quran').hitTestable(), findsOneWidget);
    await tester.tap(find.text('All times'));
    await tester.tap(find.text('Continue Quran'));
    await tester.tap(find.text('Listen'));
    await tester.pumpAndSettle();
    expect(tabs, [2, 1]);
    expect(actions, [ReaderTool.listen]);

    final prefs = await SharedPreferences.getInstance();
    final homeContext = tester.element(find.byType(HomeScreen));
    final expected = moreTools(homeContext, prefs).map((e) => e.id);
    await tester.tap(find.text('All features'));
    await tester.pumpAndSettle();
    await capture(tester, 'features');
    final tools = tester
        .widget<FeatureDirectory>(find.byType(FeatureDirectory))
        .tools;
    expect(tools.map((e) => e.id), containsAll(expected));
    expect(tools.map((e) => e.shortcutId).toSet(), hasLength(tools.length));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
    expect(find.text('Qibla'), findsNothing);
    await tester.tap(find.text('Show all'));
    await tester.pumpAndSettle();
    expect(find.text('Qibla'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'no such feature');
    await tester.pumpAndSettle();
    expect(find.text('No matches'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  ADHKAR  ');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Daily Azkar'));
    await tester.pumpAndSettle();
    expect(tabs.last, 3);
    expect(find.byType(FeatureDirectory), findsNothing);
    await tester.tap(find.text('All features'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Reading map');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Reading map'));
    await tester.pumpAndSettle();
    expect(actions.last, ReaderTool.map);
    expect(prefs.getInt('quran_current_page'), 16);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Both reading collections are visible and open from All features',
    (tester) async {
      await show(tester);
      for (final name in ['Hadith', 'Seerah']) {
        expect(find.text(name).hitTestable(), findsOneWidget);
        await tester.tap(find.text('All features'));
        await tester.pumpAndSettle();
        expect(find.text('Hadith').hitTestable(), findsOneWidget);
        expect(find.text('Seerah').hitTestable(), findsOneWidget);
        await tester.tap(find.text(name));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.byType(FeatureDirectory), findsNothing);
        if (name == 'Hadith') {
          expect(find.byType(HadithLibrary), findsOneWidget);
          expect(find.text('Sahih al-Bukhari'), findsOneWidget);
        } else {
          expect(find.byType(Seerah), findsOneWidget);
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Collection aliases work in search, Study and shortcut selection',
    (tester) async {
      await show(tester);
      await tester.tap(find.text('All features'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Study'));
      await tester.pumpAndSettle();
      expect(find.text('Hadith'), findsOneWidget);
      expect(find.text('Seerah'), findsOneWidget);
      expect(find.text('Qibla'), findsNothing);
      for (final (query, name) in [
        ('  Hadth ', 'Hadith'),
        ('Hadeeth', 'Hadith'),
        ('Bukhari', 'Hadith'),
        ('Sira', 'Seerah'),
        ('SIRAH', 'Seerah'),
        ('Prophet life', 'Seerah'),
        ('السيرة', 'Seerah'),
        ('ሐዲስ', 'Hadith'),
      ]) {
        await tester.enterText(find.byType(TextField), query);
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(ListTile, name),
          findsOneWidget,
          reason: query,
        );
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit shortcuts'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'sira');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Seerah'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(shortcutKey), contains('/seerah'));
      expect(find.text('Hadith'), findsOneWidget);
      expect(find.text('Seerah'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Home works before location setup in dark mode', (tester) async {
    await show(tester, dark: true, city: false);
    await capture(tester, 'night');
    expect(find.text('Select city').hitTestable(), findsOneWidget);
    expect(find.text('Use my location').hitTestable(), findsOneWidget);
    expect(find.text('Qibla').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Simple Home keeps access to the directory at double text size', (
    tester,
  ) async {
    await show(
      tester,
      size: const Size(320, 680),
      scale: 2,
      simple: true,
      rtl: true,
    );
    expect(find.text('Hadith'), findsNothing);
    expect(find.text('Daily lesson'), findsNothing);
    await tester.tap(find.text('All features'));
    await tester.pumpAndSettle();
    expect(find.text('Hadith'), findsOneWidget);
    expect(find.text('Seerah'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'lesson');
    await tester.pumpAndSettle();
    expect(find.text('Daily lesson'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Saved reading and optional city suggestions can be hidden', (
    tester,
  ) async {
    await show(tester, returning: true);
    expect(find.text('Continue Hadith'), findsOneWidget);
    expect(find.text('Continue Seerah'), findsOneWidget);
    expect(find.text('Sahih Muslim · #42'), findsOneWidget);
    expect(find.text('Chapter 4 · 2 of 36 read'), findsOneWidget);
    expect(find.text('Right now'), findsOneWidget);
    await tester.ensureVisible(find.text('Customize Home'));
    await tester.pumpAndSettle();
    await capture(tester, 'reading');
    await tester.tap(find.text('Customize Home'));
    await tester.pumpAndSettle();
    for (final title in [
      'Time-based Home suggestions',
      'Resume library reading',
    ]) {
      await tester.ensureVisible(find.text(title));
      await tester.pumpAndSettle();
      await tester.tap(find.text(title));
      await tester.pump();
    }
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Continue Hadith'), findsNothing);
    expect(find.text('Continue Seerah'), findsNothing);
    expect(find.text('Right now'), findsNothing);
    final p = await SharedPreferences.getInstance();
    expect(p.getString('hadith.last'), '1:42');
    expect(p.getInt('seerah.last'), 3);
    expect(p.getBool('home.guidance'), isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Simple Home leaves the stored positions private', (
    tester,
  ) async {
    await show(tester, returning: true, simple: true);
    expect(find.text('Continue Hadith'), findsNothing);
    expect(find.text('Continue Seerah'), findsNothing);
    expect(find.text('Right now'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Wide layout keeps daily progress and settings reachable', (
    tester,
  ) async {
    await show(tester, size: const Size(1100, 800));
    await capture(tester, 'wide');
    await tester.ensureVisible(find.text('Customize Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Customize Home'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Daily lesson'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Daily lesson'), findsNothing);
    final check = find.byType(CheckboxListTile).first;
    await tester.ensureVisible(check);
    await tester.pumpAndSettle();
    await tester.tap(check);
    await tester.pumpAndSettle();
    expect(find.text('1 / 7'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
