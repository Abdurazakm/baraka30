import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/more_screen.dart';
import 'package:baraka30/screens/setup_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/tour_copy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late AppLanguageController language;
  late bool finished;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    language = AppLanguageController();
    finished = false;
  });

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool replay = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      AppLanguageScope(
        controller: language,
        child: MaterialApp(
          theme: barakaTheme(),
          builder: (context, child) => Directionality(
            textDirection:
                AppLanguageScope.of(context).language == AppLanguage.arabic
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: scale > 1,
              ),
              child: child!,
            ),
          ),
          home: replay
              ? Builder(
                  builder: (context) {
                    final tour = moreTools(
                      context,
                      prefs,
                    ).firstWhere((t) => t.id == 'tour');
                    return Scaffold(
                      body: TextButton(
                        onPressed: tour.open,
                        child: Text(tour.title),
                      ),
                    );
                  },
                )
              : SetupScreen(
                  prefs: prefs,
                  showTour: true,
                  onFinished: () => finished = true,
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('tour supports swiping and back, then opens optional setup', (
    tester,
  ) async {
    await show(tester);
    expect(find.text('Time for prayer'), findsOneWidget);
    expect(find.text('Welcome'), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(-330, 0));
    await tester.pumpAndSettle();
    expect(find.text('The Quran, offline'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Time for prayer'), findsOneWidget);
    await tap(tester, 'Continue');
    await tap(tester, 'Continue');
    expect(find.text('Daily remembrance'), findsOneWidget);
    await tap(tester, 'Set up Baraka');
    expect(find.text('Welcome'), findsOneWidget);
    expect(find.text('Baraka'), findsOneWidget);
    expect(finished, isFalse);
    await tap(tester, 'Skip');
    expect(finished, isTrue);
    expect(needsSetup(prefs), isFalse);
  });

  testWidgets(
    'Arabic and large type allow skipping without city or permissions',
    (tester) async {
      await prefs.setBool(setupDoneKey, false);
      await show(tester, size: const Size(320, 568), scale: 2);
      await tap(tester, 'English');
      await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<AppLanguage>, 'العربية'),
      );
      await tester.pumpAndSettle();
      expect(language.language, AppLanguage.arabic);
      expect(needsSetup(prefs), isTrue);
      final copy = TourCopy.forLanguage(AppLanguage.arabic);
      expect(
        Directionality.of(tester.element(find.byType(PageView))),
        TextDirection.rtl,
      );
      await tap(tester, copy.next);
      expect(find.text(copy.titles[1]), findsOneWidget);
      await tap(tester, copy.skip);
      expect(finished, isTrue);
      expect(prefs.getKeys(), {setupDoneKey, AppLanguageController.prefKey});
      expect(needsSetup(prefs), isFalse);
    },
  );

  testWidgets(
    'replay in landscape returns to More with reading history intact',
    (tester) async {
      await prefs.setInt('quran_bookmark', 42);
      await show(tester, size: const Size(740, 360), replay: true);
      await tap(tester, 'Explore Baraka');
      await tap(tester, 'Continue');
      await tap(tester, 'Continue');
      await tap(tester, 'Done');
      expect(find.text('Explore Baraka'), findsOneWidget);
      expect(prefs.getInt('quran_bookmark'), 42);
      expect(prefs.containsKey(setupDoneKey), isFalse);
    },
  );
}
