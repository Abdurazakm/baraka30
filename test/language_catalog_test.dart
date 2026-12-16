import 'dart:convert';
import 'dart:io';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/language_catalog.dart' show languageCatalog;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'review worksheet contains each central UI string in all six languages',
    () {
      final rows =
          jsonDecode(
                File(
                  'assets/i18n/translation_workbench.json',
                ).readAsStringSync(),
              )['rows']
              as List;
      final keys = rows.map((e) => e['key']).toSet();
      expect(keys.length, rows.length);
      for (final language in AppLanguage.values) {
        final catalog = languageCatalog[language]!;
        expect(catalog.keys.toSet(), keys);
        for (final row in rows) {
          final key = row['key'];
          expect(catalog[key]?.trim(), isNotEmpty, reason: key);
          expect(row[language.name], catalog[key], reason: key);
        }
      }
    },
  );
  test(
    'goal labels resolve variable names without English endings in Amharic',
    () {
      for (final l in AppLanguage.values) {
        final strings = AppStrings(l);
        for (final n in [1, 2]) {
          for (final value in [
            strings.roundLabel(n),
            strings.goalSetMessage(n),
          ]) {
            expect(value, contains('$n'));
            expect(value, isNot(contains('{')));
            if (l == AppLanguage.amharic) expect(value, isNot(contains('s')));
          }
        }
      }
      expect(AppStrings(AppLanguage.english).roundLabel(2), contains('Rounds'));
    },
  );
}
