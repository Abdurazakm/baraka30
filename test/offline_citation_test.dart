import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:baraka30/screens/hadith_library.dart';
import 'package:baraka30/screens/learning_tools.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Seerah citation opens the matching bundled Bukhari record', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const key = 'assets/data/bukhari.json';
    final book = File(key).readAsBytesSync();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMessageHandler('flutter/assets', (data) async {
      if (data == null || utf8.decode(Uint8List.sublistView(data)) != key) {
        return null;
      }
      return ByteData.sublistView(book);
    });
    addTearDown(() => messenger.setMockMessageHandler('flutter/assets', null));
    await SharedPreferences.getInstance();
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          theme: ThemeData(splashFactory: InkRipple.splashFactory),
          home: const Scaffold(body: ReferenceRow('Bukhari 3364')),
        ),
      ),
    );
    expect(find.textContaining('#3225'), findsOneWidget);
    // Keep the real isolate that decodes the bundled collection.
    final tile = tester.widget<ListTile>(find.byType(ListTile));
    await tester.runAsync(() async {
      tile.onTap!();
    });
    // Let the isolate run and advance the test clock for platform callbacks.
    final elapsed = Stopwatch()..start();
    while (find.byType(HadithReader).evaluate().isEmpty &&
        find.byType(SnackBar).evaluate().isEmpty &&
        elapsed.elapsed < const Duration(seconds: 70)) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(HadithReader), findsOneWidget);
    final record = tester.widget<HadithReader>(find.byType(HadithReader)).item;
    expect(record.id, '0:3225');
    expect(record.ar, startsWith("وَحَدَّثَنِي عَبْدُ ال"));
    expect(record.en, contains("Narrated Ibn `Abbas: The first"));
    await tester.pageBack();
    // Navigator.pop resumes the reference callback on the real clock.
    elapsed.reset();
    do {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    } while ((find.byType(HadithReader).evaluate().isNotEmpty ||
            find.byType(CircularProgressIndicator).evaluate().isNotEmpty) &&
        elapsed.elapsed < const Duration(seconds: 10));
    expect(find.byType(HadithReader), findsNothing);
    expect(find.byType(ReferenceRow), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
