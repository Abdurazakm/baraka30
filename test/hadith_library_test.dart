import 'dart:io';
import 'dart:ui' as ui;

import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late AppLanguageController language;
  final key = GlobalKey();
  const fonts = String.fromEnvironment('PREVIEW_FONTS');

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (fonts.isEmpty) return;
    for (final entry in {
      'Roboto': [
        '$fonts/roboto-regular.ttf',
        '$fonts/roboto-bold.ttf',
        '$fonts/roboto-medium.ttf',
      ],
      'Amiri': ['assets/fonts/Amiri-Regular.ttf'],
      'MaterialIcons': ['$fonts/materialicons-regular.otf'],
    }.entries) {
      final loader = FontLoader(entry.key);
      for (final file in entry.value) {
        loader.addFont(
          File(file).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
      }
      await loader.load();
    }
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    language = AppLanguageController();
  });

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(scale > 1 ? 320 : 390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: AppLanguageScope(
          controller: language,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: barakaTheme(),
            builder: (context, content) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: language.language == AppLanguage.arabic
                    ? TextDirection.rtl
                    : TextDirection.ltr,
                child: content!,
              ),
            ),
            home: child,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (fonts.isEmpty) return;
    await tester.runAsync(() async {
      final surface =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await surface.toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/hadith-$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets('The four collections, search filters and reset fit on a phone', (
    tester,
  ) async {
    await show(tester, const HadithLibrary());
    for (final name in hadithBooks) {
      expect(find.text(name), findsOneWidget);
    }
    await capture(tester, 'library');
    await tester.tap(find.byTooltip('Search filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sahih collections'));
    await tester.tap(find.text('Exact phrase'));
    await tester.ensureVisible(find.text('Apply filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();
    expect(find.text('Sahih collections'), findsOneWidget);
    expect(find.text('Exact phrase'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'kindness');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('kindness'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'Verse search opens the matching report and keeps its bookmark',
    (tester) async {
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (request) async {
        final path = String.fromCharCodes(
          request!.buffer.asUint8List(
            request.offsetInBytes,
            request.lengthInBytes,
          ),
        );
        if (!hadithFiles.any((name) => path == 'assets/data/$name.json')) {
          return null;
        }
        return ByteData.sublistView(File(path).readAsBytesSync());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      await show(tester, const HadithLibrary());
      await tester.enterText(find.byType(TextField), '2:255');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 300));
      // Allow real isolate messages through the widget test's simulated clock.
      Future<void> waitFor(String label) async {
        for (var i = 0; i < 600 && find.text(label).evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text(label), findsOneWidget);
      }

      const label = 'Riyad as-Salihin · #341';
      await waitFor(label);
      await tester.pumpAndSettle();
      await capture(tester, 'results');
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Quran 2:255'), findsOneWidget);
      await tester.tap(find.byTooltip('Bookmark'));
      await tester.pumpAndSettle();
      expect(prefs.getStringList('hadith.saved'), ['2:341']);
      await tester.ensureVisible(find.text('#342'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('#342'));
      await waitFor('Riyad as-Salihin · #342');
      expect(lastHadith(prefs), '2:342');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  testWidgets(
    'Reading language and size persist without changing the original',
    (tester) async {
      final record = parseHadith(
        3,
        File('assets/data/nawawi40.json').readAsStringSync(),
      ).first;
      await show(tester, HadithReader(record, prefs));
      expect(find.text(record.ar), findsOneWidget);
      expect(find.text(record.en), findsOneWidget);
      expect(find.text('Grade not supplied'), findsNothing);
      await capture(tester, 'reader');
      await tester.tap(find.byTooltip('Reading settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'English'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Slider));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(prefs.getString('hadith.language'), 'english');
      expect(prefs.getInt('hadith.size'), greaterThan(0));
      expect(find.text(record.ar), findsNothing);
      expect(find.text(record.en), findsOneWidget);
      await tester.tap(find.byType(PopupMenuButton<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Source & grading').last);
      await tester.pumpAndSettle();
      expect(find.text('Grade not supplied'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Arabic and large type preserve the reading controls', (
    tester,
  ) async {
    await language.setLanguage(AppLanguage.arabic);
    final record = parseHadith(
      3,
      File('assets/data/nawawi40.json').readAsStringSync(),
    ).last;
    await show(tester, HadithReader(record, prefs), scale: 2);
    expect(find.text('الأربعون النووية · #42'), findsOneWidget);
    expect(find.text('#43'), findsNothing);
    await tester.tap(find.byTooltip('إعدادات القراءة'));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
