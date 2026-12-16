import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../screens/azkar_screen.dart';
import '../../services/app_language.dart';
import '../../services/notification_service.dart';
import '../../services/prayer_schedule.dart';
import 'perpetual.dart';
import 'quick_dhikr.dart';
import 'dhikr_meanings.dart';
import 'dhikr_week.dart';

String _label(BuildContext context, String en, String am, String ar) =>
    AppStrings.of(context).language == AppLanguage.arabic
    ? ar
    : words(context, en, am);

TimeOfDay _time(int minute) =>
    TimeOfDay(hour: minute ~/ 60, minute: minute % 60);

String _frequency(BuildContext context, int minutes) {
  final hours = minutes % 60 == 0;
  final unit = hours
      ? _label(context, 'hr', 'ሰዓት', 'س')
      : _label(context, 'min', 'ደቂቃ', 'د');
  return '${hours ? minutes ~/ 60 : minutes} $unit';
}

/// One Android-owned tally across cold starts, foreground actions and midnight.
class ReminderTally extends StatefulWidget {
  const ReminderTally({super.key});
  @override
  State<ReminderTally> createState() => _ReminderTallyState();
}

class _ReminderTallyState extends State<ReminderTally>
    with WidgetsBindingObserver {
  static final count = QuickDhikr.total;
  Timer? rollover;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  Future<void> refresh() async {
    rollover?.cancel();
    final now = DateTime.now();
    rollover = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      refresh,
    );
    try {
      count.value = await NotificationService.dhikrChannel.invokeMethod<int>(
        'today',
      );
    } on MissingPluginException {
      count.value = null;
    } on PlatformException {
      count.value = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    rollover?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: count,
    builder: (context, value, _) => value == null
        ? const SizedBox.shrink()
        : Text(
            '${_label(context, "Recited today from reminders", "ዛሬ ከማሳሰቢያ የተነበበ", "أذكار اليوم من التذكيرات")} · $value',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
  );
}

class DhikrReminders extends StatefulWidget {
  const DhikrReminders(this.prefs, {super.key, this.detail = false});
  final SharedPreferences prefs;
  final bool detail;

  @override
  State<DhikrReminders> createState() => _DhikrRemindersState();
}

class _DhikrRemindersState extends State<DhikrReminders> {
  bool busy = false;
  int preview = 0;
  PerpetualDhikr get settings => PerpetualDhikr.read(widget.prefs);
  String t(String en, String am, String ar) => _label(context, en, am, ar);
  String get title => t('Perpetual Dhikr', 'ቀጣይ ዚክር', 'الذكر المستمر');

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> save(PerpetualDhikr next) async {
    if (busy) return;
    if (next.pool.isEmpty) {
      message(
        t(
          'Keep at least one phrase selected.',
          'ቢያንስ አንድ ዚክር ይምረጡ።',
          'اختر ذكرًا واحدًا على الأقل.',
        ),
      );
      return;
    }
    if (next.start == next.end) {
      message(
        t(
          'Choose different start and end times.',
          'የተለያዩ ሰዓቶችን ይምረጡ።',
          'اختر وقتين مختلفين للبداية والنهاية.',
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await NotificationService.instance.changeDhikr(next);
      preview %= next.pool.length;
    } catch (_) {
      if (mounted) {
        message(
          t(
            'Couldn’t update Dhikr. Check notification access and device storage, then try again.',
            'ማሳወቂያ ፈቃድና የማከማቻ ቦታ ያረጋግጡ።',
            'تحقق من إذن الإشعارات ومساحة التخزين ثم أعد المحاولة.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> edit({required bool minutes, String? editId}) async {
    final s = settings;
    final initial = minutes ? '${s.interval}' : s.library[editId] ?? '';
    var value = initial;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          final number = int.tryParse(value) ?? 0;
          final valid = minutes
              ? number >= PerpetualDhikr.minMinutes &&
                    number <= PerpetualDhikr.maxMinutes
              : value.isNotEmpty &&
                    value.runes.length <= 120 &&
                    !s.phrases.any((p) => p.id != editId && p.arabic == value);
          return AlertDialog(
            scrollable: true,
            title: Text(
              minutes
                  ? t(
                      'Minutes between reminders',
                      'በማሳሰቢያዎች መካከል ደቂቃዎች',
                      'الدقائق بين التذكيرات',
                    )
                  : t('Personal Dhikr', 'የግል ዚክር', 'ذكر شخصي'),
            ),
            content: TextFormField(
              initialValue: initial,
              autofocus: true,
              maxLength: minutes ? 4 : 120,
              maxLines: minutes ? 1 : 3,
              keyboardType: minutes ? TextInputType.number : TextInputType.text,
              inputFormatters: minutes
                  ? [FilteringTextInputFormatter.digitsOnly]
                  : [FilteringTextInputFormatter.singleLineFormatter],
              decoration: InputDecoration(
                helperText: minutes
                    ? '15 – 1440'
                    : t(
                        'Saved on this device',
                        'በዚህ ስልክ ይቀመጣል',
                        'محفوظ على هذا الجهاز',
                      ),
              ),
              onChanged: (v) => update(() => value = v.trim()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppStrings.of(context).cancel()),
              ),
              FilledButton(
                onPressed: valid ? () => Navigator.pop(ctx, value) : null,
                child: Text(t('Save', 'አስቀምጥ', 'حفظ')),
              ),
            ],
          );
        },
      ),
    );
    if (!mounted || result == null) return;
    await save(
      minutes
          ? s.copyWith(interval: int.parse(result))
          : s.putPhrase(result, editId: editId),
    );
  }

  Future<void> pick(bool start) async {
    final s = settings;
    final time = await showTimePicker(
      context: context,
      initialTime: _time(start ? s.start : s.end),
    );
    if (!mounted || time == null) return;
    final minute = time.hour * 60 + time.minute;
    await save(start ? s.copyWith(start: minute) : s.copyWith(end: minute));
  }

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final from = _time(s.start).format(context),
        to = _time(s.end).format(context);
    final master = SwitchListTile(
      title: Text(
        widget.detail
            ? t('Send reminders', 'ማሳሰቢያ ላክ', 'إرسال التذكيرات')
            : title,
        style: theme.textTheme.titleMedium,
      ),
      subtitle: Text(
        widget.detail
            ? t(
                'Keep your tongue moist with Dhikr',
                'ምላስዎን በዚክር ያርጥቡ',
                'ليكن لسانك رطبًا بذكر الله',
              )
            : '${_frequency(context, s.interval)} · $from – $to',
      ),
      value: s.enabled,
      onChanged: busy ? null : (v) => save(s.copyWith(enabled: v)),
    );
    if (!widget.detail) {
      return Card(
        child: Column(
          children: [
            master,
            if (widget.prefs.containsKey(PerpetualDhikr.key))
              const ReminderTally(),
            ListTile(
              leading: Icon(Icons.tune_rounded, color: colors.primary),
              title: Text(
                t(
                  'Phrases, timing & delivery',
                  'ዚክር፣ ሰዓትና ማሳወቂያ',
                  'الأذكار والتوقيت والتنبيه',
                ),
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: busy
                  ? null
                  : () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              DhikrReminders(widget.prefs, detail: true),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
            ),
          ],
        ),
      );
    }
    final pool = s.pool;
    final example = pool[preview % pool.length];
    final location = selectedPlace(widget.prefs) != null;
    final salawat = s.ids.contains('salawat');
    final all = s.ids.containsAll(PerpetualDhikr.all);
    Widget section(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        text,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    Widget timeButton(bool start) => OutlinedButton.icon(
      onPressed: () => pick(start),
      icon: Icon(start ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined),
      label: Text(
        '${start ? t("Start", "መጀመሪያ", "من") : t("End", "መጨረሻ", "إلى")}  ${start ? from : to}',
      ),
    );
    Widget chip(String id, String name) => FilterChip(
      selected: s.ids.contains(id),
      label: Text(name),
      onSelected: (v) {
        final ids = {...s.ids};
        if (v) {
          ids.add(id);
        } else {
          ids.remove(id);
        }
        if (v) {
          preview = s.copyWith(ids: ids).pool.indexWhere((p) => p.id == id);
        }
        save(s.copyWith(ids: ids));
      },
    );
    final labels = {
      DhikrMode.gentle: t('Gentle beginning', 'ቀላል ጅማሬ', 'بداية هادئة'),
      DhikrMode.daily: t('Daily consistency', 'ዕለታዊ ልምምድ', 'مواظبة يومية'),
      DhikrMode.frequent: t('Frequent remembrance', 'ተደጋጋሚ ዚክር', 'ذكر متكرر'),
      DhikrMode.friday: t(
        'Friday Salawat',
        'የጁምዓ ሰለዋት',
        'الصلاة على النبي يوم الجمعة',
      ),
      DhikrMode.personal: t('Personal', 'የግል', 'شخصي'),
    };
    const presets = [30, 60, 120, 180];
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                Card(
                  child: Column(
                    children: [
                      master,
                      SwitchListTile(
                        secondary: const Icon(Icons.volume_up_outlined),
                        title: Text(
                          t(
                            'Recite each Dhikr',
                            'እያንዳንዱን ዚክር በድምፅ አሰማ',
                            'تشغيل صوت الذكر',
                          ),
                        ),
                        subtitle: Text(
                          t(
                            'Play the matching recording with a banner or lock-screen notification. Personal phrases have no recording.',
                            'ስልኩ ተቆልፎም ዚክሩን በማሳወቂያ ያሳዩና ቅጂውን ያጫውቱ። የግል ዚክሮች ቅጂ የላቸውም።',
                            'إظهار تنبيه وتشغيل تسجيل الذكر نفسه حتى عند قفل الشاشة. الأذكار الشخصية بلا تسجيل.',
                          ),
                        ),
                        value: s.recite,
                        onChanged: busy
                            ? null
                            : (v) => save(s.copyWith(recite: v)),
                      ),
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: colors.primaryContainer.withValues(alpha: .55),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.notifications_none_rounded,
                                  color: colors.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t(
                                      'Notification preview',
                                      'የማሳወቂያ ቅድመ ዕይታ',
                                      'معاينة الإشعار',
                                    ),
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                                if (pool.length > 1)
                                  IconButton(
                                    tooltip: t(
                                      'Next phrase',
                                      'ቀጣይ ዚክር',
                                      'الذكر التالي',
                                    ),
                                    icon: const Icon(
                                      Icons.arrow_forward_rounded,
                                    ),
                                    onPressed: () => setState(
                                      () =>
                                          preview = (preview + 1) % pool.length,
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              example.arabic,
                              textAlign: TextAlign.center,
                              textDirection: example.id.startsWith('personal')
                                  ? null
                                  : TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'NotoNaskhArabic',
                                fontSize: 25,
                                height: 1.65,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                            if (example.latin.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                example.latin,
                                textAlign: TextAlign.center,
                                textDirection: TextDirection.ltr,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                dhikrMeaning(
                                  example.id,
                                  AppStrings.of(context).language.code,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                example.note,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontFamilyFallback: const [
                                    'NotoNaskhArabic',
                                    'Amiri',
                                  ],
                                ),
                                textDirection: TextDirection.ltr,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: ReminderTally(),
                      ),
                      Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          TextButton.icon(
                            onPressed: () => QuickDhikr.show(context, example),
                            icon: const Icon(Icons.touch_app_outlined),
                            label: Text(
                              t('Quick Tasbih', 'ፈጣን ተስቢሕ', 'تسبيح سريع'),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              setState(() => busy = true);
                              try {
                                await NotificationService.instance.testDhikr(
                                  s,
                                  example.id,
                                );
                                if (mounted) {
                                  message(
                                    t(
                                      'Test notification sent',
                                      'የሙከራ ማሳወቂያ ተልኳል',
                                      'تم إرسال إشعار تجريبي',
                                    ),
                                  );
                                }
                              } catch (_) {
                                if (mounted) {
                                  message(
                                    t(
                                      'Check notification access in Android settings.',
                                      'የማሳወቂያ ፈቃድ ያረጋግጡ።',
                                      'تحقق من إذن الإشعارات.',
                                    ),
                                  );
                                }
                              } finally {
                                if (mounted) setState(() => busy = false);
                              }
                            },
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                            ),
                            label: Text(
                              t(
                                'Test notification',
                                'የሙከራ ማሳወቂያ',
                                'تجربة الإشعار',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (s.enabled)
                  DhikrStatus(settings: s, prefs: widget.prefs, save: save),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.auto_awesome_outlined),
                    title: Text(labels[s.mode]!),
                    subtitle: Text(
                      t('Choose a Dhikr mode', 'የዚክር ዘዴ ምረጥ', 'اختر نمط الذكر'),
                    ),
                    trailing: const Icon(Icons.expand_more),
                    onTap: () async {
                      final choice = await showModalBottomSheet<DhikrMode>(
                        context: context,
                        showDragHandle: true,
                        builder: (ctx) => SafeArea(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final mode in DhikrMode.values)
                                  ListTile(
                                    title: Text(labels[mode]!),
                                    selected: mode == s.mode,
                                    subtitle: Text(switch (mode) {
                                      DhikrMode.personal => t(
                                        'Choose your own interval',
                                        'የግል ጊዜ ይምረጡ',
                                        'حدد المدة',
                                      ),
                                      DhikrMode.friday when !location => t(
                                        'Set a prayer location first',
                                        'ከተማ ይምረጡ',
                                        'حدد موقع الصلاة أولاً',
                                      ),
                                      DhikrMode.friday => t(
                                        'Adds Salawat at the current interval',
                                        'ሰለዋት ጨምር',
                                        'زيادة الصلاة على النبي دون تغيير المدة',
                                      ),
                                      _ => _frequency(
                                        context,
                                        s.preset(mode).interval,
                                      ),
                                    }),
                                    enabled:
                                        mode != DhikrMode.friday || location,
                                    onTap: () => Navigator.pop(ctx, mode),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                      if (!mounted || choice == null) return;
                      if (choice == DhikrMode.personal) {
                        await edit(minutes: true);
                      } else {
                        await save(s.preset(choice));
                      }
                    },
                  ),
                ),
                section(t('How often', 'ድግግሞሽ', 'التكرار')),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final n in presets)
                      ChoiceChip(
                        label: Text(_frequency(context, n)),
                        selected: s.interval == n,
                        onSelected: (_) => save(s.copyWith(interval: n)),
                      ),
                    ChoiceChip(
                      label: Text(
                        presets.contains(s.interval)
                            ? t('Custom', 'ሌላ', 'مخصص')
                            : _frequency(context, s.interval),
                      ),
                      selected: !presets.contains(s.interval),
                      onSelected: (_) => edit(minutes: true),
                    ),
                  ],
                ),
                section(t('Active hours', 'የማሳሰቢያ ሰዓት', 'ساعات التذكير')),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [timeButton(true), timeButton(false)],
                ),
                const SizedBox(height: 6),
                Text(
                  s.start > s.end
                      ? t(
                          'Ends the next day. Quiet outside this window.',
                          'በማግስቱ ያበቃል።',
                          'تنتهي في اليوم التالي. لا تنبيهات خارج هذه الفترة.',
                        )
                      : t(
                          'Quiet outside these hours. Uses your phone’s clock.',
                          'ከ$from እስከ $to በስልኩ ሰዓት።',
                          'تبدأ التذكيرات عند $from وتتوقف عند $to بتوقيت الهاتف.',
                        ),
                  style: theme.textTheme.bodySmall,
                ),
                Card(
                  child: SwitchListTile(
                    title: Text(
                      t(
                        'Quiet around prayers',
                        'በሰላት ጊዜ ዝምታ',
                        'الهدوء وقت الصلاة',
                      ),
                    ),
                    subtitle: Text(
                      location
                          ? t(
                              'From 5 minutes before each prayer until 15 minutes after.',
                              'ከሰላት 5 ደቂቃ በፊት እስከ 15 ደቂቃ በኋላ።',
                              'من ٥ دقائق قبل كل صلاة حتى ١٥ دقيقة بعدها.',
                            )
                          : t(
                              'Choose a prayer location in Quick setup.',
                              'በቅንብር ከተማ ይምረጡ።',
                              'اختر موقع الصلاة في الإعداد السريع.',
                            ),
                    ),
                    value: s.prayerQuiet,
                    onChanged: location || s.prayerQuiet
                        ? (v) => save(s.copyWith(prayerQuiet: v))
                        : null,
                  ),
                ),
                section(
                  t(
                    'Phrases in rotation',
                    'በየተራ የሚታዩ አዝካር',
                    'الأذكار المتناوبة',
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    FilterChip(
                      selected: all,
                      label: Text(
                        t(
                          'Rotate all authentic phrases',
                          'ሁሉንም ዚክሮች በየተራ',
                          'تدوير جميع الأذكار المأثورة',
                        ),
                      ),
                      onSelected: (_) => save(
                        s.copyWith(
                          ids: all
                              ? {
                                  if (s.ids.any(s.library.containsKey))
                                    ...s.ids.where(s.library.containsKey)
                                  else
                                    pool.first.id,
                                }
                              : {...s.ids, ...PerpetualDhikr.all},
                        ),
                      ),
                    ),
                    for (final p in everydayPhrases)
                      chip(
                        p.id,
                        p.id == 'thanks'
                            ? 'SubhanAllahi wa bihamdihi'
                            : p.title,
                      ),
                    for (final item in s.library.entries)
                      chip(item.key, item.value),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(t('Personal Dhikr', 'የግል ዚክር', 'ذكر شخصي')),
                      onPressed: () => edit(minutes: false),
                    ),
                    if (s.favorites.isNotEmpty)
                      TextButton.icon(
                        icon: const Icon(Icons.star_rounded),
                        label: Text(
                          t('Rotate favorites', 'ተወዳጆች', 'تدوير المفضلة'),
                        ),
                        onPressed: () => save(s.copyWith(ids: s.favorites)),
                      ),
                  ],
                ),
                Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.star_border_rounded),
                    title: Text(
                      t(
                        'Library & favorites',
                        'ቤተ መጻሕፍትና ተወዳጆች',
                        'المكتبة والمفضلة',
                      ),
                    ),
                    children: [
                      for (final p in s.phrases)
                        ListTile(
                          leading: IconButton(
                            tooltip: t('Favorite', 'ተወዳጅ', 'مفضلة'),
                            icon: Icon(
                              s.favorites.contains(p.id)
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                            ),
                            onPressed: () => save(
                              s.copyWith(
                                favorites: s.favorites.contains(p.id)
                                    ? ({...s.favorites}..remove(p.id))
                                    : {...s.favorites, p.id},
                              ),
                            ),
                          ),
                          title: Text(
                            p.arabic,
                            style: const TextStyle(
                              fontFamily: 'NotoNaskhArabic',
                              fontSize: 19,
                            ),
                          ),
                          onTap: () => QuickDhikr.show(context, p),
                          trailing: s.library.containsKey(p.id)
                              ? PopupMenuButton<String>(
                                  itemBuilder: (_) => [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text(t('Edit', 'አርትዕ', 'تعديل')),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text(t('Remove', 'አስወግድ', 'حذف')),
                                    ),
                                  ],
                                  onSelected: (action) async {
                                    if (action == 'edit') {
                                      await edit(minutes: false, editId: p.id);
                                      return;
                                    }
                                    final remove = await showDialog<bool>(
                                      context: context,
                                      builder: (ctx) => AlertDialog(
                                        title: Text(
                                          t(
                                            'Remove personal phrase?',
                                            'የግል ዚክር ይወገድ?',
                                            'حذف الذكر الشخصي؟',
                                          ),
                                        ),
                                        content: Text(p.arabic),
                                        actions: [
                                          TextButton(
                                            onPressed: () => Navigator.pop(ctx),
                                            child: Text(
                                              AppStrings.of(context).cancel(),
                                            ),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: Text(
                                              t('Remove', 'አስወግድ', 'حذف'),
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                    if (mounted && remove == true) {
                                      await save(s.removePhrase(p.id));
                                    }
                                  },
                                )
                              : const Icon(Icons.volume_up_outlined),
                        ),
                    ],
                  ),
                ),
                Card(
                  child: SwitchListTile(
                    value: s.friday,
                    title: Text(
                      t(
                        'More Salawat on Friday',
                        'ጁምዓ ተጨማሪ ሰለዋት',
                        'الإكثار من الصلاة على النبي يوم الجمعة',
                      ),
                    ),
                    subtitle: Text(
                      !salawat
                          ? t(
                              'Select Salawat first.',
                              'መጀመሪያ ሰለዋት ይምረጡ።',
                              'اختر الصلاة على النبي أولًا.',
                            )
                          : !location
                          ? t(
                              'Choose a prayer location in Quick setup.',
                              'በቅንብር ከተማ ይምረጡ።',
                              'اختر موقع الصلاة في الإعداد السريع.',
                            )
                          : t(
                              'From Thursday Maghrib to Friday Maghrib, at the same interval. · Abu Dawud 1047',
                              'ከሐሙስ መግሪብ እስከ ጁምዓ መግሪብ። · አቡ ዳውድ 1047',
                              'من مغرب الخميس إلى مغرب الجمعة دون تغيير التكرار. · أبو داود ١٠٤٧',
                            ),
                    ),
                    onChanged: !s.friday && (!location || !salawat)
                        ? null
                        : (v) => save(s.copyWith(friday: v)),
                  ),
                ),
                section(t('Delivery', 'ማሳወቂያ', 'طريقة التنبيه')),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: Text(
                          t(
                            'Reading focus',
                            'በንባብ ላይ ትኩረት',
                            'التركيز أثناء القراءة',
                          ),
                        ),
                        subtitle: Text(
                          t(
                            'Skip alerts while reading Quran or Adhkar in Baraka.',
                            'ቁርአን ወይም አዝካር ሲያነቡ ማሳወቂያ ይቁም።',
                            'تخطَّ الإشعارات أثناء قراءة القرآن أو الأذكار في بركة.',
                          ),
                        ),
                        value: s.focus,
                        onChanged: (v) => save(s.copyWith(focus: v)),
                      ),
                      SwitchListTile(
                        title: Text(
                          t(
                            'Hide personal Dhikr on lock screen',
                            'የግል ዚክርን ደብቅ',
                            'إخفاء الأذكار الشخصية على شاشة القفل',
                          ),
                        ),
                        value: s.hidePersonal,
                        onChanged: (v) => save(s.copyWith(hidePersonal: v)),
                      ),
                      SwitchListTile(
                        title: Text(
                          t(
                            'Show personal Dhikr on widget',
                            'የግል ዚክር በመግብሩ ላይ አሳይ',
                            'عرض الأذكار الشخصية في الأداة',
                          ),
                        ),
                        subtitle: Text(
                          t(
                            'Add Baraka · Quick Dhikr from your Android home screen.',
                            'በመነሻ ገጽዎ ላይ Baraka · Quick Dhikr ይጨምሩ።',
                            'أضف Baraka · Quick Dhikr من الشاشة الرئيسية.',
                          ),
                        ),
                        value: s.widgetPersonal,
                        onChanged: (v) => save(s.copyWith(widgetPersonal: v)),
                      ),
                    ],
                  ),
                ),
                Card(
                  child: RadioGroup<DhikrDelivery>(
                    groupValue: s.delivery,
                    onChanged: (v) => save(s.copyWith(delivery: v)),
                    child: Column(
                      children: [
                        for (final style in DhikrDelivery.values)
                          RadioListTile(
                            value: style,
                            title: Text(switch (style) {
                              DhikrDelivery.banner => t(
                                'Pop-up banner',
                                'ብቅ የሚል ማሳወቂያ',
                                'تنبيه منبثق',
                              ),
                              DhikrDelivery.vibration => t(
                                'Gentle vibration',
                                'ቀላል ንዝረት',
                                'اهتزاز خفيف',
                              ),
                              DhikrDelivery.silent => t(
                                'Silent lock-screen card',
                                'ጸጥ ያለ ማሳወቂያ',
                                'بطاقة صامتة على شاشة القفل',
                              ),
                            }),
                          ),
                      ],
                    ),
                  ),
                ),
                Text(
                  t(
                    'Android may delay reminders or hide lock-screen content. Tap Recited +1 on a reminder to count it once.',
                    'ማሳወቂያ ሊዘገይ ይችላል። ለመቁጠር አነበብኩ +1 ይጫኑ።',
                    'قد يؤخر أندرويد الإشعارات أو يخفي محتواها. اضغط ذكرت +١ لاحتساب الذكر مرة واحدة.',
                  ),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DhikrWeek(s),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
