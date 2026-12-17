import 'package:flutter/material.dart';

import '../screens/azkar_screen.dart';
import 'controller.dart';

import 'models.dart';
import 'repository.dart';

List<Widget> editionControls(BuildContext context, StudyController study) {
  String t(String en, String am) => words(context, en, am);
  final styles = Theme.of(context).textTheme;
  final reading = study.selected;
  final edition = reading?.edition;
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
  return [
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
              DropdownMenuItem(value: r, child: Text(r.edition.title)),
          ],
          onChanged: (r) {
            if (r != null) study.choose(r);
          },
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(child: Text(edition.title, style: styles.titleMedium)),
          IconButton(
            icon: Icon(
              reading!.saved ? Icons.offline_pin_outlined : Icons.info_outline,
            ),
            tooltip: t('Source and storage', 'ምንጭ'),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(edition.title),
                content: Text(
                  '${edition.credit}\n${reading.saved ? t("Saved offline", "ተቀምጧል") : t("Online only", "በበይነመረብ ብቻ")}',
                ),
                actions: [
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
    if (TafsirRepository.preview)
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
    if (!TafsirRepository.catalogAvailable && edition == null && !study.loading)
      Text(t('This edition is awaiting review.', 'ይህ እትም ግምገማ ይጠብቃል።')),
    const SizedBox(height: 14),
  ];
}
