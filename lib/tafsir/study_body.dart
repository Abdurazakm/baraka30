import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../screens/azkar_screen.dart';
import 'controller.dart';
import 'offline_commentary.dart';
import 'models.dart';
import 'repository.dart';

/// Direct ListView children keep lengthy commentaries lazily laid out.
List<Widget> studyBody(
  BuildContext context,
  StudyController study,
  bool references,
  double size,
  ValueChanged<Ayah> open,
) {
  String t(String en, String am) => words(context, en, am);
  final styles = Theme.of(context).textTheme;
  final reading = study.selected;
  final edition = reading?.edition;
  final related = {if (references) ...?reading?.references}..remove(study.ayah);
  final matches = study.matches;
  final alternative = study.available.where(
    (r) => r.edition.language == edition?.language,
  );
  Widget retry(VoidCallback action) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      icon: const Icon(Icons.refresh),
      onPressed: action,
      label: Text(t('Retry', 'እንደገና ሞክር')),
    ),
  );
  Widget paragraph(String text, {bool rtl = false}) {
    final arabic = RegExp(
      r'^[^a-zA-Z\u0600-\u06ff]*[\u0600-\u06ff]',
    ).hasMatch(text);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: SelectableText(
        text,
        textDirection: rtl || arabic ? TextDirection.rtl : TextDirection.ltr,
        style: TextStyle(
          fontSize: arabic ? size + 4 : size,
          height: arabic ? 1.85 : 1.65,
          fontFamily: arabic && (!rtl || edition?.language == 'arabic')
              ? 'Uthmanic'
              : null,
        ),
      ),
    );
  }

  return [
    if (study.works.contains(study.work))
      DropdownButton<String>(
        key: const ValueKey('tafsir-work'),
        underline: const Divider(),
        menuMaxHeight: 420,
        value: study.work,
        isExpanded: true,
        items: [
          for (final work in study.works)
            DropdownMenuItem(
              value: work,
              child: Text(work, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (work) {
          if (work != null && work != study.work) study.load(scholar: work);
        },
      ),
    if (study.loading) const LinearProgressIndicator(minHeight: 2),
    if (edition != null) ...[
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 8,
          children: [
            for (final language in study.languages)
              ChoiceChip(
                label: Text(
                  study.available
                      .firstWhere((r) => r.edition.language == language)
                      .edition
                      .label,
                ),
                selected: edition.language == language,
                onSelected: (_) => study.choose(
                  study.available.firstWhere(
                    (r) => r.edition.language == language,
                  ),
                ),
              ),
          ],
        ),
      ),
      if (alternative.length > 1)
        DropdownButton<Reading>(
          isExpanded: true,
          value: reading,
          items: [
            for (final r in alternative)
              DropdownMenuItem(value: r, child: Text(r.edition.slug)),
          ],
          onChanged: (r) {
            if (r != null) study.choose(r);
          },
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Text(
              reading!.personal
                  ? t('My copy · Unverified', 'የግል ቅጂ · ያልተረጋገጠ')
                  : edition.title,
              style: styles.titleMedium,
            ),
          ),
          IconButton(
            icon: Icon(
              reading.saved ? Icons.offline_pin_outlined : Icons.info_outline,
            ),
            tooltip: t('Source and storage', 'ምንጭ'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(
                  reading.personal
                      ? t('Personal copy', 'የግል ቅጂ')
                      : edition.title,
                ),
                content: SelectableText(
                  reading.personal
                      ? t(
                          'Imported from your device. The work and text have not been independently verified.',
                          'ከመሣሪያዎ የገባ ያልተረጋገጠ ቅጂ።',
                        )
                      : '${edition.source}\nSpa5k ${TafsirRepository.version} · ${edition.slug}\n${reading.saved ? t("Saved offline", "ተቀምጧል") : t("Online only", "በበይነመረብ ብቻ")}',
                ),
                actions: [
                  if (!reading.personal)
                    TextButton.icon(
                      icon: const Icon(Icons.copy_outlined),
                      label: Text(t('Copy source', 'ምንጭ ቅዳ')),
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(
                            text:
                                '${study.ayah.surah}:${study.ayah.verse} · ${edition.title} · ${edition.label} · ${edition.slug} · Spa5k ${TafsirRepository.version} · ${edition.source}',
                          ),
                        );
                        Navigator.pop(ctx);
                      },
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(MaterialLocalizations.of(ctx).closeButtonLabel),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      if (reading.range != null && reading.range!.$1 != reading.range!.$2)
        Text(
          '${t("Shared commentary", "የጋራ ተፍሲር")} · ${study.ayah.surah}:${reading.range!.$1}–${reading.range!.$2}',
        ),
    ],
    if (kDebugMode)
      Text(
        t(
          'Study preview · Independent review pending',
          'የሙከራ ስሪት · ግምገማ ይጠበቃል',
        ),
        style: styles.bodySmall,
      ),
    if (study.failed &&
        !study.loading &&
        TafsirRepository.catalogAvailable) ...[
      Text(
        edition == null
            ? t(
                'No independently reviewed copy available. Check your connection or try another work.',
                'የተገመገመ ቅጂ አይገኝም። ግንኙነትዎን ያረጋግጡ።',
              )
            : t(
                'Some editions could not be checked.',
                'አንዳንድ እትሞችን ማረጋገጥ አልተቻለም።',
              ),
      ),
      retry(() => study.load()),
    ] else if (!study.loading &&
        edition == null &&
        TafsirRepository.catalogAvailable)
      Text(t('This work has no entry for this verse.', 'ለዚህ አንቀጽ ተፍሲር የለም።')),
    if (edition == null && !study.loading)
      OfflineCommentary(
        key: ValueKey(study.ayah),
        ayah: study.ayah,
        language: study.preferred,
        work: study.work,
        size: size,
      ),
    const SizedBox(height: 18),
    if (!references && reading != null)
      for (final p in reading.paragraphs)
        paragraph(p, rtl: reading.edition.rtl),
    if (references) ...[
      Text(
        t('Verse citations in this commentary', 'በተፍሲሩ የተጠቀሱ አንቀጾች'),
        style: styles.titleMedium,
      ),
      if (related.isEmpty && !study.loading)
        Text(t('No numbered verse citations found.', 'የተጠቀሰ አንቀጽ አልተገኘም።')),
      for (final ref in related)
        Card(
          child: ListTile(
            onTap: () => open(ref),
            trailing: const Icon(Icons.chevron_right),
            title: Text(
              '${Quran.getSurah(ref.surah).nameEnglish} · ${ref.surah}:${ref.verse}',
            ),
            subtitle: Text(
              Quran.getVerse(
                surahNumber: ref.surah,
                verseNumber: ref.verse,
              ).text,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Uthmanic',
                height: 1.8,
                fontSize: size + 4,
              ),
            ),
          ),
        ),
      const Divider(height: 32),
      if (study.additional.isNotEmpty) ...[
        Text(
          interfaceText(context, "Sahih Muslim · Tafsir"),
          style: styles.titleMedium,
        ),
        Text(
          interfaceText(context, "Hadith API · English · Book 56"),
          style: styles.bodySmall,
        ),
        for (final report in study.additional) ...[
          Text(
            interfaceText(context, "Hadith API #{v0}", [report.number]),
            style: styles.labelLarge,
          ),
          paragraph(report.text),
        ],
      ],
      if (study.muslimError) retry(study.loadMuslim),
      Text(
        interfaceText(context, "Sahih al-Bukhari · Tafsir"),
        style: styles.titleMedium,
      ),
      Text(
        interfaceText(context, "Hadith API · English · Book 65"),
        style: styles.bodySmall,
      ),
      if (study.reportError) ...[
        Text(t('Hadith collection unavailable', 'የሐዲስ ስብስብ አይገኝም')),
        retry(study.references),
      ] else if (matches == null)
        const LinearProgressIndicator()
      else if (matches.isEmpty)
        Text(t('No indexed report for this verse.', 'ለዚህ አንቀጽ ሐዲስ አልተገኘም።'))
      else
        for (final report in matches) ...[
          const SizedBox(height: 14),
          Text(
            interfaceText(context, "Sahih al-Bukhari {v0}", [report.number]),
            style: styles.labelLarge,
          ),
          paragraph(report.text),
        ],
    ],
  ];
}
