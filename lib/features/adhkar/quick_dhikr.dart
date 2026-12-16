import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_language.dart';
import '../../services/notification_service.dart';
import 'perpetual.dart';
import 'dhikr_meanings.dart';
import 'dhikr_audio.dart';

String dhikrLabel(BuildContext context, String en, String am, String ar) {
  final language = AppStrings.of(context).language;
  return switch (language) {
    AppLanguage.arabic => ar,
    AppLanguage.amharic => am,
    _ => language.localize(en),
  };
}

class QuickDhikr {
  static const channel = NotificationService.dhikrChannel;
  static final total = ValueNotifier<int?>(null);
  static final changes = ValueNotifier<int>(0);

  static Future<void> connect(BuildContext context) async {
    Future<void> open(dynamic event) async {
      if (event is! Map || !context.mounted) return;
      final p = await SharedPreferences.getInstance();
      final phrase = PerpetualDhikr.read(
        p,
      ).phrases.where((v) => v.id == event['id']).firstOrNull;
      if (!context.mounted || phrase == null) return;
      await show(
        context,
        phrase,
        token: event['token'],
        later: event['later'] == true,
      );
    }

    channel.setMethodCallHandler((call) async {
      if (call.method == 'count') total.value = call.arguments as int;
      if (call.method == 'open') unawaited(open(call.arguments));
    });
    try {
      await open(await channel.invokeMethod('launch'));
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  static Future<void> show(
    BuildContext context,
    Remembrance phrase, {
    int token = 0,
    bool later = false,
  }) => showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _Counter(phrase, token, later),
  );
}

class _Counter extends StatefulWidget {
  final Remembrance phrase;
  final int token;
  final bool later;
  const _Counter(this.phrase, this.token, this.later);
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int taps = 0;
  bool busy = false, haptic = true;
  String? error;
  String t(String en, String am, String ar) => dhikrLabel(context, en, am, ar);

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) {
        setState(() => haptic = p.getBool('dhikr_vibration_enabled') ?? true);
      }
    });
  }

  Future<void> submit([int? minutes]) async {
    if (minutes != null && busy) return;
    final args = {
      'token': widget.token,
      'id': widget.phrase.id,
      'minutes': ?minutes,
    };
    try {
      if (minutes != null) {
        setState(() => busy = true);
        if (await QuickDhikr.channel.invokeMethod<bool>('snooze', args) !=
            true) {
          throw StateError('Expired');
        }
        QuickDhikr.changes.value++;
        if (mounted) Navigator.pop(context);
      } else {
        final n = await QuickDhikr.channel.invokeMethod<int>('add', args);
        if (n == null) throw StateError('Count');
        QuickDhikr.total.value = n;
        if (haptic) HapticFeedback.selectionClick();
        if (mounted) {
          setState(() {
            taps++;
            error = null;
          });
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = t(
            'Could not save. Check the current reminder and try again.',
            'ማስቀመጥ አልተቻለም።',
            'تعذّر الحفظ. تحقق من التذكير وحاول مجددًا.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.phrase;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.later
                  ? t('Remind me later', 'ቆይቶ አስታውሰኝ', 'ذكّرني لاحقًا')
                  : t('Quick Tasbih', 'ፈጣን ተስቢሕ', 'تسبيح سريع'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Text(
              p.arabic,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'NotoNaskhArabic',
                fontSize: 30,
                height: 1.7,
                color: theme.colorScheme.primary,
              ),
            ),
            if (widget.later) ...[
              const SizedBox(height: 12),
              for (final n in [10, 30, 60])
                ListTile(
                  leading: const Icon(Icons.snooze),
                  title: Text('$n ${t("minutes", "ደቂቃ", "دقيقة")}'),
                  onTap: busy ? null : () => submit(n),
                ),
              Text(
                t(
                  'If it is quiet time, this phrase returns at the next allowed time.',
                  'የጸጥታ ሰዓት ሲያልቅ ይመለሳል።',
                  'يؤجَّل التذكير إلى أول وقت مسموح بعد الهدوء.',
                ),
              ),
            ] else ...[
              if (p.latin.isNotEmpty)
                Text(p.latin, textAlign: TextAlign.center),
              if (p.latin.isNotEmpty)
                Text(
                  dhikrMeaning(p.id, AppStrings.of(context).language.code),
                  textAlign: TextAlign.center,
                ),
              if (p.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    p.note,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamilyFallback: const ['Amiri'],
                    ),
                  ),
                ),
              if (dhikrTracks.containsKey(p.id)) DhikrAudio(p.id),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(174, 174),
                  shape: const CircleBorder(),
                ),
                onPressed: () => submit(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      child: Text(
                        '$taps',
                        style: TextStyle(
                          fontSize: 44,
                          color: theme.colorScheme.onPrimary,
                        ),
                      ),
                    ),
                    Text(t('Recited +1', 'አነበብኩ +1', 'ذكرت +١')),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              IconButton(
                isSelected: haptic,
                tooltip: t('Vibration', 'ንዝረት', 'الاهتزاز'),
                icon: Icon(haptic ? Icons.vibration : Icons.mobile_off),
                onPressed: () => setState(() => haptic = !haptic),
              ),
            ],
            if (error != null)
              Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(t('Close', 'ዝጋ', 'إغلاق')),
            ),
          ],
        ),
      ),
    );
  }
}

