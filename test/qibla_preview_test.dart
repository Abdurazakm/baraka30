import 'dart:io';
import 'dart:ui' as ui;
import 'package:adhan/adhan.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/qibla_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoGps extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

void main() {
  testWidgets(
    'Compass, prayer mat and room guides render',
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
      final messenger = tester.binding.defaultBinaryMessenger;
      SharedPreferences.setMockInitialValues({});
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
        // A simulated sensor is silent between events. Settling the entire
        // progress animation would let the last reading expire.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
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

      final previous = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _NoGps();
      addTearDown(() => GeolocatorPlatform.instance = previous);
      const compass = EventChannel('baraka30/compass');
      late MockStreamHandlerEventSink events;
      messenger.setMockStreamHandler(
        compass,
        MockStreamHandler.inline(
          onListen: (_, sink) {
            events = sink;
          },
        ),
      );
      addTearDown(() => messenger.setMockStreamHandler(compass, null));
      await show(QiblaScreen(place: Coordinates(24.71, 46.68), city: 'Riyadh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start live compass'));
      await tester.pumpAndSettle();
      events.success([205.0, true, true, 4.0]);
      await capture('compass');
      expect(find.text('Turn right 39°'), findsOneWidget);
      events.success([244.0, true, true, 4.0]);
      await capture('aligned');
      expect(find.text('Facing the Qibla'), findsOneWidget);
      await tester.tap(find.text('Prayer mat'));
      await tester.pump();
      Future<void> hold(double heading) async {
        for (var i = 0; i < 5; i++) {
          events.success([heading, true, true, 4.0]);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      await hold(244);
      expect(find.text('Mat aligned'), findsOneWidget);
      await capture('mat-aligned');
      await hold(205);
      expect(find.text('Save this angle'), findsOneWidget);
      await capture('mat');
      await tester.ensureVisible(find.text('Save this angle'));
      await tester.pump();
      await tester.tap(find.text('Save this angle'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Bedroom');
      await tester.enterText(
        find.byType(TextField).last,
        'Left edge of the door',
      );
      await tester.ensureVisible(find.text('Save guide'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save guide'));
      await tester.pumpAndSettle();
      expect(find.text('39° to the right'), findsOneWidget);
      await capture('room');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    },
    timeout: const Timeout(Duration(minutes: 35)),
    skip: const String.fromEnvironment('PREVIEW_FONTS').isEmpty,
  );
}
