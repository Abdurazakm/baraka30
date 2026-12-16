part of 'seerah.dart';

extension _SeerahTools on _SeerahState {
  Future<void> sheet(
    List<Widget> Function(BuildContext, StateSetter) build,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              20 + MediaQuery.viewInsetsOf(ctx).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: build(ctx, refresh),
            ),
          ),
        ),
      ),
    );
  }

  String afterPrayer(int k) => [
    l('After Fajr', 'بعد الفجر', 'ከፈጅር በኋላ'),
    l('After Dhuhr', 'بعد الظهر', 'ከዙህር በኋላ'),
    l('After Asr', 'بعد العصر', 'ከዐስር በኋላ'),
    l('After Maghrib', 'بعد المغرب', 'ከመግሪብ በኋላ'),
    l('After Isha', 'بعد العشاء', 'ከዒሻ በኋላ'),
  ][k];
  Future<void> reminders() async {
    final enabled = (prefs.getStringList('seerah.alerts') ?? []).toSet();
    int delay = prefs.getInt('seerah.delay') ?? 15;
    bool busy = false;
    String? error;
    await sheet(
      (ctx, refresh) => [
        heading(
          l('Prayer-time reminders', 'تذكير بعد الصلاة', 'ከሶላት በኋላ ማሳሰቢያ'),
        ),
        Text(
          l(
            'Optional reminders use your prayer city. Open Barak weekly to refresh the next seven days.',
            'تذكيرات اختيارية حسب مدينتك. افتح التطبيق أسبوعيًا لتحديث المواعيد.',
            'አማራጭ ማሳሰቢያዎች የሶላት ከተማዎን ይጠቀማሉ። በየሳምንቱ መተግበሪያውን ይክፈቱ።',
          ),
        ),
        for (final (k, key) in prayerKeys.indexed)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: enabled.contains(key),
            title: Text(afterPrayer(k)),
            onChanged: busy
                ? null
                : (v) => refresh(() {
                    if (v) {
                      enabled.add(key);
                    } else {
                      enabled.remove(key);
                    }
                  }),
          ),
        Wrap(
          spacing: 6,
          children: [
            for (final v in [5, 15, 30, 60])
              ChoiceChip(
                label: Text('$v ${l("min", "د", "ደቂቃ")}'),
                selected: delay == v,
                onSelected: busy ? null : (_) => refresh(() => delay = v),
              ),
          ],
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(ctx).colorScheme.error),
          ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: busy
              ? null
              : () async {
                  refresh(() {
                    busy = true;
                    error = null;
                  });
                  try {
                    await NotificationService.instance.setSeerahAlerts(
                      enabled,
                      delay,
                    );
                    if (ctx.mounted) Navigator.pop(ctx);
                  } catch (e) {
                    if (ctx.mounted) {
                      refresh(() {
                        busy = false;
                        error = e is StateError && e.message == 'Choose a city'
                            ? l(
                                'Choose a city in Prayer first.',
                                'حدّد مدينتك في الصلاة أولاً.',
                                'መጀመሪያ የሶላት ከተማዎን ይምረጡ።',
                              )
                            : l(
                                'Could not save. Check notification permission.',
                                'تعذر الحفظ. تحقق من إذن الإشعارات.',
                                'ማስቀመጥ አልተቻለም። የማሳወቂያ ፈቃድን ያረጋግጡ።',
                              );
                      });
                    }
                  }
                },
          child: Text(l('Save reminders', 'حفظ التذكيرات', 'ማሳሰቢያዎችን ያስቀምጡ')),
        ),
      ],
    );
  }

  Future<void> notes(int? id) async {
    stop();
    final saved = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            JournalGate(child: _Notebook(prefs, chapterTitle, n, id, l)),
      ),
    );
    if (saved != null && mounted) await mark(saved, 3);
  }

  Future<void> group() async {
    final id = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            JournalGate(child: _StudyGroup(prefs, chapterTitle, n, l)),
      ),
    );
    if (id != null && mounted) open(id);
  }
}

typedef _Label = String Function(String, String, String);

class _Notebook extends StatefulWidget {
  const _Notebook(this.prefs, this.title, this.count, this.id, this.l);
  final SharedPreferences prefs;
  final String Function(int) title;
  final int count;
  final int? id;
  final _Label l;
  @override
  State<_Notebook> createState() => _NotebookState();
}

