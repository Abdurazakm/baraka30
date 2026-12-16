import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:baraka30/services/translation_review.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baraka30/main.dart';
import 'package:baraka30/screens/page_map.dart';
import 'package:baraka30/screens/quran_screen.dart';
import 'package:baraka30/screens/qibla_screen.dart';
import 'package:baraka30/screens/prayer_alerts.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:geolocator/geolocator.dart';

class _NoGps extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

void main() {
  testWidgets('App builds smoke test', (WidgetTester tester) async {
    final platform = GeolocatorPlatform.instance;
    GeolocatorPlatform.instance = _NoGps();
    addTearDown(() => GeolocatorPlatform.instance = platform);
    const fonts = String.fromEnvironment('PREVIEW_FONTS');
    if (fonts.isNotEmpty) {
      await tester.runAsync(() async {
        for (final family in {
          'Roboto': [
            'roboto-regular.ttf',
            'roboto-bold.ttf',
            'roboto-medium.ttf',
            'roboto-italic.ttf',
          ],
          'MaterialIcons': ['materialicons-regular.otf'],
        }.entries) {
          final loader = FontLoader(family.key);
          for (final file in family.value) {
            loader.addFont(
              File(
                '$fonts/$file',
              ).readAsBytes().then((data) => ByteData.sublistView(data)),
            );
          }
          await loader.load();
        }
      });
    }
    SharedPreferences.setMockInitialValues({
      if (fonts.isNotEmpty) 'prayer.city': 'Riyadh',
      'quran_current_page': 16,
      'quran_bookmark': 42,
      'quran_highlighted_verses': <String>['2:255'],
      'quran_rounds_goal': 2,
      'dhikr_vibration_enabled': false,
      'offline_translation_key': 'english_saheeh',
    });
    final controller = AppLanguageController();
    await tester.runAsync(() async {
      await Quran.initialize();
      await controller.load();
      await AdhkarRepository.load();
    });
    expect(bundledMeaning(QuranLanguage.amharic, 11, 82), isNull);
    expect(bundledMeaning(QuranLanguage.amharic, 11, 81), isNotEmpty);
    for (final (name, surah, ayah) in [
      ('chinese', 11, 29),
      ('kurdish', 108, 3),
      ('spanish', 16, 13),
    ]) {
      final language = QuranLanguage.values.firstWhere(
        (l) => l.value.toLowerCase() == name,
      );
      expect(bundledMeaning(language, surah, ayah), isNull);
    }
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.allMessagesHandler = (channel, handler, message) {
      if (channel.startsWith('xyz.luan/audioplayers')) {
        return Future.value(
          const StandardMethodCodec().encodeSuccessEnvelope(null),
        );
      }
      return handler != null
          ? handler(message)
          : messenger.delegate.send(channel, message);
    };
    addTearDown(() => messenger.allMessagesHandler = null);
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: BarakaApp(languageController: controller),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MaterialApp), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      await tester.tap(find.byType(NavigationDestination).at(i));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      if (i == 0) {
        await tester.pumpAndSettle();
        final homePrefs = await SharedPreferences.getInstance();
        expect(find.text('Qibla').hitTestable(), findsOneWidget);
        expect(find.text('Azan alerts').hitTestable(), findsOneWidget);
        if (fonts.isEmpty) {
          await tester.tap(find.text('Azan alerts'));
          await tester.pumpAndSettle();
          expect(find.text('Search cities'), findsOneWidget);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(homePrefs.getString('prayer.city'), isNull);
          expect(find.byType(PrayerAlerts), findsNothing);
        }
        await tester.tap(find.text('Qibla'));
        await tester.pumpAndSettle();
        expect(find.byType(QiblaScreen), findsOneWidget);
        expect(find.text('Search cities'), findsNothing);
        if (fonts.isEmpty) {
          expect(homePrefs.getString('prayer.city'), isNull);
          await tester.ensureVisible(find.text('Choose a city'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Choose a city'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Riyadh'));
          await tester.pumpAndSettle();
          expect(homePrefs.getString('prayer.city'), isNull);
        }
        expect(find.text('Riyadh'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Azan alerts'));
        await tester.pumpAndSettle();
        if (fonts.isEmpty) {
          await tester.tap(find.text('Riyadh'));
          await tester.pumpAndSettle();
        }
        expect(find.byType(PrayerAlerts), findsOneWidget);
        expect(find.text('Riyadh'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(homePrefs.getStringList('prayer.alerts'), isNull);
        await tester.tap(find.byTooltip('Library search'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        for (final (query, id) in [('hadth', '/hadith'), ('sira', '/seerah')]) {
          await tester.enterText(find.byType(TextField), query);
          await tester.pump(const Duration(milliseconds: 250));
          expect(find.byKey(ValueKey(id)).hitTestable(), findsOneWidget);
        }
        await tester.pageBack();
        await tester.pumpAndSettle();
        // Launch a reader tool from the feature directory. Closing it should
        // uncover the same reader tab without advancing the saved page.
        await tester.tap(find.text('All features'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Reading map');
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, 'Reading map'));
        await tester.pumpAndSettle();
        expect(find.byType(PageMap), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(QuranScreen, skipOffstage: false), findsOneWidget);
        expect(homePrefs.getInt('quran_current_page'), 16);
        await tester.tap(find.byType(NavigationDestination).first);
        await tester.pumpAndSettle();
        expect(find.text('Continue Quran'), findsOneWidget);
        await tester.tap(find.text('Continue Quran'));
        await tester.pumpAndSettle();
        expect(find.text('Ayah actions'), findsOneWidget);
        await tester.tap(find.byType(NavigationDestination).first);
        await tester.pumpAndSettle();
      }
      if (i == 1) {
        await tester.tap(find.text('Ayah actions'));
        await tester.pumpAndSettle();
        expect(
          find.text('Choose a verse for audio or meaning'),
          findsOneWidget,
        );
        expect(find.textContaining('2:'), findsWidgets);
        await tester.tapAt(const Offset(10, 20));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Search and study'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Search all surahs'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '2:255');
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('hit-2:255')));
        await tester.pumpAndSettle();
        final verse = find.byKey(const ValueKey('study-2:255'));
        expect(verse, findsOneWidget);
        expect(find.descendant(
          of: verse,
          matching: find.text(bundledMeaning(QuranLanguage.english, 2, 255)!),
        ), findsOneWidget);
        await tester.tap(find.text('255'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save verse'));
        await tester.pumpAndSettle();
        final stored = await SharedPreferences.getInstance();
        expect(stored.getStringList('study.saved'), ['2:255']);
        await tester.tap(find.text('255'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to practice'));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.more_vert).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Practice'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reveal verse'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Tomorrow'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tomorrow'));
        await tester.pumpAndSettle();
        expect(stored.getString('review.date.2:255'), isNotNull);
        expect(find.text('Reveal verse'), findsOneWidget);
        await tester.tap(find.text('Clear date'));
        await tester.pumpAndSettle();
        expect(stored.getString('review.date.2:255'), isNull);
        expect(stored.getStringList('study.saved'), ['2:255']);
        expect(stored.getInt('quran_current_page'), 16);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.manage_search).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verse'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), '2:255');
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(stored.getInt('quran_current_page'), 16);
        expect(stored.getInt('quran_bookmark'), 42);
        await tester.tap(find.text('Return to page 16'));
        await tester.pumpAndSettle();
        expect(find.text('Return to page 16'), findsNothing);
      }
      if (i == 3) {
        await tester.tap(find.byTooltip('Personal routines'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark complete').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark complete').first);
        await tester.pumpAndSettle();
        final stored = await SharedPreferences.getInstance();
        expect(stored.getBool('task_Morning/Evening Dhikr'), true);
        await tester.tap(find.byTooltip('Undo').first);
        await tester.pumpAndSettle();
        expect(stored.getBool('task_Morning/Evening Dhikr'), false);
        final azkarList = find
            .ancestor(
              of: find.text('Open Tasbih'),
              matching: find.byType(ListView),
            )
            .first;
        await tester.drag(azkarList, const Offset(0, -460));
        await tester.pumpAndSettle();
        expect(find.text('After Adhan'), findsOneWidget);
        expect(find.text('Before prayer'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
      if (const bool.fromEnvironment('CAPTURE_BASELINE')) {
        if (i == 0) {
          await tester.pumpAndSettle();
          expect(find.text('Continue Quran'), findsOneWidget);
          await tester.tap(find.text('Continue Quran'));
          await tester.pumpAndSettle();
          expect(find.text('Ayah actions'), findsOneWidget);
          await tester.tap(find.byType(NavigationDestination).first);
          await tester.pumpAndSettle();
        }
        if (i == 1) {
          for (var wait = 0; wait < 60; wait++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 35)),
            );
            await tester.pump();
            if (tester
                .widgetList<RawImage>(find.byType(RawImage))
                .any((v) => v.image != null)) {
              break;
            }
          }
          expect(
            tester
                .widgetList<RawImage>(find.byType(RawImage))
                .any((v) => v.image != null),
            true,
          );
        }
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage();
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            const bool.fromEnvironment('UI_PREVIEW')
                ? 'build/ui-tab-$i.png'
                : 'build/phase0-tab-$i.png',
          ).writeAsBytes(png!.buffer.asUint8List());
          image.dispose();
        });
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('quran_bookmark'), 42);
    expect(prefs.getStringList('quran_highlighted_verses'), ['2:255']);
    expect(prefs.getBool('dhikr_vibration_enabled'), isFalse);
    expect(prefs.getString('offline_translation_key'), 'english_saheeh');
    expect(prefs.getInt('quran_current_page'), 16);
    expect(prefs.getInt('quran_rounds_goal'), 2);
  }, timeout: const Timeout(Duration(minutes: 40)));
}
