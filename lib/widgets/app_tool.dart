import 'package:flutter/material.dart';
import '../screens/azkar_screen.dart';

enum ToolGroup {
  worship,
  quran,
  learn,
  daily,
  settings;

  String label(BuildContext context) => switch (this) {
    worship => words(context, 'Prayer & Azkar', 'ሰላት እና አዝካር'),
    quran => words(context, 'Quran & reading', 'ቁርአን እና ንባብ'),
    learn => words(context, 'Study & library', 'ጥናት እና ቤተ መጻሕፍት'),
    daily => words(context, 'Daily life', 'ዕለታዊ ሕይወት'),
    settings => words(context, 'Settings & downloads', 'ቅንብሮች እና ማውረዶች'),
  };
}

class AppTool {
  const AppTool(
    this.id,
    this.group,
    this.icon,
    this.title,
    this.open, {
    this.keywords = '',
    this.collection,
  });
  final String id, title, keywords;
  final ToolGroup group;
  final IconData icon;
  final Future<void> Function() open;
  final ({String name, String detail})? collection;

  bool matches(String query) {
    final text = '$title $shortcutId ${collection?.name ?? ''} $keywords'
        .toLowerCase();
    return query
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every(text.contains);
  }

  // Preserve the original named route IDs saved by Home.
  String get shortcutId => id == 'study' ? '/assistant' : '/$id';
}
