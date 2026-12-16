import 'dart:io';
import 'dart:ui' as ui;
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/home_screen.dart';
import 'package:baraka30/screens/word_study.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'Home and word preview render',
    (tester) async {
      const fonts = String.fromEnvironment('PREVIEW_FONTS');
      await tester.runAsync(() async {
        if (fonts.isNotEmpty) {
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
            for (final f in entry.value) {
              loader.addFont(
                File(f).readAsBytes().then((d) => ByteData.sublistView(d)),
              );
            }
            await loader.load();
          }
        }
      });
      // Use the project assets directly so another Flutter build cannot
      // invalidate a pending load by refreshing the global test bundle.
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (data) async {
        final key = String.fromCharCodes(
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        if (key != 'assets/data/word_study.txt') {
          return null;
        }
        return ByteData.sublistView(File(key).readAsBytesSync());
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      SharedPreferences.setMockInitialValues({
        'prayer.city': 'Riyadh',
        'daily_ayah_date': DateTime.now().toIso8601String().split('T').first,
        'daily_ayah_surah': 1,
        'daily_ayah_ayah': 1,
        'quran_current_page': 16,
      });
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      Future<void> show(Widget page) async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: key,
            child: AppLanguageScope(
              controller: AppLanguageController(),
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: barakaTheme(),
                home: page,
              ),
            ),
          ),
        );
        await tester.pump();
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (fonts.isEmpty) return;
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.25);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          await File(
            'build/companion-$name.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          image.dispose();
        });
      }

      await show(const HomeScreen());
      await capture('home');
      expect(find.text('Qibla').hitTestable(), findsOneWidget);
      expect(find.text('All times').hitTestable(), findsOneWidget);
      Future<void> ready() async {
        for (
          int i = 0;
          i < 1800 &&
              find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 40));
        }
        expect(find.byType(CircularProgressIndicator), findsNothing);
      }

      await show(const WordStudy(reference: '1:1'));
      await ready();
      await capture('words');
      expect(find.text('In (the) name'), findsOneWidget);
      await tester.tap(find.byTooltip('Next word'));
      await tester.pump();
      expect(find.text('(of) Allah,'), findsOneWidget);
      await show(const HomeScreen());
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -420),
      );
      await tester.pumpAndSettle();
      expect(find.text('Customize Home').hitTestable(), findsOneWidget);
      await tester.tap(find.text('Customize Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Daily lesson'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Daily lesson'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
    timeout: const Timeout(Duration(minutes: 35)),
    skip: const String.fromEnvironment('PREVIEW_FONTS').isEmpty,
  );
}
