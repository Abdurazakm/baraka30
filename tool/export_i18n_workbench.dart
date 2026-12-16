import 'dart:convert';
import 'dart:io';

import 'package:baraka30/services/language_catalog.dart';

void main() {
  final english = languageCatalog[AppLanguage.english]!;
  final amharic = languageCatalog[AppLanguage.amharic]!;
  final keys = {...english.keys, ...amharic.keys}.toList()..sort();
  // A fresh export cannot overwrite a translator's working copy.
  final outDir = Directory('build/i18n');
  outDir.createSync(recursive: true);
  final tokens = RegExp(r'{[a-zA-Z_]+}');
  String placeholders(String value) =>
      (tokens.allMatches(value).map((m) => m[0]!).toList()..sort()).join(',');
  for (final key in keys) {
    final source = english[key] ?? '';
    for (final lang in AppLanguage.values) {
      final text = languageCatalog[lang]?[key] ?? '';
      if (text.trim().isEmpty || placeholders(source) != placeholders(text)) {
        throw FormatException(
          'Missing text or mismatched placeholders for $key in ${lang.name}',
        );
      }
    }
  }
  final rows = <Map<String, String>>[];
  for (final key in keys) {
    rows.add({
      'key': key,
      'english': english[key] ?? '',
      'amharic': amharic[key] ?? '',
      for (final l in AppLanguage.values.skip(2))
        l.name: languageCatalog[l]![key]!,
      'translator_draft': '',
      'manual_review': '',
      'notes': '',
    });
  }

  final csvPath = '${outDir.path}/translation_workbench.csv';
  final jsonPath = '${outDir.path}/translation_workbench.json';

  File(csvPath).writeAsStringSync(_toCsv(rows));
  File(jsonPath).writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert({'rows': rows}),
  );

  stdout.writeln('Generated: $csvPath');
  stdout.writeln('Generated: $jsonPath');
  stdout.writeln('Total keys: ${keys.length}');
}

String _escapeCsv(String value) {
  final normalized = value.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final escaped = normalized.replaceAll('"', '""');
  return '"$escaped"';
}

String _toCsv(List<Map<String, String>> rows) {
  final headers = [
    'key',
    'english',
    'amharic',
    for (final l in AppLanguage.values.skip(2)) l.name,
    'translator_draft',
    'manual_review',
    'notes',
  ];

  final buffer = StringBuffer();
  buffer.writeln(headers.map(_escapeCsv).join(','));

  for (final row in rows) {
    final fields = headers.map((h) => _escapeCsv(row[h] ?? '')).join(',');
    buffer.writeln(fields);
  }

  return buffer.toString();
}
