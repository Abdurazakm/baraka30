import 'dart:io';

import 'package:baraka30/features/library/subjects.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/labels/essentials.dart';
import 'package:baraka30/services/labels/library.dart';
import 'package:baraka30/services/labels/streak.dart';
import 'package:flutter_test/flutter_test.dart';

/// Words that stay as they are in every language, or are never shown.
const _unshown = {
  'Not saved',
  // A font family.
  'Amiri',
  // Each language under its own name.
  'Français',
  'Kiswahili',
  'Hausa',
  'Bahasa Indonesia',
  // The same word in Somali.
  'Sepia',
};

void main() {
  final maps = {...libraryLabels, ...essentialsLabels, ...streakLabels};
  final tokens = RegExp(r'\{v\d+\}');

  test('no label is defined twice', () {
    expect(
      maps.length,
      libraryLabels.length + essentialsLabels.length + streakLabels.length,
    );
  });

  test('every label covers five languages and keeps its values', () {
    for (final MapEntry(key: source, value: drafts) in maps.entries) {
      expect(drafts, hasLength(5), reason: source);
      for (final draft in drafts) {
        expect(draft.trim(), isNotEmpty, reason: source);
        expect(
          tokens.allMatches(draft).map((m) => m[0]).toSet(),
          tokens.allMatches(source).map((m) => m[0]).toSet(),
          reason: '$source → $draft',
        );
      }
    }
  });

  test('every script matches its language', () {
    final arabic = RegExp('[\u0600-\u06ff]');
    final ethiopic = RegExp('[\u1200-\u137f]');
    for (final MapEntry(key: source, value: drafts) in maps.entries) {
      expect(drafts[0], contains(ethiopic), reason: source);
      expect(drafts[1], contains(arabic), reason: source);
      expect(drafts[0].replaceAll('ﷺ', ''), isNot(contains(arabic)));
      for (final latin in [drafts[2], drafts[4]]) {
        expect(latin, isNot(contains(ethiopic)), reason: source);
        expect(latin, isNot(contains(arabic)), reason: source);
      }
      // A prophet's name keeps its transliteration where no source confirms
      // the spelling.
      if (!prophets.any((p) => p.title == source)) {
        expect(drafts[3], contains(ethiopic), reason: source);
      }
    }
  });

  test('every new screen has wording in every language', () {
    final literal = RegExp(
      r'"((?:[^"\\\n]|\\.)*)"'
      r"|'((?:[^'\\\n]|\\.)*)'",
    );
    final missing = <String>{};
    for (final file in [
      ...Directory('lib/features/library').listSync().whereType<File>(),
      ...Directory('lib/features/streak').listSync().whereType<File>(),
      File('lib/tafsir/about.dart'),
      File('lib/widgets/info_sheet.dart'),
    ]) {
      final source = file
          .readAsStringSync()
          .replaceAll(RegExp(r'^\s*(import|export) .*$', multiLine: true), '')
          .replaceAll(RegExp(r'//.*$', multiLine: true), '')
          // Logs and internal errors are never shown to a reader.
          .replaceAll(RegExp(r"(debugPrint|StateError)\(\s*'[^']*',?\s*\)"), '')
          // Keywords are search terms and work titles are proper names.
          .replaceAll(RegExp(r"keywords:\s*'[^']*'"), '')
          .replaceAll(
            RegExp(r'const tafsirWorks = .*?\n\};', dotAll: true),
            '',
          );
      for (final match in literal.allMatches(source)) {
        final text = (match[1] ?? match[2]!).replaceAll(r"\'", "'");
        if (text.contains(r'$') ||
            !RegExp(r'^[A-Z1{]').hasMatch(text) ||
            !RegExp('[A-Za-z]{3}').hasMatch(text.replaceAll(tokens, '')) ||
            RegExp('^(Invalid|Unknown) ').hasMatch(text) ||
            _unshown.contains(text)) {
          continue;
        }
        for (final language in AppLanguage.values.skip(1)) {
          if (language.localize(text) == text &&
              !prophets.any((p) => p.title == text)) {
            missing.add('$text · ${language.code}');
          }
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('the reminder actions use clear Amharic', () {
    expect(AppLanguage.amharic.localize('Open Adhkar'), 'አዝካር ይክፈቱ');
    expect(AppLanguage.amharic.localize('Nuh'), 'ኑሕ');
    expect(AppLanguage.oromo.localize('Nuh'), 'Nuh');
  });
}
