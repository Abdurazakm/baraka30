import 'package:baraka30/features/adhkar/data/library.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baraka30/main.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:geolocator/geolocator.dart';

class _NoGps extends GeolocatorPlatform {
  @override
  Future<bool> isLocationServiceEnabled() async => false;
}

void main() {
  testWidgets(
    'all main tabs follow live language switches',
    (WidgetTester tester) async {
      final platform = GeolocatorPlatform.instance;
      GeolocatorPlatform.instance = _NoGps();
      addTearDown(() => GeolocatorPlatform.instance = platform);
      SharedPreferences.setMockInitialValues({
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
      await tester.pumpWidget(BarakaApp(languageController: controller));
      await tester.pumpAndSettle();
      for (final tab in [0, 2, 3, 4, 1]) {
        await tester.tap(find.byType(NavigationDestination).at(tab));
        await tester.pumpAndSettle();
        for (final lang in [
          ...AppLanguage.values.skip(1),
          AppLanguage.english,
        ]) {
          await controller.setLanguage(lang);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$tab $lang');
          final navigation = tester.widgetList<NavigationDestination>(
            find.byType(NavigationDestination),
          );
          expect(navigation.map((d) => d.label), [
            for (final source in ['Home', 'Quran', 'Prayer', 'Azkar', 'More'])
              lang.localize(source),
          ]);
          final content = tester
              .widgetList<Text>(find.byType(Text))
              .map((t) => t.data)
              .whereType<String>()
              .join('\n');
          if (lang != AppLanguage.english) {
            expect(
              content,
              isNot(
                matches(
                  RegExp(
                    r'\b(On track for|blocks|entries|readings|Remind me|Set your location|Fajr \+ Read)\b',
                  ),
                ),
              ),
              reason: '$tab $lang',
            );
          }
          if (tab == 3) {
            expect(content, contains(lang.localize('Adhkar & duas')));
          }
          if (tab == 4) expect(content, contains(lang.localize('Find a tool')));
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
    timeout: const Timeout(Duration(minutes: 8)),
  );
}
