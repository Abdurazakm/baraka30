part of 'seerah.dart';

/// Episode 3n is a full story. Two shorter readings follow it. The reader,
/// notebook, evidence and review tabs share the same chapter identity.
extension _SerialReading on _SeerahState {
  SeerahSeries get serial => SeerahSeries(prefs, chapters: n);
  String tr(String en, String ar, String am) => studyLabel(context, en, ar, am);
  String get episodeLabel => tr('Episodes', 'الحلقات', 'ክፍሎች');
  String get todayPhrase => tr('Today', 'اليوم', 'ዛሬ');
  CompanionReading extraReading(int id) =>
      companionReadings[2 * (id ~/ 3) + id % 3 - 1];
  String episodeTitle(int id) =>
      id % 3 == 0 ? chapterTitle(id ~/ 3) : extraReading(id).titles[language];
  List<String> episodeText(int id) => id % 3 == 0
      ? paragraphs(id ~/ 3, mode: 1)
      : [extraReading(id).text[language]];
  String durationFor(int index, int total) {
    final end = math.min(serial.length, index + total);
    final time = storyMinutes([
      for (int k = index; k < end; k++) ...episodeText(k),
    ], language);
    return '≈ $time ${tr("min", "د", "ደቂቃ")}';
  }

  Future<void> startSeries(int id, {bool resume = false}) async {
    if (seriesBusy || id < 0 || id >= n * 3) return;
    final prior = reading;
    seriesBusy = true;
    try {
      await serial.move(id);
      if (!mounted || reading != prior) return;
      open(id ~/ 3, resume: resume, reviewOnly: true);
      episode = id;
      practice = null;
    } catch (_) {
      progressError();
    } finally {
      seriesBusy = false;
      redraw();
    }
  }