class _NotebookState extends State<_Notebook> {
  String note(int i) => widget.prefs.getString('seerah.note.$i') ?? '';
  late int? current = widget.id;
  late final text = TextEditingController(
    text: current == null ? '' : note(current!),
  );
  String query = '';
  bool busy = false;
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void edit(int i) {
    text.text = note(i);
    setState(() => current = i);
  }

  Future<void> save({bool delete = false}) async {
    final id = current!, body = text.text.trim(), l = widget.l;
    if (delete) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l('Delete this note?', 'حذف الملاحظة؟', 'ይህ ማስታወሻ ይጥፋ?')),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l('Delete', 'حذف', 'አጥፋ')),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() => busy = true);
    try {
      final ok = delete
          ? await widget.prefs.remove('seerah.note.$id')
          : await widget.prefs.setString('seerah.note.$id', body);
      if (!ok) throw StateError('Save failed');
      if (mounted) Navigator.pop(context, delete ? null : id);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l('Could not save the note', 'تعذر الحفظ', 'ማስቀመጥ አልተቻለም'),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = current, l = widget.l;
    final matches =
        [
          for (int i = 0; i < widget.count; i++)
            if (searchForm(
              '${widget.title(i)} ${note(i)}',
            ).contains(searchForm(query)))
              i,
        ]..sort(
          (a, b) => note(a).isEmpty == note(b).isEmpty
              ? a.compareTo(b)
              : note(a).isEmpty
              ? 1
              : -1,
        );
    return Scaffold(
      appBar: AppBar(
        title: Text(l('Chapter notes', 'ملاحظات الفصول', 'የምዕራፍ ማስታወሻዎች')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (id == null) ...[
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: l(
                    'Search your notes',
                    'ابحث في ملاحظاتك',
                    'ማስታወሻ ይፈልጉ',
                  ),
                ),
                onChanged: (v) => setState(() => query = v),
              ),
              for (final i in matches)
                ListTile(
                  onTap: () => edit(i),
                  leading: Icon(
                    note(i).isEmpty
                        ? Icons.note_add_outlined
                        : Icons.sticky_note_2_outlined,
                  ),
                  title: Text(widget.title(i)),
                  subtitle: note(i).isEmpty
                      ? null
                      : Text(
                          note(i),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
            ] else ...[
              Text(
                widget.title(id),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 14),
              Text(
                l(
                  reflectionPrompts[id],
                  'ما الذي ستطبقه من هذا الفصل؟',
                  'ከዚህ ምዕራፍ ምን ተግባራዊ ያደርጋሉ?',
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: text,
                minLines: 7,
                maxLines: 16,
                maxLength: 8000,
                decoration: InputDecoration(
                  hintText: l('My reflection', 'تأملي', 'የእኔ ሐሳብ'),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy || text.text.trim().isEmpty
                    ? null
                    : () => save(),
                child: Text(l('Save note', 'احفظ الملاحظة', 'ማስታወሻ አስቀምጥ')),
              ),
              if (note(id).isNotEmpty)
                TextButton(
                  onPressed: busy ? null : () => save(delete: true),
                  child: Text(l('Delete note', 'حذف الملاحظة', 'ማስታወሻ አጥፋ')),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StudyGroup extends StatefulWidget {
  const _StudyGroup(this.prefs, this.title, this.count, this.l);
  final SharedPreferences prefs;
  final String Function(int) title;
  final int count;
  final _Label l;
  @override
  State<_StudyGroup> createState() => _StudyGroupState();
}

class _StudyGroupState extends State<_StudyGroup> {
  late final original = widget.prefs.getStringList('seerah.group');
  late List<String> group = original ?? [];
  late int first = group.isEmpty ? 0 : int.parse(group.first);
  late int last = group.isEmpty
      ? math.min(widget.count - 1, 6)
      : int.parse(group[1]);
  late bool editing = group.isEmpty;
  late String names = group.skip(2).map((e) => e.split('|').first).join(', ');
  List<String> get people => names
      .split(RegExp('[,،፣]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  bool get valid =>
      people.isNotEmpty &&
      people.length <= 12 &&
      people.toSet().length == people.length &&
      people.every((s) => s.length <= 40 && !s.contains('|')) &&
      first <= last;
  Future<void> persist(List<String> rows) async {
    await widget.prefs.setStringList('seerah.group', rows);
    if (mounted) {
      setState(() {
        group = rows;
        editing = false;
      });
    }
  }

  int get start => int.parse(group[0]);
  int get end => int.parse(group[1]);
  Future<void> configure() => persist([
    '$first',
    '$last',
    for (final name in people)
      group.skip(2).where((row) => row.split('|').first == name).firstOrNull ??
          '$name|${"0" * 36}',
  ]);
  int done(String row) => row
      .split('|')
      .last
      .substring(start, end + 1)
      .split('')
      .where((s) => s == '1')
      .length;
  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    return Scaffold(
      appBar: AppBar(
        title: Text(l('Study together', 'دراسة جماعية', 'በጋራ እንማር')),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (editing) ...[
              Text(
                l(
                  'A shared plan on this device. Each person reads the same chapters. Use 1–12 different nicknames separated by commas.',
                  'خطة على هذا الجهاز. يقرأ الجميع الفصول نفسها. أدخل من اسم إلى ١٢ اسمًا مستعارًا تفصلها فواصل.',
                  'በዚህ መሣሪያ ሁሉም ተመሳሳይ ምዕራፎችን ያነባሉ። ከ1 እስከ 12 ቅጽል ስሞች በኮማ ለይተው ይጻፉ።',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                initialValue: names,
                decoration: InputDecoration(
                  labelText: l('Nicknames', 'الأسماء المستعارة', 'ቅጽል ስሞች'),
                ),
                onChanged: (v) => setState(() => names = v),
              ),
              for (final beginning in [true, false])
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: beginning ? first : last,
                    decoration: InputDecoration(
                      labelText: beginning
                          ? l('From', 'من', 'ከ')
                          : l('Through', 'إلى', 'እስከ'),
                    ),
                    items: [
                      for (int i = 0; i < widget.count; i++)
                        DropdownMenuItem(
                          value: i,
                          child: Text(
                            '${i + 1} · ${widget.title(i)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() {
                      if (beginning) {
                        first = v!;
                      } else {
                        last = v!;
                      }
                    }),
                  ),
                ),
              if (group.isNotEmpty)
                Text(
                  l(
                    'Removing or renaming someone clears their group marks.',
                    'تغيير الاسم أو حذفه يزيل تقدمه الجماعي.',
                    'ስም መቀየር ወይም ማጥፋት የቡድኑን ምልክቶች ያስወግዳል።',
                  ),
                ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: valid ? configure : null,
                child: Text(l('Save plan', 'حفظ الخطة', 'ዕቅድ አስቀምጥ')),
              ),
            ] else ...[
              SeerahLandscape(
                caption: l(
                  'Family & friends',
                  'العائلة والأصدقاء',
                  'ቤተሰብና ጓደኞች',
                ),
                title: '${start + 1} – ${end + 1} · ${widget.title(start)}',
              ),
              const SizedBox(height: 14),
              for (int j = 2; j < group.length; j++)
                Card(
                  child: ExpansionTile(
                    key: PageStorageKey(group[j].split('|').first),
                    title: Text(group[j].split('|').first),
                    subtitle: Text('${done(group[j])} / ${end - start + 1}'),
                    children: [
                      for (int i = start; i <= end; i++)
                        ListTile(
                          title: Text(widget.title(i)),
                          onTap: () => Navigator.pop(context, i),
                          leading: Checkbox(
                            value: group[j].split('|').last[i] == '1',
                            onChanged: (v) {
                              final row = group[j],
                                  index = row.indexOf('|') + 1 + i;
                              persist(
                                [...group]
                                  ..[j] = row.replaceRange(
                                    index,
                                    index + 1,
                                    v == true ? '1' : '0',
                                  ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              OutlinedButton.icon(
                onPressed: () => setState(() => editing = true),
                icon: const Icon(Icons.edit_outlined),
                label: Text(l('Edit plan', 'تعديل الخطة', 'ዕቅድ አስተካክል')),
              ),
              TextButton.icon(
                icon: const Icon(Icons.share_outlined),
                label: Text(
                  l(
                    'Share chapter list',
                    'مشاركة قائمة الفصول',
                    'የምዕራፍ ዝርዝር አጋራ',
                  ),
                ),
                onPressed: () => shareText(
                  context,
                  [
                    'Barak · Seerah',
                    for (int i = start; i <= end; i++)
                      '${i + 1}. ${widget.title(i)}',
                  ].join('\n'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
