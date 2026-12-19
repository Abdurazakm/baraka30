import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/interface_locale.dart';
import 'package:baraka30/tafsir/about.dart';
import 'package:baraka30/tafsir/models.dart';
import 'package:baraka30/tafsir/repository.dart';
import 'package:baraka30/widgets/reference_link.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(
    WidgetTester tester,
    Edition edition, {
    bool saved = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () =>
                showAboutTafsir(context, Reading(edition, 'Sample', saved)),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  test('the five main works have complete bibliographic facts', () {
    expect(tafsirWorks.keys.toSet(), {for (final e in Edition.core) e.work});
    for (final MapEntry(key: name, value: work) in tafsirWorks.entries) {
      expect(work.title, isNotEmpty, reason: name);
      expect(work.arabicTitle, contains(RegExp('[\u0600-\u06ff]')));
      expect(work.authors, isNotEmpty, reason: name);
      for (final (author, arabic, died) in work.authors) {
        expect(author, isNotEmpty);
        expect(arabic, contains(RegExp('[\u0600-\u06ff]')));
        expect(died, inInclusiveRange(1, 1500));
      }
    }
    // Al-Jalalayn has two authors.
    expect(tafsirWorks['Al-Jalalayn']!.authors, hasLength(2));
  });

  for (final edition in Edition.core) {
    testWidgets('${edition.work} opens with its own facts', (tester) async {
      await open(tester, edition);
      final work = tafsirWorks[edition.work]!;
      expect(find.text('About this Tafsir'), findsOneWidget);
      expect(find.text('${work.title}\n${work.arabicTitle}'), findsOneWidget);
      for (final (author, _, died) in work.authors) {
        expect(find.textContaining(author), findsOneWidget);
        expect(find.textContaining('Died $died AH'), findsOneWidget);
      }
      expect(find.text('Online only'), findsOneWidget);
      // The original is not a translation.
      expect(find.text('Translator'), findsNothing);
      expect(find.byType(ReferenceLink), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a translation of a main work says what is missing', (
    tester,
  ) async {
    await open(
      tester,
      const Edition('Ibn Kathir', 'en-y', 'english', 'Sample', 'Sample text'),
    );
    expect(
      find.text('The provider does not name the translator.'),
      findsOneWidget,
    );
  });

  testWidgets('unknown facts are said to be unknown', (tester) async {
    await open(
      tester,
      const Edition('Al-Mukhtasar', 'en-x', 'english', 'Sample', 'Sample text'),
      saved: true,
    );
    expect(
      find.text('The provider does not state the author clearly.'),
      findsOneWidget,
    );
    expect(
      find.text('The provider does not say whether this is a translation.'),
      findsOneWidget,
    );
    expect(find.textContaining('Died'), findsNothing);
    expect(find.text('Saved offline'), findsOneWidget);
    // A source that is not an address is never shown as a link.
    expect(find.byType(ReferenceLink), findsOneWidget);
    expect(TafsirRepository.preview, isTrue);
    expect(
      find.textContaining('Independent review of this text is not finished.'),
      findsOneWidget,
    );
  });

  testWidgets('fits a small screen at twice the text size in every language', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final language in AppLanguage.values) {
      final controller = AppLanguageController();
      await controller.setLanguage(language);
      await tester.pumpWidget(
        AppLanguageScope(
          key: ValueKey(language),
          controller: controller,
          child: MaterialApp(
            locale: Locale(language.code),
            supportedLocales: [
              for (final l in AppLanguage.values) Locale(l.code),
            ],
            localizationsDelegates: interfaceDelegates,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showAboutTafsir(
                  context,
                  Reading(Edition.core[3], 'Sample', false),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        find.text(language.localize('About this Tafsir')),
        findsOneWidget,
        reason: language.code,
      );
      expect(tester.takeException(), isNull, reason: language.code);
    }
  });
}
