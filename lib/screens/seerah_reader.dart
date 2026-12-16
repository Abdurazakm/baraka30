part of 'seerah.dart';

extension _SeerahReader on _SeerahState {
  AppBar readerBar(int i) => AppBar(
    leading: BackButton(onPressed: () => open(null)),
    titleSpacing: 0,
    title: Text('${i + 1} / $n', style: const TextStyle(fontSize: 16)),
    actions: [
      IconButton(
        tooltip: focus
            ? t('Show tools', 'መሣሪያዎችን አሳይ')
            : t('Focus mode', 'የትኩረት ሁነታ'),
        onPressed: () {
          focus = !focus;
          redraw();
        },
        icon: Icon(focus ? Icons.fullscreen_exit : Icons.fullscreen),
      ),
      if (!focus) ...[
        IconButton(
          tooltip: l('Reading settings', 'إعدادات القراءة', 'የንባብ ቅንብሮች'),
          icon: const Icon(Icons.text_fields),
          onPressed: languageSheet,
        ),
        IconButton(
          tooltip: t('Bookmark', 'ዕልባት'),
          onPressed: () async {
            if (episode == null) {
              await toggle('saved', '$i');
              return;
            }
            try {
              await serial.star(episode!);
              redraw();
            } catch (_) {
              progressError();
            }
          },
          icon: Icon(
            (episode == null
                    ? list('saved').contains('$i')
                    : serial.stars.contains(episode!))
                ? Icons.bookmark
                : Icons.bookmark_outline,
          ),
        ),
        IconButton(
          tooltip: l('Chapter note', 'ملاحظة الفصل', 'ማስታወሻ'),
          onPressed: () => notes(i),
          icon: const Icon(Icons.edit_note),
        ),
      ],
    ],
  );
  String get storyLabel => l('Story', 'القصة', 'ታሪክ');
  String get sourcesLabel => t('Sources', 'ምንጮች');
  String get reviewLabel => l('Review', 'مراجعة', 'ክለሳ');
  List<String> get depths => [
    l('Quick', 'موجز', 'ማጠቃለያ'),
    l('Detailed', 'مفصل', 'ዝርዝር'),
    l('Deep study', 'تعمّق', 'ጥልቅ ጥናት'),
  ];
  Widget tabs(BuildContext ctx) {
    final colors = Theme.of(ctx).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        for (final (k, label) in [
          storyLabel,
          sourcesLabel,
          reviewLabel,
        ].indexed)
          Expanded(
            child: Semantics(
              selected: area == k,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2,
                      color: k == area ? colors.primary : colors.outlineVariant,
                    ),
                  ),
                ),
                child: TextButton(
                  onPressed: () => tab(k),
                  style: TextButton.styleFrom(
                    foregroundColor: k == area
                        ? colors.primary
                        : colors.onSurfaceVariant,
                    padding: const EdgeInsets.symmetric(
                      vertical: 14,
                      horizontal: 2,
                    ),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: area == k
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> languageSheet() => sheet(
    (ctx, update) => [
      heading(l('Reading language', 'لغة القراءة', 'የንባብ ቋንቋ')),
      Wrap(
        spacing: 6,
        children: [
          for (final (j, name) in ['English', 'العربية', 'አማርኛ'].indexed)
            ChoiceChip(
              label: Text(name),
              selected: language == j,
              onSelected: (_) {
                choice(j);
                update(() {});
              },
            ),
        ],
      ),
      if (language != 0)
        Text(
          l(
            'Draft translation · Language review pending',
            'ترجمة أولية قيد المراجعة',
            'ረቂቅ ትርጉም · ግምገማ ይጠበቃል',
          ),
        ),
      if (episode == null) ...[
        heading(l('Reading depth', 'مستوى القراءة', 'የንባብ ደረጃ')),
        Wrap(
          spacing: 6,
          children: [
            for (final (j, name) in depths.indexed)
              ChoiceChip(
                label: Text(name),
                selected: j == depth,
                onSelected: (_) {
                  mode(j);
                  update(() {});
                },
              ),
          ],
        ),
      ],
      const SizedBox(height: 15),
      Row(
        children: [
          IconButton(
            tooltip: t('Smaller text', 'አሳንስ'),
            icon: const Icon(Icons.text_decrease),
            onPressed: size <= 16
                ? null
                : () {
                    scale(-2);
                    update(() {});
                  },
          ),
          Expanded(
            child: Text(
              '$size',
              style: TextStyle(fontSize: size.toDouble()),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            tooltip: t('Larger text', 'አሳድግ'),
            icon: const Icon(Icons.text_increase),
            onPressed: size >= 32
                ? null
                : () {
                    scale(2);
                    update(() {});
                  },
          ),
        ],
      ),
      const SizedBox(height: 14),
      FilledButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(l('Done', 'تم', 'ጨርስ')),
      ),
    ],
  );

  Widget sourceNote() => Text(
    l(
      'This guide paraphrases the sources. Quran passages, hadith and later historical reports provide different kinds of evidence. A reference can support one detail of a paragraph. Dates can be approximate. The study prompts are editorial reflections.',
      'هذا الدليل يعيد صياغة المصادر. تختلف دلالة الآيات والأحاديث وأخبار السير. قد يخص المصدر تفصيلاً واحدًا من الفقرة. بعض التواريخ تقريبية، والأسئلة للتأمل.',
      'ይህ መመሪያ ምንጮቹን በራሱ ቃላት ያቀርባል። የቁርአን አንቀጾች፣ ሐዲሶችና የታሪክ ዘገባዎች የተለያዩ ማስረጃዎች ናቸው። አንዳንድ ቀናት ግምታዊ ናቸው። ጥያቄዎቹ ለማሰላሰል ናቸው።',
    ),
    style: const TextStyle(height: 1.6),
  );
  Future<void> sourceInfo() => sheet(
    (ctx, _) => [
      heading(status),
      sourceNote(),
      const SizedBox(height: 14),
      Text(
        l(
          'Hadith numbers follow Sunnah.com. Offline edition numbers may differ. No independent grading has been added. Historical accounts from Ibn Hisham and Ibn Kathir vary in strength. Arabic and Amharic drafts await language review.',
          'ترقيم الأحاديث حسب Sunnah.com ويختلف عن الفهرس المحلي. لم نضف أحكامًا جديدة. تتفاوت أخبار ابن هشام وابن كثير في الثبوت. النصان العربي والأمهري قيد المراجعة.',
          'የሐዲስ ቁጥሮች የSunnah.com ናቸው። የመሣሪያው ቁጥር ሊለይ ይችላል። የኢብን ሂሻምና የኢብን ከሢር ዘገባዎች ጥንካሬ ይለያያል። ትርጉሞች ገና አልተገመገሙም።',
        ),
        style: const TextStyle(height: 1.6),
      ),
    ],
  );
  List<Widget> references(List<String> entries) {
    final all = entries.expand(sourceParts).toSet();
    final quran = all.where((e) => e.startsWith('Quran '));
    final reports = all.where(
      (e) => RegExp(r'^(Bukhari|Muslim) \d').hasMatch(e),
    );
    final history = all.where(
      (e) => !quran.contains(e) && !reports.contains(e),
    );
    return [
      for (final (name, items) in [
        (
          l(
            'Quran · open in Study for Tafsir',
            'القرآن · افتح للدراسة والتفسير',
            'ቁርአን · ለተፍሲር ይክፈቱ',
          ),
          quran,
        ),
        (
          l(
            'Hadith · collection references',
            'الحديث · مراجع الكتب',
            'ሐዲስ · ምንጮች',
          ),
          reports,
        ),
        (
          l(
            'Historical context · reports vary',
            'السياق التاريخي · تتفاوت الروايات',
            'ታሪካዊ መረጃ · ዘገባዎች ይለያያሉ',
          ),
          history,
        ),
      ])
        if (items.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: 16, bottom: 6),
            child: Text(name, style: Theme.of(context).textTheme.titleMedium),
          ),
          for (final ref in items)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: ReferenceRow(ref, key: ValueKey(ref)),
              ),
            ),
        ],
    ];
  }

  Future<void> showEvidence(int i, int j) => sheet(
    (ctx, _) => [
      heading('${l("Paragraph", "فقرة", "አንቀጽ")} ${j + 1} · $sourcesLabel'),
      Text(status),
      ...references(
        depth == 0
            ? seerahBibliography(i, book![i].sources)
            : passageSources(i, book![i].sources, j),
      ),
      const SizedBox(height: 12),
      sourceNote(),
      FilledButton(
        onPressed: () async {
          await mark(i, 1);
          if (ctx.mounted) Navigator.pop(ctx);
        },
        child: Text(l('Mark sources studied', 'درست المصادر', 'ምንጮቹን አጥንቻለሁ')),
      ),
    ],
  );

  // Preserve IDs from the original English story and translated study summaries.
  String highlightKey(int i, int j) {
    final alternate = (language == 0) == (depth == 0);
    return '$i:${j + language * 100 + (alternate ? 300 : 0)}';
  }

  String passageId(int i) =>
      '$i:$language${(language == 0) == (depth == 0) ? ":alternate" : ""}';
  TextStyle get readingStyle => TextStyle(
    fontSize: size.toDouble(),
    height: readerLeading.value,
    fontFamily: language == 1
        ? arabicScript.value
        : language == 0
        ? 'serif'
        : null,
  );
  Widget paragraph(BuildContext ctx, int i, int j, String body) {
    final key = highlightKey(i, j), selected = list('highlights').contains(key);
    final colors = Theme.of(ctx).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: selected ? colors.tertiaryContainer : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => toggle('highlights', key),
              onLongPress: () => showEvidence(i, j),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
                child: Text(
                  body,
                  style: readingStyle.copyWith(
                    color: selected
                        ? colors.onTertiaryContainer
                        : colors.onSurface,
                  ),
                ),
              ),
            ),
          ),
          if (!focus)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.menu_book_outlined, size: 17),
                label: Text(
                  depth == 0
                      ? l('Chapter sources', 'مصادر الفصل', 'የምዕራፉ ምንጮች')
                      : l('Related evidence', 'الأدلة ذات الصلة', 'ተዛማጅ ማስረጃ'),
                ),
                onPressed: () => showEvidence(i, j),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> studyCards(int i) => [
    heading(t('Source studies', 'የምንጭ ጥናት')),
    Text(
      l(
        'Guide commentary · read alongside the sources',
        'تعليقات الدليل · اقرأها مع المصادر',
        'የመመሪያው ማብራሪያ · ከምንጮቹ ጋር ያንብቡ',
      ),
    ),
    const SizedBox(height: 12),
    for (final base in [6, 10])
      panel([
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (language == 0)
                Text(
                  studies[i][base],
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              const SizedBox(height: 6),
              Text(studies[i][base + 1 + language], style: readingStyle),
            ],
          ),
        ),
        CheckboxListTile(
          value: list('lessons').contains('$i:$base'),
          onChanged: (_) => toggle('lessons', '$i:$base'),
          title: Text(t('Read', 'አነበብኩ')),
        ),
      ]),
    if (i > 0 || i < n - 1) ...[
      heading(l('In the timeline', 'في التسلسل الزمني', 'በጊዜ ቅደም ተከተል')),
      panel([if (i > 0) chapterRow(i - 1), if (i < n - 1) chapterRow(i + 1)]),
    ],
  ];
  Widget reflection(int i) => panel([
    Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Text(
        episodeReflection(i),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    TextButton.icon(
      icon: const Icon(Icons.edit_note),
      label: Text(l('Personal reflection', 'تأمل شخصي', 'የግል ሐሳብ')),
      onPressed: () => notes(i),
    ),
  ]);

  Widget reader(BuildContext ctx, int i) {
    final read = list('read').contains('$i');
    final top = SeerahLandscape(
      caption: area == 0
          ? '${period(i)}  ·  ${storyMinutes(paragraphs(i), language)} ${['min', 'د', 'ደቂቃ'][language]}'
          : period(i),
      title: chapterTitle(i),
      evening: area == 2,
    );
    return Directionality(
      textDirection: language == 1 ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        children: [
          if (!focus)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: tabs(ctx),
            ),
          Expanded(
            child: area == 0
                ? episode != null
                      ? episodeReader(ctx, episode!)
                      : PassageView(
                          key: ValueKey((i, language, depth)),
                          prefs: prefs,
                          positionKey: practice == null
                              ? 'seerah.position'
                              : 'seerah.practicePosition',
                          passage: passageId(i),
                          restore: restorePosition,
                          focus: focus,
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
                          before: [
                            if (!focus) ...[
                              top,
                              if (MediaQuery.sizeOf(ctx).width >= 600)
                                Wrap(
                                  spacing: 6,
                                  alignment: WrapAlignment.center,
                                  children: [
                                    for (final (k, name) in [
                                      'English',
                                      'العربية · موجز',
                                      'አማርኛ · ማጠቃለያ',
                                    ].indexed)
                                      ActionChip(
                                        label: Text(name),
                                        onPressed: () {
                                          choice(k);
                                          mode(k == 0 ? 1 : 0);
                                        },
                                      ),
                                  ],
                                ),
                              Wrap(
                                spacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TextButton.icon(
                                    onPressed: languageSheet,
                                    icon: const Icon(Icons.tune, size: 18),
                                    label: Text(
                                      '${['EN', 'ع', 'አማ'][language]} · ${depths[depth]}',
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => depth == 1
                                        ? recordings(i * 3)
                                        : speak(i),
                                    icon: const Icon(
                                      Icons.volume_up_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      t('Listen offline', 'ያለ በይነመረብ አዳምጥ'),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: t('Stop', 'አቁም'),
                                    onPressed: stop,
                                    icon: const Icon(
                                      Icons.stop_circle_outlined,
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                status,
                                style: Theme.of(ctx).textTheme.labelMedium,
                              ),
                            ] else
                              Text(
                                chapterTitle(i),
                                style: Theme.of(ctx).textTheme.headlineSmall,
                              ),
                          ],
                          paragraphs: [
                            for (final (j, p) in paragraphs(i).indexed)
                              paragraph(ctx, i, j, p),
                          ],
                          after: [
                            if (focus) ...[
                              heading(sourcesLabel),
                              ...references(
                                seerahBibliography(i, book![i].sources),
                              ),
                            ] else ...[
                              if (depth == 2) ...[
                                ...references(
                                  seerahBibliography(i, book![i].sources),
                                ),
                                ...studyCards(i),
                              ],
                              const Divider(height: 30),
                              Text(
                                t(
                                  'Tap a paragraph to highlight it',
                                  'ለማድመቅ አንቀጹን ይጫኑ',
                                ),
                                textAlign: TextAlign.center,
                                style: Theme.of(ctx).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => tab(1),
                                icon: const Icon(Icons.menu_book_outlined),
                                label: Text(
                                  l(
                                    'Explore the sources',
                                    'استكشف المصادر',
                                    'ምንጮቹን ያስሱ',
                                  ),
                                ),
                              ),
                            ],
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: read,
                              title: Text(t('Chapter completed', 'ምዕራፍ ተጠናቋል')),
                              onChanged: (_) => read ? unfinish(i) : finish(i),
                            ),
                            if (i + 1 < n)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                child: Text(
                                  '${["Up next", "التالي", "ቀጥሎ"][language]}  ·  ${chapterTitle(i + 1)}',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(ctx).textTheme.titleMedium,
                                ),
                              ),
                            FilledButton(
                              onPressed: () => finish(i, next: true),
                              child: Text(
                                i + 1 < n
                                    ? t('Finish & continue', 'ጨርስና ቀጥል')
                                    : t('Finish', 'ጨርስ'),
                              ),
                            ),
                            if (!focus)
                              TextButton.icon(
                                onPressed: () => startSeries(i * 3 + 1),
                                icon: const Icon(Icons.auto_stories_outlined),
                                label: Text(
                                  '$episodeLabel · ${episodeTitle(i * 3 + 1)}',
                                ),
                              ),
                            if (i > 0)
                              TextButton(
                                onPressed: () => open(i - 1),
                                child: Text(t('Previous', 'ቀዳሚ')),
                              ),
                          ],
                        )
                : ListView(
                    key: ValueKey((i, area, language)),
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
                    children: [
                      top,
                      const SizedBox(height: 14),
                      if (area == 1) ...[
                        Text(status, style: Theme.of(ctx).textTheme.labelLarge),
                        ...references(seerahBibliography(i, book![i].sources)),
                        TextButton(
                          onPressed: sourceInfo,
                          child: Text(
                            l(
                              'How to read the sources',
                              'كيف تقرأ المصادر',
                              'ምንጮቹን እንዴት ያንብቡ',
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => mark(i, 1),
                          icon: Icon(
                            progress.completed(i, 1)
                                ? Icons.check_circle
                                : Icons.done,
                          ),
                          label: Text(
                            l(
                              'Mark sources studied',
                              'درست المصادر',
                              'ምንጮቹን አጥንቻለሁ',
                            ),
                          ),
                        ),
                        ...studyCards(i),
                        TextButton.icon(
                          onPressed: () => reportCorrection(
                            context,
                            'Seerah ${i + 1} · ${book![i].title}',
                          ),
                          icon: const Icon(Icons.flag_outlined),
                          label: Text(t('Report an issue', 'ችግር ሪፖርት ያድርጉ')),
                        ),
                        FilledButton(
                          onPressed: () => tab(2),
                          child: Text(reviewLabel),
                        ),
                      ] else ...[
                        StudyQuiz(
                          i,
                          prefs,
                          key: ValueKey((i, language)),
                          language: language,
                          onRated: redraw,
                          explanation: ExpansionTile(
                            key: PageStorageKey(('context', i, language)),
                            title: Text(
                              tr(
                                'Why this answer?',
                                'لماذا هذا الجواب؟',
                                'ለምን ይህ መልስ ሆነ?',
                              ),
                            ),
                            tilePadding: EdgeInsets.zero,
                            children: [
                              if (i == 17) Text(book![i].period),
                              Text(
                                paragraphs(i, mode: 1)[recallParagraph[i]],
                                style: readingStyle,
                              ),
                              ...references(
                                passageSources(
                                  i,
                                  book![i].sources,
                                  recallParagraph[i],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (progress.review(i) != null)
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(
                              '${l("Next review", "المراجعة التالية", "ቀጣይ ክለሳ")} · ${MaterialLocalizations.of(ctx).formatMediumDate(progress.review(i)!.due)}',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        reflection(i),
                        OutlinedButton.icon(
                          onPressed: () => tab(1),
                          icon: const Icon(Icons.menu_book_outlined),
                          label: Text(sourcesLabel),
                        ),
                        const SizedBox(height: 8),
                        FilledButton(
                          onPressed: () {
                            final next = progress
                                .due(n)
                                .where((id) => id != i)
                                .firstOrNull;
                            if (next != null) {
                              open(next, tab: 2, reviewOnly: true);
                            } else {
                              open(null);
                            }
                          },
                          child: Text(
                            progress.due(n).any((id) => id != i)
                                ? l(
                                    'Next review',
                                    'المراجعة التالية',
                                    'ቀጣይ ክለሳ',
                                  )
                                : l('Done', 'تم', 'ጨርስ'),
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> unfinish(int id) async {
    if (progress.review(id)?.outcome == 'read' &&
        !list('quiz').contains('$id')) {
      await prefs.remove('seerah.review.$id');
    }
    await toggle('read', '$id');
  }
}
