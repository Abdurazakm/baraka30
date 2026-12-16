import 'package:baraka30/widgets/app_tool.dart';
import 'package:baraka30/widgets/home_shortcuts.dart';
import 'package:baraka30/screens/setup_screen.dart';
import 'package:baraka30/services/app_language.dart';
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
  Future<void> show(WidgetTester tester, {double scale = 1}) async {
    await tester.pumpWidget(
      AppLanguageScope(
        controller: language,
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: SetupScreen(prefs: prefs, onFinished: () => finished = true),
          ),
        ),
      ),
    );
  }

  test(
    'returning users bypass setup even with only a legacy bookmark',
    () async {
      expect(needsSetup(prefs), true);
      await prefs.setInt('quran_bookmark', 42);
      expect(needsSetup(prefs), false);
      expect(prefs.getInt('quran_bookmark'), 42);
    },
  );
  testWidgets('skip at large text requires no city or permissions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await show(tester, scale: 2);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(finished, true);
    expect(prefs.getKeys(), {setupDoneKey});
    expect(needsSetup(prefs), false);
  });
  testWidgets(
    'language switches immediately and manual city saves only on finish',
    (tester) async {
      await show(tester);
      await tester.tap(find.text('አማርኛ'));
      await tester.pumpAndSettle();
      expect(find.text('እንኳን ደህና መጡ'), findsOneWidget);
      await tester.tap(find.text('ያለ GPS ይምረጡ'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ሪያድ');
      await tester.pumpAndSettle();
      expect(find.text('Jeddah'), findsNothing);
      await tester.tap(find.text('Riyadh'));
      await tester.pumpAndSettle();
      expect(prefs.containsKey('prayer.city'), false);
      await tester.ensureVisible(find.text('ጀምር'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ጀምር'));
      await tester.pumpAndSettle();
      expect(finished, false);
      expect(find.textContaining('5 ሙሉ አዛን'), findsOneWidget);
      // The reminder switches can put the prayer rows below the fold.
      await tester.drag(find.byType(ListView).first, const Offset(0, -520));
      await tester.pumpAndSettle();
      expect(find.text('ሙሉ አዛን'), findsWidgets);
      await tester.tap(find.text('ዝለል'));
      await tester.pumpAndSettle();
      expect(prefs.containsKey('prayer.alerts'), false);
      expect(finished, true);
      expect(prefs.getString('prayer.city'), 'Riyadh');
      expect(prefs.getString(AppLanguageController.prefKey), 'am');
      expect(prefs.containsKey('user_lat'), false);
    },
  );
  testWidgets('shortcut changes require saving, persist by ID and reset', (
    tester,
  ) async {
    final tools = [
      for (final (name, title) in [
        ('planner', 'Planner'),
        ('azkar', 'Daily Azkar'),
        ('dhikr', 'Tasbih'),
        ('qibla', 'Qibla'),
        ('alerts', 'Azan alerts'),
        ('listen', 'Listen'),
      ])
        AppTool(name, ToolGroup.worship, Icons.star, title, () async {}),
    ];
    const saved = ['/planner', '/azkar'];
    await prefs.setStringList(shortcutKey, saved);
    await tester.pumpWidget(
      AppLanguageScope(
        controller: language,
        child: MaterialApp(
          home: Scaffold(
            body: HomeShortcuts(prefs: prefs, tools: tools),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label).last);
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
    }

    await tap('Edit shortcuts');
    await tap('Tasbih');
    await tap('Cancel');
    expect(prefs.getStringList(shortcutKey), saved);
    await tap('Edit shortcuts');
    await tap('Daily Azkar');
    await tap('Tasbih');
    await tester.tap(find.byTooltip('Move up').last);
    await tester.pumpAndSettle();
    await tap('Save');
    expect(prefs.getStringList(shortcutKey), ['/dhikr', '/planner']);
    expect(find.text('Daily Azkar'), findsNothing);
    await tap('Edit shortcuts');
    await tap('Reset');
    await tap('Save');
    expect(prefs.getStringList(shortcutKey), defaultShortcuts);
    expect(visibleShortcuts(['/unknown', '/azkar', '/azkar'], tools), [
      '/azkar',
    ]);
    expect(visibleShortcuts([], tools), isEmpty);
  });
}