class DhikrStatus extends StatefulWidget {
  final PerpetualDhikr settings;
  final SharedPreferences prefs;
  final Future<void> Function(PerpetualDhikr) save;
  const DhikrStatus({
    super.key,
    required this.settings,
    required this.prefs,
    required this.save,
  });
  @override
  State<DhikrStatus> createState() => _DhikrStatusState();
}

class _DhikrStatusState extends State<DhikrStatus> with WidgetsBindingObserver {
  Map? status;
  Timer? timer;
  String t(String en, String am, String ar) => dhikrLabel(context, en, am, ar);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    QuickDhikr.changes.addListener(refresh);
    refresh();
  }

  @override
  void didUpdateWidget(DhikrStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    QuickDhikr.changes.removeListener(refresh);
    timer?.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    Map? result;
    try {
      final raw = await QuickDhikr.channel.invokeMethod('status');
      if (raw is Map) result = raw;
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
    if (!mounted) return;
    setState(() => status = result);
    timer?.cancel();
    final now = DateTime.now().millisecondsSinceEpoch;
    final at = result?['at'] as int? ?? 0;
    final pause = widget.settings.pauseUntil;
    final next = pause > now ? pause : at;
    if (next > 0) {
      timer = Timer(
        Duration(milliseconds: next > now ? next - now + 500 : 30000),
        refresh,
      );
    }
  }

  Future<void> pause() async {
    final s = widget.settings;
    final now = DateTime.now();
    if (s.pauseUntil > now.millisecondsSinceEpoch) {
      await widget.save(s.copyWith(pauseUntil: 0));
      return;
    }
    final maghrib = nextDhikrMaghrib(widget.prefs, now);
    final target = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.timer_outlined),
              title: Text(t('One hour', 'አንድ ሰዓት', 'ساعة واحدة')),
              onTap: () =>
                  Navigator.pop(ctx, now.add(const Duration(hours: 1))),
            ),
            ListTile(
              enabled: maghrib != null,
              leading: const Icon(Icons.wb_twilight),
              title: Text(t('Until Maghrib', 'እስከ መግሪብ', 'حتى المغرب')),
              subtitle: Text(
                maghrib == null
                    ? t(
                        'Set a prayer location first',
                        'ከተማ ይምረጡ',
                        'اختر موقع الصلاة أولًا',
                      )
                    : when(maghrib.toLocal()),
              ),
              onTap: () => Navigator.pop(ctx, maghrib),
            ),
            ListTile(
              leading: const Icon(Icons.today_outlined),
              title: Text(t('Until tomorrow', 'እስከ ነገ', 'حتى الغد')),
              onTap: () => Navigator.pop(
                ctx,
                DateTime(now.year, now.month, now.day + 1),
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && target != null) {
      await widget.save(s.copyWith(pauseUntil: target.millisecondsSinceEpoch));
    }
  }

  String when(DateTime at) {
    final time = TimeOfDay.fromDateTime(at).format(context);
    if (DateUtils.isSameDay(at, DateTime.now())) return time;
    return '${MaterialLocalizations.of(context).formatShortDate(at)} · $time';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final paused = s.pauseUntil > DateTime.now().millisecondsSinceEpoch;
    final at = status?['at'] as int? ?? 0;
    final phrase = s.pool.where((v) => v.id == status?['id']).firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (paused)
              Text(
                '${t("Paused until", "ቆሟል እስከ", "متوقف حتى")} ${when(DateTime.fromMillisecondsSinceEpoch(s.pauseUntil))}',
              ),
            if (at > DateTime.now().millisecondsSinceEpoch &&
                phrase != null) ...[
              Text(
                '${status?["snoozed"] == true ? t("Snoozed", "ዘግይቷል", "مؤجل") : t("Next reminder", "ቀጣይ ማሳሰቢያ", "التذكير التالي")} · ${when(DateTime.fromMillisecondsSinceEpoch(at))}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                phrase.arabic,
                style: const TextStyle(
                  fontFamily: 'NotoNaskhArabic',
                  fontSize: 21,
                ),
              ),
            ] else if (status != null)
              Text(
                at == 0
                    ? t(
                        'Check Android notification access.',
                        'የማሳወቂያ ፈቃድ ያረጋግጡ።',
                        'تحقق من إذن الإشعارات.',
                      )
                    : t(
                        'Waiting for Android delivery',
                        'ማሳወቂያ ይጠብቁ',
                        'بانتظار وصول الإشعار',
                      ),
              ),
            TextButton.icon(
              onPressed: pause,
              icon: Icon(paused ? Icons.play_arrow : Icons.pause),
              label: Text(
                paused
                    ? t('Resume', 'ቀጥል', 'استئناف')
                    : t('Pause reminders', 'ለጊዜው አቁም', 'إيقاف مؤقت'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
