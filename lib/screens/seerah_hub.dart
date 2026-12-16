part of 'seerah.dart';

extension _SeerahHub on _SeerahState {
  List<String> get sections => [
    l('Today', 'اليوم', 'ዛሬ'),
    l('Journey', 'الرحلة', 'ጉዞ'),
    l('Explore', 'استكشف', 'ያስሱ'),
    l('Library', 'مكتبتي', 'ቤተ መጻሕፍት'),
    l('Progress', 'التقدم', 'ሂደት'),
  ];
  Widget navigation(BuildContext ctx) {
    final icons = [
      Icons.wb_twilight,
      Icons.route_outlined,
      Icons.explore_outlined,
      Icons.bookmarks_outlined,
      Icons.insights_outlined,
    ];
    final labels = sections;
    final small =
        MediaQuery.sizeOf(ctx).width < 395 ||
        MediaQuery.textScalerOf(ctx).scale(14) > 16;
    return NavigationBar(
      selectedIndex: section,
      onDestinationSelected: select,
      labelBehavior: small
          ? NavigationDestinationLabelBehavior.onlyShowSelected
          : NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final (i, label) in labels.indexed)
          NavigationDestination(
            icon: Icon(icons[i]),
            label: label,
            tooltip: label,
          ),
      ],
    );
  }

  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 21, bottom: 10),
    child: Text(
      title,
      style: Theme.of(
        context,
      ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
    ),
  );
  Widget panel(List<Widget> children) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
  Widget hub(BuildContext ctx) {
    final items = switch (section) {
      0 => daily(ctx),
      1 => journey(),
      2 => explore(),
      3 => library(),
      _ => stats(ctx),
    };
    return ListView(
      key: PageStorageKey('seerah-hub-$section'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
      children: items,
    );
  }

  List<Widget> daily(BuildContext ctx) {
    final id = today, due = progress.due(n);
    final resume = prefs.containsKey('seerah.last');
    final current = resume ? last : id;
    final count = List.generate(
      n,
      (i) => i,
    ).where((i) => list('read').contains('$i')).length;
    final weekGoal = prefs.getInt('reading.sessions') ?? 1;
    final accent = Theme.of(ctx).colorScheme.primary;
    final activities = [
      l('Read the story', 'اقرأ القصة', 'ታሪኩን ያንብቡ'),
      l('Study the sources', 'ادرس المصادر', 'ምንጮቹን ያጥኑ'),
      l(
        'Explore people and places',
        'استكشف الأشخاص والأماكن',
        'ሰዎችንና ቦታዎችን ያስሱ',
      ),
      l('Write a reflection', 'دوّن تأملك', 'ሐሳብዎን ይጻፉ'),
      l('Recall the lesson', 'راجع الدرس', 'ትምህርቱን ይከልሱ'),
    ];
    final icons = [
      Icons.auto_stories_outlined,
      Icons.menu_book_outlined,
      Icons.travel_explore,
      Icons.edit_note,
      Icons.psychology_outlined,
    ];
    return [
      SeerahLandscape(
        caption:
            '${sections.first}   ·   ${current + 1} / $n   ·   ${period(current)}',
        evening: DateTime.now().hour >= 18,
        title: l('The life of Muhammad ﷺ', 'سيرة محمد ﷺ', 'የነቢዩ ሙሐመድ ﷺ ሕይወት'),
        footer: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 58),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xffffe3ab),
                foregroundColor: const Color(0xff103f36),
              ),
              onPressed: () => open(current, resume: resume),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(
                  '${resume ? t("Continue", "ቀጥል") : t("Begin", "ጀምር")} · ${chapterTitle(current)}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: TextButton.icon(
          icon: const Icon(Icons.info_outline, size: 17),
          label: Text(status, textAlign: TextAlign.center),
          onPressed: sourceInfo,
        ),
      ),
      seriesEntry(ctx),
      panel([
        ListTile(
          leading: Icon(Icons.calendar_today_outlined, color: accent),
          title: Text(
            '${progress.week} / $weekGoal · ${t("Weekly Seerah goal", "የሲራ ሳምንታዊ ግብ")}',
          ),
          subtitle: Text('$count / $n · ${t("chapters read", "የተነበቡ ምዕራፎች")}'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => select(4),
        ),
        if (due.isNotEmpty) ...[
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.history_edu, color: accent),
            title: Text(
              '${l("Ready to review", "حان وقت المراجعة", "ለክለሳ ዝግጁ")} · ${due.length}',
            ),
            subtitle: Text(chapterTitle(due.first)),
            trailing: const Icon(Icons.arrow_forward),
            onTap: () => open(due.first, tab: 2, reviewOnly: true),
          ),
        ],
      ]),
      heading(l('Today’s Seerah', 'سيرة اليوم', 'የዛሬ ሲራ')),
      Text(chapterTitle(id), style: Theme.of(ctx).textTheme.titleMedium),
      const SizedBox(height: 10),
      panel([
        for (int j = 0; j < 5; j++)
          ListTile(
            leading: Icon(
              progress.completed(id, j) ? Icons.check_circle : icons[j],
              color: accent,
            ),
            title: Text(activities[j]),
            subtitle: Text(afterPrayer(j)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              switch (j) {
                case 0:
                  open(id, resume: id == last);
                case 1:
                  open(id, tab: 1);
                case 2:
                  select(2);
                case 3:
                  notes(id);
                case 4:
                  open(id, tab: 2, reviewOnly: true);
              }
            },
          ),
      ]),
      OutlinedButton.icon(
        onPressed: reminders,
        icon: const Icon(Icons.notifications_none),
        label: Text(
          l('Prayer-time reminders', 'تذكير بعد الصلاة', 'ከሶላት በኋላ ማሳሰቢያ'),
        ),
      ),
      const SizedBox(height: 8),
      TextButton.icon(
        onPressed: group,
        icon: const Icon(Icons.groups_outlined),
        label: Text(l('Study together', 'دراسة جماعية', 'በጋራ እንማር')),
      ),
    ];
  }

  Widget searchField() => TextField(
    controller: search,
    onChanged: (v) {
      query = v.trim();
      redraw();
    },
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search),
      hintText: l(
        'Search chapters, people, traits',
        'ابحث عن فصل أو شخصية أو خُلُق',
        'ምዕራፍ፣ ሰው ወይም ባሕርይ ይፈልጉ',
      ),
      suffixIcon: query.isEmpty
          ? null
          : IconButton(
              icon: const Icon(Icons.clear),
              tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
              onPressed: () {
                search.clear();
                query = '';
                redraw();
              },
            ),
    ),
  );
  bool matches(int i) {
    if (query.isEmpty) return true;
    final c = book![i];
    return searchForm(
      [
        c.title,
        c.period,
        c.sources,
        ...c.body,
        shortStories[i],
        ...studies[i],
        ...seerahNarratives[i].expand((e) => e),
        for (final item in [...virtues, ...companions.map((p) => p.$1)])
          if (item.ids.contains(i)) '${item.name} ${item.ar} ${item.am}',
      ].join(' '),
    ).contains(searchForm(query));
  }

  Widget chapterRow(int i, {String? detail, VoidCallback? action}) {
    final done = list('read').contains('$i');
    return ListTile(
      leading: CircleAvatar(
        child: done ? const Icon(Icons.check) : Text('${i + 1}'),
      ),
      title: Text(chapterTitle(i)),
      subtitle: Text(detail ?? period(i)),
      trailing: Icon(
        list('saved').contains('$i') ? Icons.bookmark : Icons.chevron_right,
      ),
      onTap: action ?? () => open(i, resume: i == last),
    );
  }

  Widget get noResults => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      t('No matching chapters', 'ምዕራፍ አልተገኘም'),
      textAlign: TextAlign.center,
    ),
  );
  List<Widget> journey() {
    final ids = [
      for (var i = 0; i < n; i++)
        if ((era == 0 || seerahEras[era - 1].ids.contains(i)) && matches(i)) i,
    ];
    return [
      SeerahLandscape(
        caption: t('Timeline', 'የጊዜ መስመር'),
        title: l('From Makkah to Madinah', 'من مكة إلى المدينة', 'ከመካ ወደ መዲና'),
      ),
      const SizedBox(height: 14),
      searchField(),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        children: [
          for (int k = 0; k <= seerahEras.length; k++)
            ChoiceChip(
              label: Text(
                k == 0 ? l('All', 'الكل', 'ሁሉም') : topicName(seerahEras[k - 1]),
              ),
              selected: era == k,
              onSelected: (_) {
                era = k;
                redraw();
              },
            ),
        ],
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: map,
        icon: const Icon(Icons.map_outlined),
        label: Text(t('Journey map', 'የጉዞ ካርታ')),
      ),
      if (ids.isEmpty) noResults,
      for (final group in seerahEras)
        if (group.ids.any(ids.contains)) ...[
          heading(topicName(group)),
          panel([
            for (final id in group.ids.where(ids.contains)) chapterRow(id),
          ]),
        ],
    ];
  }

  Future<void> map() async {
    final id = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .9,
        child: JourneyMap((id) => Navigator.pop(ctx, id), language: language),
      ),
    );
    if (id != null && mounted && id < n) {
      await mark(today, 2);
      if (mounted) open(id);
    }
  }

  List<Widget> explore() {
    final match = companions.where(
      (p) => searchForm(
        '${p.$1.name} ${p.$1.ar} ${p.$1.am} ${p.$2} ${companionTranslations[p.$1.name]?.join(' ') ?? ''}',
      ).contains(searchForm(query)),
    );
    final ids = [
      for (int i = 0; i < n; i++)
        if ((topic?.ids.contains(i) ?? true) && matches(i)) i,
    ];
    return [
      searchField(),
      const SizedBox(height: 12),
      panel([
        ListTile(
          leading: const Icon(Icons.map_outlined),
          title: Text(t('Journey map', 'የጉዞ ካርታ')),
          subtitle: Text(
            [0, 6, 2, 4].map((v) => placeTitles[v][language]).join(' · '),
          ),
          onTap: map,
          trailing: const Icon(Icons.chevron_right),
        ),
      ]),
      heading(l('Character & life lessons', 'الأخلاق والدروس', 'ባሕርይና ትምህርቶች')),
      Wrap(
        spacing: 7,
        children: [
          for (final v in virtues)
            FilterChip(
              label: Text(topicName(v)),
              selected: topic == v,
              onSelected: (on) {
                topic = on ? v : null;
                redraw();
              },
            ),
        ],
      ),
      if (topic == null && match.isNotEmpty) ...[
        heading(l('Meet the companions', 'تعرّف على الصحابة', 'ሶሐቦችን ይወቁ')),
        for (final (person, bio) in match)
          panel([
            ExpansionTile(
              key: PageStorageKey('seerah-profile-${person.name}'),
              title: Text(topicName(person)),
              leading: const Icon(Icons.person_outline),
              onExpansionChanged: (on) {
                if (on) mark(today, 2);
              },
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: Directionality(
                    textDirection: language == 1
                        ? TextDirection.rtl
                        : TextDirection.ltr,
                    child: Text(
                      language == 0
                          ? bio
                          : companionTranslations[person.name]?[language - 1] ??
                                bio,
                      style: const TextStyle(height: 1.6, fontSize: 16),
                    ),
                  ),
                ),
                for (final i in person.ids)
                  if (i < n) chapterRow(i),
              ],
            ),
          ]),
      ],
      if (topic != null || query.isNotEmpty) ...[
        heading(
          topic == null ? l('Chapters', 'الفصول', 'ምዕራፎች') : topicName(topic!),
        ),
        if (ids.isEmpty && match.isEmpty) noResults,
        panel([
          for (final i in ids)
            chapterRow(
              i,
              action: () {
                mark(today, 2);
                open(i);
              },
            ),
        ]),
      ],
    ];
  }

  List<Widget> library() {
    final saved = list('saved'), highlight = list('highlights');
    return [
      SeerahLandscape(
        caption: sections[3],
        title: l('Your reading notebook', 'دفتر القراءة', 'የንባብ ማስታወሻ'),
      ),
      const SizedBox(height: 14),
      panel([
        ListTile(
          title: Text(l('Chapter notes', 'ملاحظات الفصول', 'የምዕራፍ ማስታወሻዎች')),
          leading: const Icon(Icons.edit_note),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => notes(null),
        ),
      ]),
      if (serial.stars.isNotEmpty)
        ListTile(
          leading: const Icon(Icons.bookmarks),
          title: Text(episodeLabel),
          trailing: Text(serial.stars.length.toString()),
          onTap: () => episodeIndex(savedOnly: true),
        ),
      heading(t('Bookmarks & highlights', 'ዕልባቶችና ምልክቶች')),
      if (saved.isEmpty && highlight.isEmpty)
        Text(
          l(
            'Bookmark a chapter or tap a paragraph to keep it here.',
            'احفظ فصلاً أو اضغط على فقرة لإبرازها هنا.',
            'ምዕራፍ ያስቀምጡ ወይም አንቀጹን ይጫኑ።',
          ),
        ),
      for (int i = 0; i < n; i++)
        if (saved.contains('$i') || highlight.any((h) => h.startsWith('$i:')))
          panel([
            chapterRow(i),
            for (final h in highlight.where((h) => h.startsWith('$i:')))
              excerpt(i, h),
          ]),
    ];
  }

  Widget excerpt(int i, String h) {
    final key = int.tryParse(h.split(':').last) ?? -1;
    if (key < 0 || key >= 600) return const SizedBox.shrink();
    final code = key ~/ 100 % 3;
    final modeId = key < 300 ? (code == 0 ? 1 : 0) : (code == 0 ? 0 : 1);
    final texts = paragraphs(i, lang: code, mode: modeId);
    if (key % 100 >= texts.length) return const SizedBox.shrink();
    return ListTile(
      title: Directionality(
        textDirection: code == 1 ? TextDirection.rtl : TextDirection.ltr,
        child: Text(
          texts[key % 100],
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      trailing: IconButton(
        tooltip: l('Remove highlight', 'إلغاء التظليل', 'ምልክቱን ያስወግዱ'),
        icon: const Icon(Icons.highlight_remove),
        onPressed: () => toggle('highlights', h),
      ),
      onTap: () {
        choice(code);
        mode(modeId);
        prefs.setString('seerah.position', '${passageId(i)}|${key % 100}|0');
        open(i, resume: true);
      },
    );
  }

  List<Widget> stats(BuildContext ctx) {
    final due = progress.due(n);
    final goal = (prefs.getInt('reading.sessions') ?? 1).clamp(1, 7);
    final plans =
        [
          for (int i = 0; i < n; i++)
            if (progress.review(i) != null && !due.contains(i)) i,
        ]..sort(
          (a, b) => progress.review(a)!.due.compareTo(progress.review(b)!.due),
        );
    return [
      SeerahLandscape(
        caption: sections[4],
        title:
            '${progress.week} / $goal · ${l("study days", "أيام دراسة", "የጥናት ቀናት")}',
        evening: true,
      ),
      heading(t('Weekly Seerah goal', 'የሲራ ሳምንታዊ ግብ')),
      Text(
        l(
          'Choose how many days to study in a rolling week.',
          'اختر عدد أيام الدراسة في كل سبعة أيام.',
          'በሰባት ቀናት ስንት ቀን ማጥናት ይፈልጋሉ?',
        ),
      ),
      Wrap(
        spacing: 6,
        children: [
          for (int i = 1; i <= 7; i++)
            ChoiceChip(
              label: Text('$i'),
              selected: goal == i,
              onSelected: (_) async {
                await prefs.setInt('reading.sessions', i);
                redraw();
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      panel([
        for (final (key, total, label) in [
          ('read', n, t('chapters read', 'የተነበቡ ምዕራፎች')),
          ('lessons', n * 2, t('Source studies', 'የምንጭ ጥናት')),
          (
            'quiz',
            n,
            l('Questions answered correctly', 'إجابات صحيحة', 'ትክክለኛ መልሶች'),
          ),
        ])
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${list(key).length} / $total · $label'),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (list(key).length / total).clamp(0, 1),
                ),
              ],
            ),
          ),
      ]),
      heading(l('Review schedule', 'جدول المراجعة', 'የክለሳ መርሐ ግብር')),
      Text(
        l(
          'Intervals after recall · 1, 3, 7, 14, 30 days. A missed question returns tomorrow.',
          'فترات المراجعة ١، ٣، ٧، ١٤، ٣٠ يومًا. يعود السؤال الصعب غدًا.',
          'ከ1፣ 3፣ 7፣ 14 እና 30 ቀናት በኋላ ይከልሱ። ያልተመለሰ ጥያቄ ነገ ይመለሳል።',
        ),
      ),
      const SizedBox(height: 12),
      if (due.isEmpty && plans.isEmpty)
        Text(
          l(
            'Finish a chapter to start reviewing.',
            'أتم فصلاً لتبدأ المراجعة.',
            'ክለሳ ለመጀመር ምዕራፍ ይጨርሱ።',
          ),
        ),
      panel([
        for (final i in [...due, ...plans])
          chapterRow(
            i,
            detail: due.contains(i)
                ? l('Ready to review', 'حان وقت المراجعة', 'ለክለሳ ዝግጁ')
                : MaterialLocalizations.of(
                    ctx,
                  ).formatMediumDate(progress.review(i)!.due),
            action: () => open(i, tab: 2, reviewOnly: true),
          ),
      ]),
      OutlinedButton.icon(
        onPressed: group,
        icon: const Icon(Icons.groups_outlined),
        label: Text(l('Study together', 'دراسة جماعية', 'በጋራ እንማር')),
      ),
    ];
  }
}