  void progressError() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              'Could not save. Please try again.',
              'تعذر الحفظ. أعد المحاولة.',
              'መቀመጥ አልቻለም። ደግመው ይሞክሩ።',
            ),
          ),
        ),
      );
    }
  }

  Future<void> advance(int id) async {
    if (seriesBusy || episode != id) return;
    final model = serial;
    final before = model.today.length;
    final end = id == model.length - 1;
    seriesBusy = true;
    redraw();
    try {
      unawaited(stop());
      await model.complete(id);
      if (!mounted || episode != id) return;
      if (end || (before < model.pace && model.today.length >= model.pace)) {
        final next = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            icon: const Icon(Icons.auto_stories_outlined),
            title: Text(
              end && model.finished.length == model.length
                  ? tr('Series complete', 'اكتملت السلسلة', 'ተከታታዩ ተጠናቋል')
                  : tr('A moment to reflect', 'لحظة للتأمل', 'ትንሽ ቆም እንበል'),
            ),
            content: Text(
              '$todayPhrase · ${model.today.length} / ${model.pace}\n\n${episodeReflection(id ~/ 3)}',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(tr('Save & close', 'احفظ وأغلق', 'አስቀምጥና ዝጋ')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(
                  end
                      ? episodeLabel
                      : tr('Keep reading', 'تابع القراءة', 'ማንበብ ይቀጥሉ'),
                ),
              ),
            ],
          ),
        );
        if (!mounted || episode != id) return;
        if (next != true) {
          open(null);
          return;
        }
        if (end) {
          seriesBusy = false;
          await episodeIndex();
          return;
        }
      }
      if (!mounted || episode != id) return;
      open((id + 1) ~/ 3, reviewOnly: true);
      episode = id + 1;
      practice = null;
    } catch (_) {
      progressError();
    } finally {
      seriesBusy = false;
      redraw();
    }
  }

  String episodeReflection(int i) =>
      language == 0 ? reflectionPrompts[i] : translatedPrompts[i][language - 1];

  Widget seriesEntry(BuildContext ctx) {
    final model = serial, id = model.current, count = model.today.length;
    final remaining = math.min(
      model.length - id,
      math.max(1, model.pace - count),
    );
    final colors = Theme.of(ctx).colorScheme;
    return Directionality(
      textDirection: language == 1 ? TextDirection.rtl : TextDirection.ltr,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: const EdgeInsets.symmetric(vertical: 10),
        color: colors.primaryContainer,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              key: const ValueKey('seerah.series.start'),
              onTap: () => startSeries(id, resume: true),
              leading: Icon(
                Icons.auto_stories,
                color: colors.onPrimaryContainer,
              ),
              title: Text(
                '${model.length} $episodeLabel · ${durationFor(id, remaining)}',
                style: TextStyle(
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${id + 1}. ${episodeTitle(id)}',
                style: TextStyle(color: colors.onPrimaryContainer),
              ),
              trailing: Icon(
                Icons.arrow_forward,
                color: colors.onPrimaryContainer,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(
                value: (count / model.pace).clamp(0.0, 1.0),
                backgroundColor: colors.surface,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: episodeIndex,
                    icon: const Icon(Icons.format_list_numbered),
                    label: Text('${model.finished.length} / ${model.length}'),
                  ),
                  TextButton.icon(
                    onPressed: pacePicker,
                    icon: const Icon(Icons.schedule),
                    label: Text('$todayPhrase · $count / ${model.pace}'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> pacePicker() async {
    final model = serial;
    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                heading(tr('Your daily reading', 'وردك اليومي', 'የዕለት ንባብ')),
                Text(
                  tr(
                    'Choose where to pause. Keep reading whenever you like.',
                    'اختر متى تستريح، وواصل متى شئت.',
                    'መቼ እንደሚያርፉ ይምረጡ። ሲፈልጉ ይቀጥሉ።',
                  ),
                ),
                for (final k in [1, 6, 9])
                  ListTile(
                    title: Text(
                      k == 1
                          ? tr('One episode', 'حلقة واحدة', 'አንድ ክፍል')
                          : '$k $episodeLabel',
                    ),
                    subtitle: Text(durationFor(model.current, k)),
                    trailing: Icon(
                      model.pace == k
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    onTap: () => Navigator.pop(ctx, k),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (selected != null && mounted) {
      await prefs.setInt(SeerahSeries.paceKey, selected);
      redraw();
    }
  }

  Future<void> episodeIndex({bool savedOnly = false}) async {
    unawaited(stop());
    if (!mounted) return;
    final model = serial, done = model.finished, favorites = model.stars;
    var filter = savedOnly ? 2 : 0, phrase = '';
    final selected = await showModalBottomSheet<int>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .9,
        child: StatefulBuilder(
          builder: (ctx, refresh) {
            final hits = [
              for (int i = 0; i < model.length; i++)
                if ((filter == 0 ||
                        filter == 1 && !done.contains(i) ||
                        filter == 2 && favorites.contains(i)) &&
                    (phrase.isEmpty ||
                        searchForm(
                          '${episodeTitle(i)} ${episodeText(i).join(" ")}',
                        ).contains(phrase)))
                  i,
            ];
            return Directionality(
              textDirection: language == 1
                  ? TextDirection.rtl
                  : TextDirection.ltr,
              child: ListView.builder(
                padding: EdgeInsets.fromLTRB(
                  18,
                  12,
                  18,
                  24 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                itemCount: 1 + hits.length,
                itemBuilder: (ctx, k) {
                  if (k == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$episodeLabel · ${done.length} / ${model.length}',
                                style: Theme.of(ctx).textTheme.titleLarge,
                              ),
                            ),
                            const CloseButton(),
                          ],
                        ),
                        TextField(
                          onChanged: (v) =>
                              refresh(() => phrase = searchForm(v.trim())),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: tr(
                              'Find an episode',
                              'ابحث عن حلقة',
                              'ክፍል ይፈልጉ',
                            ),
                          ),
                        ),
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final (j, label) in [
                              tr('All', 'الكل', 'ሁሉም'),
                              tr('Unread', 'لم تُقرأ', 'ያልተነበቡ'),
                              tr('Saved', 'محفوظ', 'የተቀመጡ'),
                            ].indexed)
                              ChoiceChip(
                                label: Text(label),
                                selected: j == filter,
                                onSelected: (_) => refresh(() => filter = j),
                              ),
                          ],
                        ),
                        if (hits.isEmpty)
                          Text(
                            tr(
                              'No episodes here yet',
                              'لا توجد حلقات هنا',
                              'ምንም ክፍል የለም',
                            ),
                          ),
                      ],
                    );
                  }
                  final id = hits[k - 1];
                  final era = seerahEras.firstWhere(
                    (e) => e.ids.contains(id ~/ 3),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (k == 1 || !era.ids.contains(hits[k - 2] ~/ 3))
                        heading(topicName(era)),
                      ListTile(
                        selected: id == model.current,
                        leading: Text('${id + 1}'),
                        title: Text(episodeTitle(id)),
                        subtitle: id % 3 == 0
                            ? null
                            : Text(chapterTitle(id ~/ 3)),
                        trailing: Icon(
                          done.contains(id)
                              ? Icons.check_circle
                              : favorites.contains(id)
                              ? Icons.bookmark
                              : Icons.chevron_right,
                        ),
                        onTap: () => Navigator.pop(ctx, id),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
    if (selected != null && mounted) await startSeries(selected);
  }

  Future<void> recordings(int id) async {
    unawaited(stop());
    if (!mounted || reading != id ~/ 3) return;
    final voice = await showModalBottomSheet<bool>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => SeerahRecording(
        episode: id,
        language: language,
        title: episodeTitle(id),
      ),
    );
    if (mounted && voice == true && reading == id ~/ 3) {
      await speak(id ~/ 3, voiceOnly: true);
    }
  }

  Widget episodeAudio(int id) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      TextButton.icon(
        onPressed: () => recordings(id),
        icon: const Icon(Icons.headphones),
        label: Text(tr('Listen', 'استمع', 'ያዳምጡ')),
      ),
      IconButton(
        tooltip: t('Stop', 'አቁም'),
        onPressed: stop,
        icon: const Icon(Icons.stop_circle_outlined),
      ),
    ],
  );
  Widget episodeReader(BuildContext ctx, int id) {
    final i = id ~/ 3, model = serial;
    final colors = Theme.of(ctx).colorScheme;
    final part = id % 3;
    final refs = episodeSources(id, book![i].sources);
    final next = id + 1 < model.length;
    final content = episodeText(id);
    return PassageView(
      key: ValueKey(('episode', id, language)),
      prefs: prefs,
      positionKey: 'seerah.seriesOffset',
      passage: '$id:$language',
      restore: restorePosition,
      focus: focus,
      padding: const EdgeInsets.fromLTRB(19, 12, 19, 32),
      before: [
        if (!focus) ...[
          SeerahLandscape(
            caption:
                '${topicName(seerahEras.firstWhere((e) => e.ids.contains(i)))} · ${durationFor(id, 1)}',
            title: episodeTitle(id),
            evening: part == 2,
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: episodeIndex,
                icon: const Icon(Icons.format_list_numbered),
                label: Text('$episodeLabel · ${id + 1}/${model.length}'),
              ),
              TextButton.icon(
                onPressed: pacePicker,
                icon: const Icon(Icons.wb_twilight),
                label: Text('${model.today.length}/${model.pace}'),
              ),
              episodeAudio(id),
            ],
          ),
          LinearProgressIndicator(value: model.finished.length / model.length),
          const SizedBox(height: 14),
          Text(
            part == 0
                ? status
                : '${tr("Reflection", "تأمل", "ማሰላሰያ")} · ${chapterTitle(i)}',
            style: Theme.of(
              ctx,
            ).textTheme.labelLarge?.copyWith(color: colors.primary),
          ),
        ] else
          Text(episodeTitle(id), style: Theme.of(ctx).textTheme.headlineSmall),
      ],
      paragraphs: [
        for (final p in content)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 3),
            child: SelectableText(p, style: readingStyle),
          ),
      ],
      after: [
        if (!focus) ...[
          ExpansionTile(
            key: PageStorageKey('seerah-evidence-$id'),
            tilePadding: EdgeInsets.zero,
            title: Text(tr('Study & sources', 'دراسة ومصادر', 'ጥናትና ምንጮች')),
            children: [
              ...references(refs),
              sourceNote(),
              TextButton.icon(
                onPressed: () => tab(2),
                icon: const Icon(Icons.lightbulb_outline),
                label: Text(reviewLabel),
              ),
            ],
          ),
          if (part == 2)
            TextButton.icon(
              onPressed: () => notes(i),
              icon: const Icon(Icons.edit_note),
              label: Text(episodeReflection(i)),
            ),
        ],
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const ValueKey('seerah.series.next'),
          onPressed: seriesBusy ? null : () => advance(id),
          icon: Icon(next ? Icons.arrow_forward : Icons.done),
          label: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              next
                  ? '${tr("Next", "التالي", "ቀጥሎ")} · ${episodeTitle(id + 1)}'
                  : tr('Finish', 'إنهاء', 'ጨርስ'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (id > 0)
              TextButton(
                onPressed: () => startSeries(id - 1),
                child: Text(tr('Previous', 'السابق', 'ቀዳሚ')),
              ),
            TextButton(
              onPressed: () => open(i),
              child: Text(tr('Chapter reader', 'قراءة الفصل', 'ምዕራፉን ያንብቡ')),
            ),
          ],
        ),
      ],
    );
  }
}
