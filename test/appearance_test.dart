import 'package:baraka30/appearance.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  test('normal text stays above 4.5 to 1 in each palette', () {
    for (final theme in [
      barakaTheme(),
      barakaTheme(dark: true),
      barakaTheme(dark: true, black: true),
      barakaTheme(palette: Appearance.emerald),
      barakaTheme(palette: Appearance.gold),
    ]) {
      final s = theme.colorScheme;
      for (final (a, b) in [
        (s.onSurface, s.surface),
        (s.primary, s.surface),
        (s.onSurfaceVariant, s.surfaceContainerLow),
        (s.onPrimary, s.primary),
        (s.onPrimaryContainer, s.primaryContainer),
        (s.onTertiaryContainer, s.tertiaryContainer),
        (Colors.white, const Color(0xff395fc0)),
        (const Color(0xff172744), const Color(0xffffd4b6)),
      ]) {
        expect(contrast(a, b), greaterThanOrEqualTo(4.5));
      }
    }
  });
  testWidgets(
    'theme and simple mode survive reopening without changing progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({'quran_current_page': 16});
      final p = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        AppLanguageScope(
          controller: AppLanguageController(),
          child: MaterialApp(
            theme: barakaTheme(),
            home: const AppearanceSettings(),
          ),
        ),
      );
      await tester.tap(find.text('Black • AMOLED'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Simple Home'),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simple Home'));
      await tester.pumpAndSettle();
      appearance.value = Appearance.system;
      simpleHome.value = false;
      loadAppearance(p);
      expect(appearance.value, Appearance.black);
      expect(simpleHome.value, true);
      expect(p.getInt('quran_current_page'), 16);
    },
  );
}
