import 'package:baraka30/screens/privacy_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('privacy details and license access work offline', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyScreen()));
    expect(find.text('Privacy and data'), findsOneWidget);
    expect(find.textContaining('EveryAyah'), findsOneWidget);
    expect(find.textContaining('unprotected backup'), findsOneWidget);
    expect(find.textContaining('streak history, Islamic Library'), findsOne);
    expect(find.text('Removing your data'), findsOneWidget);
    await tester.ensureVisible(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open-source licenses'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
