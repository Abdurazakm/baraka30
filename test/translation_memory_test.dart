import 'package:flutter_test/flutter_test.dart';
import 'package:quran_flutter/quran_flutter.dart';
import 'package:baraka30/services/translation_review.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Only core translations load on startup. Other editions replace one another.',
    () async {
      await Quran.initialize();
      expect(QuranLanguage.values.where(Quran.isLoaded).toSet(), {
        QuranLanguage.english,
        QuranLanguage.amharic,
      });
      expect(Quran.getSurahAsList(), hasLength(114));
      expect(bundledMeaning(QuranLanguage.amharic, 11, 82), isNull);
      await Future.wait([
        Quran.loadTranslation(QuranLanguage.french),
        Quran.loadTranslation(QuranLanguage.french),
      ]);
      expect(bundledMeaning(QuranLanguage.french, 1, 1), isNotEmpty);
      await Quran.loadTranslation(QuranLanguage.spanish);
      expect(Quran.isLoaded(QuranLanguage.french), false);
      expect(bundledMeaning(QuranLanguage.spanish, 16, 13), isNull);
      expect(bundledMeaning(QuranLanguage.spanish, 1, 2), isNotEmpty);
      expect(QuranLanguage.values.where(Quran.isLoaded), hasLength(3));
    },
  );
}
