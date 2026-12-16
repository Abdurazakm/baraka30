import 'package:baraka30/screens/rhythm.dart';
import 'package:baraka30/services/notification_service.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/language_catalog.dart' show languageCatalog;
import 'package:baraka30/services/translated_labels.g.dart';
import 'package:baraka30/services/interface_locale.dart';
import 'package:baraka30/services/interface_text.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'weekly reminder labels change without editing personal titles',
    () async {
      SharedPreferences.setMockInitialValues({
        'worship.time.0': '09:00',
        'worship.time.3': '09:00',
        'worship.name.3': 'Home',
      });
      final prefs = await SharedPreferences.getInstance();
      final controller = AppLanguageController();
      for (final l in AppLanguage.values) {
        await controller.setLanguage(l);
        final reminders = dueToday(prefs, DateTime(2026, 12, 18, 10), [
          'a',
          'b',
          'c',
          'd',
        ]);
        expect(
          reminders.first.$2,
          l.localize(NotificationService.weekly.first),
        );
        expect(reminders.last.$2, 'Home');
        expect(l.prayerNames.first, AppStrings(l).prayerFajr());
        expect(l.weekdays, hasLength(7));
      }
    },
  );
  test('all translations preserve template arguments', () {
    List<String> tokens(String value) =>
        RegExp(r'\{\w+\}').allMatches(value).map((m) => m[0]!).toList()..sort();
    for (final entry in translatedLabels.entries) {
      expect(entry.value, hasLength(AppLanguage.values.length - 1));
      for (final text in entry.value) {
        expect(text.trim(), isNotEmpty, reason: entry.key);
        expect(tokens(text), tokens(entry.key), reason: entry.key);
      }
    }
    for (final l in AppLanguage.values.skip(1)) {
      for (final e in languageCatalog[AppLanguage.english]!.entries) {
        if (e.key == 'app_title' || e.key == 'page_number_hint') continue;
        final actual = languageCatalog[l]![e.key]!;
        expect(actual, isNot(e.value), reason: '${l.name} ${e.key}');
        expect(tokens(actual), tokens(e.value), reason: e.key);
      }
    }
  });

  testWidgets('switching from filtered settings clears the old query', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final controller = AppLanguageController();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: controller,
        builder: (context, _) => AppLanguageScope(
          controller: controller,
          child: MaterialApp(
            localizationsDelegates: interfaceDelegates,
            locale: Locale(controller.language.code),
            supportedLocales: [
              for (final l in AppLanguage.values) Locale(l.code),
            ],
            home: const MoreScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final language in [
      ...AppLanguage.values.skip(1),
      AppLanguage.english,
    ]) {
      final search = find.byType(TextField).first;
      await tester.enterText(
        search,
        AppStrings(controller.language).languageLabel(),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<AppLanguage>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(language.label).last);
      await tester.pumpAndSettle();
      expect(controller.language, language);
      final context = tester.element(find.byType(MoreScreen));
      expect(Localizations.localeOf(context).languageCode, language.code);
      expect(
        Directionality.of(context),
        language == AppLanguage.arabic ? TextDirection.rtl : TextDirection.ltr,
      );
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).first)
            .controller
            .text,
        isEmpty,
      );
      expect(find.text(language.localize('Find a tool')), findsOneWidget);
      if (language != AppLanguage.english) {
        expect(
          MaterialLocalizations.of(context).cancelButtonLabel,
          isNot('Cancel'),
        );
        expect(
          MaterialLocalizations.of(context).timePickerDialHelpText,
          isNot('Select time'),
        );
        expect(AppStrings(language).roundLabel(2), isNot(contains('2 Round')));
      }
      expect(interfaceText(context, 'Day {v0}', ['{v1}']), contains('{v1}'));
      final fresh = AppLanguageController();
      await fresh.load();
      expect(fresh.language, language);
      expect(tester.takeException(), isNull);
    }
  });
}
