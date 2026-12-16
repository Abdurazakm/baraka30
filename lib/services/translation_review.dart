import 'package:quran_flutter/quran_flutter.dart';

// Damaged rows in quran_flutter 1.0.3. Do not reconstruct missing words.
bool isQuarantined(String language, int surah, int ayah) => const {
  'amharic:11:82',
  'chinese:11:29',
  'kurdish:108:3',
  'spanish:16:13',
}.contains('${language.toLowerCase()}:$surah:$ayah');

String? bundledMeaning(QuranLanguage language, int surah, int ayah) {
  if (isQuarantined(language.value, surah, ayah)) return null;
  try {
    final text = Quran.getVerse(
      surahNumber: surah,
      verseNumber: ayah,
      language: language,
    ).text;
    return text.trim().isEmpty ? null : text;
  } catch (_) {
    return null;
  }
}
