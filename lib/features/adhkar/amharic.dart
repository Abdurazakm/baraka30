import 'dart:convert';
import 'package:flutter/services.dart';
import '../../services/resource_manifest.dart';
import 'data/library.dart';

/// Pronunciation aids must be reviewed independently of meanings. Only exact
/// matches for both Arabic text and item ID are eligible to appear.
class AmharicAid {
  const AmharicAid(this.meaning, this.pronunciation, this.source);
  final String? meaning, pronunciation;
  final String source;
  static const index = 'assets/data/adhkar_amharic.json';

  static AmharicAid? parse(DhikrItem item, Map<String, dynamic> row) {
    if (item.arabic.isEmpty ||
        row['arabic'] != item.arabic ||
        row['item'] != item.id) {
      return null;
    }
    final origin = row['source'];
    if (origin is! String || origin.trim().isEmpty) return null;
    String? text(String key) {
      final value = row[key];
      if (value is String && RegExp(r'[\u1200-\u137f]').hasMatch(value)) {
        return value;
      }
      return null;
    }

    final translation = text('meaning'), guide = text('pronunciation');
    if (translation == null && guide == null) return null;
    return AmharicAid(translation, guide, origin);
  }

  static Future<Map<String, AmharicAid>> load(AdhkarCategory c) async {
    if (!resourceAvailable(index)) return {};
    final bytes = Uint8List.sublistView(await rootBundle.load(index));
    checkResource(index, bytes);
    final rows = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final result = <String, AmharicAid>{};
    for (final entry in c.entries) {
      for (final item in entry.items) {
        final row = rows[item.id];
        if (row is Map<String, dynamic>) {
          final aid = parse(item, row);
          if (aid != null) result[item.id] = aid;
        }
      }
    }
    return result;
  }
}
