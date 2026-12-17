import '../widgets/reference_link.dart';
import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'azkar_screen.dart';
import 'hadith_library.dart';
import 'learning_tools.dart';

// Withhold daily selections while their exact edition, wording, references and
// permissions are pending. This switch does not issue release approval.
bool get dailyContentReady => false;

class SourceStatus extends StatelessWidget {
  const SourceStatus({super.key});
  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final items = [
      (
        Icons.history_edu,
        t('Seerah & Islamic history', 'ሲራና የእስልምና ታሪክ'),
        'A chronological study guide with 36 English stories, condensed Arabic and Amharic drafts and 72 short studies. Related sources support particular details. Historical reports vary in strength. Scholarly and translation reviews are pending. Listening uses an installed Android voice when there is no licensed recording.',
        'Ibn Hisham · al-Sirah al-Nabawiyyah, recension of Ibn Ishaq. Ibn Kathir · al-Bidayah wa al-Nihayah.\nArabic text comparison · Fawaz Ahmed\nhttps://github.com/fawazahmed0/hadith-api',
      ),
      (
        Icons.library_books,
        t('Hadith', 'ሐዲስ'),
        'Al-Bukhari and Muslim, Riyad as-Salihin and the Forty by al-Nawawi. Arabic and English via AhmedBaset. Hadith numbers may differ from print editions. Grading and permission review pending.',
        'https://github.com/AhmedBaset/hadith-json',
      ),
      (
        Icons.calendar_month,
        t('Calendar', 'የቀን መቁጠሪያ'),
        'Umm al-Qura calendar. You can adjust dates by up to two days. Night of Decree search · Bukhari 2017',
        'https://pub.dev/packages/hijri',
      ),
      (
        Icons.auto_stories,
        'Tafsir',
        'Spa5k · open Offline downloads for individual editions, language and source.',
        'https://github.com/spa5k/tafsir_api',
      ),
      (
        Icons.menu_book_outlined,
        t('Printed Quran', 'የታተመ ቁርአን'),
        t(
          'Madani 1405 · 604 offline pages. Image and verse locations checked by software. Visual review and rights pending.',
          'መደኒ 1405 · 604 ገጾች። የባለሙያ ግምገማና ፈቃድ ይጠበቃሉ።',
        ),
        'https://tanzil.net/res/text/metadata/quran-data.xml',
      ),
      (
        Icons.spellcheck,
        t('Word by word', 'ቃል በቃል'),
        t(
          'SadaqaWorks · Arabic words, English glosses and verse transliteration. Preview only. Source rights and scholarly review pending.',
          'የአረብኛ ቃላትና የእንግሊዝኛ ትርጉም። ግምገማ ይጠብቃል።',
        ),
        'https://github.com/SadaqaWorks/Word-By-Word-Quran-Android/tree/b56b5fa05ea061ecea3f9058e86763b3f8601dcc',
      ),
      (
        Icons.headphones,
        t('Quran recitation', 'የቁርአን ንባብ'),
        t(
          'EveryAyah · Eight reciters and English by Ibrahim Walk. Recordings are checked against Maqra before you save or play them. Independent review and rights pending.',
          'ሚሻሪ ራሺድ አላፋሲ · EveryAyah። ግምገማና ፈቃድ ይጠበቃሉ።',
        ),
        'https://everyayah.com/\nhttps://huggingface.co/datasets/maqra-project/mishari-alafasy-128kbps',
      ),
      (
        Icons.translate,
        t('Meanings and Tafsir', 'ትርጉም እና ተፍሲር'),
        t(
          'The translations included here are still under review. No Ibn Kathir edition has been approved.',
          'ትርጉሞች የሙከራ ናቸው። የኢብን ከሲር ተፍሲር ገና አልጸደቀም።',
        ),
        'https://pub.dev/packages/quran_flutter/versions/1.0.3',
      ),
      (
        Icons.library_books_outlined,
        t('Hadith and daily selections', 'ሐዲስ እና ዕለታዊ ምርጫዎች'),
        t(
          'No approved collection yet. Amharic reference for review only.',
          'የጸደቀ ስብስብ ገና የለም። ለግምገማ የተመረጠ የአማርኛ ምንጭ።',
        ),
        'https://hadeethenc.com/am/home',
      ),
      (
        Icons.route_outlined,
        t('Pilgrimage', 'ሐጅ'),
        t(
          'Personal counters only. Check current permit services directly with Nusuk.',
          'የግል ቆጣሪዎች ብቻ። ፈቃዶችን በኑሱክ ያረጋግጡ።',
        ),
        'https://www.nusuk.sa/en/service/umrah-permit/',
      ),
      (
        Icons.record_voice_over_outlined,
        t('Azan recordings', 'የአዛን ድምፆች'),
        t(
          'Ahmed Khalaf · Three unchanged recordings including Fajr. CC BY 4.0. Audio review pending. Personal files are outside this review.',
          'Ahmed Khalaf · 3 ቅጂዎች። ምርመራ ይጠበቃል።',
        ),
        'https://github.com/nandxorandor/Athan/tree/ad2bf1799add51cca4aaf1f123b1c212378c7786',
      ),
      (
        Icons.headphones_outlined,
        t('Quran audio', 'የቁርአን ድምፅ'),
        t(
          'EveryAyah · Arabic and English editions. Recordings are checked against Maqra before playback. Rights and independent listening review pending.',
          'Alafasy · EveryAyah · የድምፅ ግምገማ ይጠበቃል።',
        ),
        'https://huggingface.co/datasets/maqra-project/mishari-alafasy-128kbps',
      ),
      (
        Icons.subtitles_outlined,
        t('Word timings', 'የቃል ጊዜ'),
        t(
          'cpfair/quran-align · CC BY 4.0 · Alafasy. Highlighting may not always match the recitation.',
          'cpfair/quran-align · CC BY 4.0 · የሙከራ ጊዜያት',
        ),
        'https://github.com/cpfair/quran-align/releases/tag/release-2016-11-24',
      ),
      (
        Icons.schedule,
        t('Prayer and calendar', 'ሰላት እና የቀን መቁጠሪያ'),
        t(
          'Calculated times and estimated Hijri dates. Verify locally before relying on them.',
          'የተሰሉ ሰዓቶችና የሂጅራ ግምቶች። በአካባቢዎ ያረጋግጡ።',
        ),
        'https://pub.dev/packages/adhan',
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('Sources and review', 'ምንጮች እና ግምገማ'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t('Preview', 'የሙከራ ስሪት'),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              t(
                'Independent review is pending. The links below are references you can copy.',
                'ገለልተኛ ግምገማ ይጠበቃል። ከታች ያሉትን አድራሻዎች መቅዳት ይችላሉ።',
              ),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.feedback_outlined),
              label: Text(t('Report an issue', 'ችግር ሪፖርት ያድርጉ')),
              onPressed: () async {
                var detail = '', source = '';
                final form = GlobalKey<FormState>();
                final text = await showDialog<String>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: Text(t('Report an issue', 'ችግር ሪፖርት ያድርጉ')),
                    content: Form(
                      key: form,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            decoration: InputDecoration(
                              labelText: interfaceText(
                                context,
                                "Screen or source reference",
                              ),
                            ),
                            onChanged: (v) => source = v.trim(),
                          ),
                          TextFormField(
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? t('Describe the issue', 'ችግሩን ይግለጹ')
                                : null,
                            minLines: 3,
                            maxLines: 8,
                            maxLength: 2000,
                            decoration: InputDecoration(
                              labelText: interfaceText(
                                context,
                                "What should we check?",
                              ),
                            ),
                            onChanged: (v) => detail = v.trim(),
                          ),
                          Text(
                            interfaceText(
                              context,
                              "Leave out private details. Choose who to send your report to next.",
                            ),
                          ),
                        ],
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(t('Cancel', 'ሰርዝ')),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (form.currentState!.validate()) {
                            Navigator.pop(ctx, 'Baraka · $source\n$detail');
                          }
                        },
                        child: Text(t('Share', 'አጋራ')),
                      ),
                    ],
                  ),
                );
                if (text != null && context.mounted) {
                  await shareText(context, text);
                }
              },
            ),
            const CorrectionLog(),
            for (final (icon, title, body, link) in items)
              Card(
                child: ExpansionTile(
                  leading: Icon(icon),
                  title: Text(interfaceText(context, title)),
                  subtitle: Text(interfaceText(context, body)),
                  childrenPadding: const EdgeInsets.all(16),
                  children: [
                    for (final line in link.split('\n'))
                      if (line.startsWith('https://'))
                        ReferenceLink(line)
                      else
                        SelectableText(line),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
