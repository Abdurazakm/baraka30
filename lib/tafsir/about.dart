import 'package:flutter/material.dart';

import '../services/interface_text.dart';
import '../widgets/info_sheet.dart';
import 'models.dart';
import 'repository.dart';

typedef WorkFacts = ({
  String title,
  String arabicTitle,
  List<(String, String, int)> authors,
});

/// Bibliographic facts for the five main works: the full title, then each
/// author with the Hijri year they died. The provider's own author field often
/// repeats the book title, so it is not used. Other works say that the author
/// is not stated.
const tafsirWorks = <String, WorkFacts>{
  'Ibn Kathir': (
    title: 'Tafsir al-Quran al-Azim',
    arabicTitle: 'تفسير القرآن العظيم',
    authors: [('Ismail ibn Umar ibn Kathir', 'إسماعيل بن عمر بن كثير', 774)],
  ),
  'Al-Tabari': (
    title: "Jami al-Bayan an Ta'wil Ay al-Quran",
    arabicTitle: 'جامع البيان عن تأويل آي القرآن',
    authors: [('Muhammad ibn Jarir al-Tabari', 'محمد بن جرير الطبري', 310)],
  ),
  "As-Sa'di": (
    title: 'Taysir al-Karim al-Rahman fi Tafsir Kalam al-Mannan',
    arabicTitle: 'تيسير الكريم الرحمن في تفسير كلام المنان',
    authors: [
      ("Abd al-Rahman ibn Nasir as-Sa'di", 'عبد الرحمن بن ناصر السعدي', 1376),
    ],
  ),
  'Al-Jalalayn': (
    title: 'Tafsir al-Jalalayn',
    arabicTitle: 'تفسير الجلالين',
    authors: [
      ('Jalal al-Din al-Mahalli', 'جلال الدين المحلي', 864),
      ('Jalal al-Din al-Suyuti', 'جلال الدين السيوطي', 911),
    ],
  ),
  'Al-Qurtubi': (
    title: 'Al-Jami li-Ahkam al-Quran',
    arabicTitle: 'الجامع لأحكام القرآن',
    authors: [('Muhammad ibn Ahmad al-Qurtubi', 'محمد بن أحمد القرطبي', 671)],
  ),
};

/// About this Tafsir. The notices on the reading screen stay where they are.
Future<void> showAboutTafsir(BuildContext context, Reading reading) {
  String t(String text, [List<Object?> v = const []]) =>
      interfaceText(context, text, v);
  final edition = reading.edition;
  final work = tafsirWorks[edition.work];
  final arabic = edition.language == 'arabic';
  return showInfoSheet(
    context,
    title: 'About this Tafsir',
    facts: [
      ('Title', edition.title),
      (
        'Original work',
        work == null ? edition.work : '${work.title}\n${work.arabicTitle}',
      ),
      (
        'Author',
        work == null
            ? t('The provider does not state the author clearly.')
            : [
                for (final (name, arabicName, died) in work.authors)
                  '$name\n$arabicName\n${t('Died {v0} AH', [died])}',
              ].join('\n\n'),
      ),
      ('Language', t(edition.label)),
      if (!arabic)
        (
          'Translator',
          t(
            // The main works were written in Arabic. Others may have been
            // written in the language shown.
            work == null
                ? 'The provider does not say whether this is a translation.'
                : 'The provider does not name the translator.',
          ),
        ),
      ('Provider', '${edition.credit}\n${TafsirRepository.version}'),
      (
        'License',
        t(
          'The provider’s collection uses the MIT License. Separate permission for this text has not been confirmed.',
        ),
      ),
      (
        'Review status',
        t(
          TafsirRepository.preview
              ? 'Independent review of this text is not finished. Ask a qualified scholar before you rely on it.'
              : 'This exact copy passed Baraka’s content review.',
        ),
      ),
      ('Storage', t(reading.saved ? 'Saved offline' : 'Online only')),
    ],
    links: [
      if (Uri.tryParse(edition.source)?.host case final host?
          when host.isNotEmpty)
        edition.source,
      'https://github.com/spa5k/tafsir_api/tree/${TafsirRepository.version}',
    ],
  );
}
