import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/tasbih.dart';
import '../services/app_language.dart';
import '../widgets/prayer_beads.dart';
import 'azkar_screen.dart';
import 'tasbih_sets.dart';
import '../features/adhkar/reading_type.dart';
import '../features/adhkar/dhikr_reminders.dart';
import '../features/adhkar/perpetual.dart';
import '../features/streak/store.dart';
import '../features/streak/target.dart';

class DhikrScreen extends StatefulWidget {
  const DhikrScreen({super.key});
  @override
  State<DhikrScreen> createState() => _DhikrState();
}

class _DhikrState extends State<DhikrScreen>
    with WidgetsBindingObserver, RecoverableLoad {
  static const voice = MethodChannel('baraka30/practice_voice');
  SharedPreferences? prefs;
  BeadSet current = freeSet;
  BeadSet? personal;
  int taps = 0;
  bool haptic = true,
      speaking = false,
      slow = false,
      autoVoice = false,
      consent = false;
  int request = 0;
  String t(String en, String am) => words(context, en, am);
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get done => current.total > 0 && taps >= current.total;
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadSafely(load);
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    final data = p.getString('tasbih.list');
    if (data != null) {
      try {
        final items = (jsonDecode(data) as Map).cast<String, int>();
        if (items.isNotEmpty &&
            items.entries.every(
              (e) =>
                  e.value > 0 &&
                  e.value <= 9999 &&
                  tasbihPhrases.any((x) => x.id == e.key),
            )) {
          personal = BeadSet(
            'custom',
            'My practice',
            'የእኔ ልምምድ',
            Map.of(items),
            '',
          );
        }
      } on FormatException {
        personal = null;
      } on TypeError {
        personal = null;
      }
    }
    if (data != null && personal == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Your previous list contains unavailable phrases. Choose a new list to replace it.',
                'በቀድሞው ዝርዝር ውስጥ አንዳንድ ጽሑፎች አይገኙም። አዲስ ዝርዝር ይምረጡ።',
              ),
            ),
          ),
        );
      });
    }
    final id =
        p.getString('tasbih.set') ??
        (p.containsKey(freeSet.key) ? 'free' : 'after');
    haptic = p.getBool('dhikr_vibration_enabled') ?? true;
    slow = p.getBool('tasbih.slow') ?? false;
    prefs = p;
    setState(
      () => restore(
        [
          ...guidedSets,
          ?personal,
          freeSet,
        ].firstWhere((s) => s.id == id, orElse: () => freeSet),
      ),
    );
  }

  void restore(BeadSet s) {
    current = s;
    final value = prefs!.getInt(s.key) ?? 0;
    taps = value.clamp(0, s.total == 0 ? 0x7fffffff : s.total);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stopVoice();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted) setState(stopVoice);
  }

  void stopVoice() {
    request++;
    if (speaking) {
      unawaited(voice.invokeMethod<void>('stop').catchError((Object _) {}));
    }
    speaking = false;
  }

  Future<void> listen() async {
    if (speaking) {
      setState(stopVoice);
      return;
    }
    final phrase = current.position(taps)?.phrase;
    if (!android || phrase == null) return;
    if (!consent) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(t('Arabic device voice', 'የመሣሪያው የዐረብኛ ድምፅ')),
          content: Text(
            t(
              'Uses a synthetic Arabic voice installed on this phone. Pronunciation may be inaccurate. Check with a teacher. Listening never adds a count.',
              'የስልኩን ሰው ሠራሽ ድምፅ ይጠቀማል። አነባበቡ ሊሳሳት ይችላል። ከአስተማሪ ጋር ያረጋግጡ። ማዳመጥ ቁጥር አይጨምርም።',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'ሰርዝ')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Play voice', 'አጫውት')),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
      consent = true;
    }
    final token = ++request;
    setState(() => speaking = true);
    bool ok = false;
    try {
      ok =
          await voice
              .invokeMethod<bool>('speak', {
                'id': '${DateTime.now().microsecondsSinceEpoch}-$token',
                'text': phrase.arabic,
                'slow': slow,
              })
              .timeout(const Duration(seconds: 55)) ??
          false;
    } on PlatformException catch (_) {
      ok = false;
    } on MissingPluginException catch (_) {
      ok = false;
    } on TimeoutException catch (_) {
      ok = false;
    }
    if (!mounted || token != request) return;
    setState(() {
      if (!ok) {
        stopVoice();
        autoVoice = false;
      }
      speaking = false;
    });
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Voice unavailable. Install an offline Arabic voice in Android text-to-speech settings.',
              'በስልኩ የጽሑፍ ንባብ ቅንብር ውስጥ የዐረብኛ ድምፅ ይጫኑ።',
            ),
          ),
        ),
      );
    }
  }

  Future<void> choose() async {
    setState(stopVoice);
    final set = await Navigator.push<BeadSet>(
      context,
      MaterialPageRoute(
        builder: (_) => TasbihSets(
          active: current,
          personal: personal,
          readingType: AdhkarType(prefs!),
        ),
      ),
    );
    if (!mounted || set == null) return;
    if (set.id == 'custom') {
      personal = set;
      await prefs!.setString('tasbih.list', jsonEncode(set.targets));
    }
    if (!mounted) return;
    setState(() => restore(set));
    prefs!.setString('tasbih.set', set.id);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  late final target = StreakTarget(StreakStore(prefs!));

  void change(int value) {
    if (value < 0 ||
        prefs == null ||
        (current.total > 0 && value > current.total)) {
      return;
    }
    final old = current.position(taps)?.index;
    final next = current.position(value)?.index;
    final forward = value > taps;
    final stepBack = done && value == taps - 1;
    setState(() {
      taps = value;
      if (old != next || done || value == 0) stopVoice();
    });
    prefs!.setInt(current.key, taps);
    if (forward && done) target.reached(current.key);
    if (stepBack) target.steppedBack(current.key);
    if (value == 0) target.restarted(current.key);
    if (haptic && forward) {
      if (done) {
        HapticFeedback.heavyImpact();
      } else if (old != next) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.selectionClick();
      }
    }
    if (old != next || done) {
      if (scroll.hasClients) scroll.jumpTo(0);
      if (autoVoice && !done) listen();
    }
  }

  Future<void> reset() async {
    setState(stopVoice);
    final s = AppStrings.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.resetCounter()),
        content: Text(
          t('Only this set will restart.', 'ይህ ስብስብ ብቻ እንደገና ይጀምራል።'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel()),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.yes()),
          ),
        ],
      ),
    );
    if (mounted && ok == true) change(0);
  }

  Future<void> options(Phrase? phrase) async {
    final p = prefs!;
    final source = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (android && p.containsKey(PerpetualDhikr.key))
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: ReminderTally(),
                  ),
                SwitchListTile(
                  secondary: const Icon(Icons.vibration),
                  title: Text(t('Vibration', 'ንዝረት')),
                  value: haptic,
                  onChanged: (v) {
                    update(() => haptic = v);
                    p.setBool('dhikr_vibration_enabled', v);
                  },
                ),
                if (android && phrase != null) ...[
                  SwitchListTile(
                    secondary: const Icon(Icons.slow_motion_video),
                    title: Text(t('Slow voice', 'ቀስ ያለ ድምፅ')),
                    value: slow,
                    onChanged: (v) {
                      setState(stopVoice);
                      update(() => slow = v);
                      p.setBool('tasbih.slow', v);
                    },
                  ),
                  if (consent && current.targets.length > 1)
                    SwitchListTile(
                      secondary: const Icon(Icons.record_voice_over_outlined),
                      title: Text(
                        t('Read each new phrase aloud', 'አዲሱን ጽሑፍ በድምፅ አንብብ'),
                      ),
                      value: autoVoice,
                      onChanged: (v) => update(() => autoVoice = v),
                    ),
                ],
                if (phrase != null)
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(t('Source', 'ምንጭ')),
                    subtitle: Text(
                      '${referenceLabel(current.source.isEmpty ? phrase.source : current.source)} · ${t("Preview · review pending", "የሙከራ ስሪት · ግምገማ ይጠብቃል")}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(ctx, true),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted || source != true || phrase == null) return;
    setState(stopVoice);
    await showReferences(context, [
      if (current.source.isNotEmpty) current.source,
      phrase.source,
    ], phrase);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final p = prefs, step = current.position(taps), phrase = step?.phrase;
    final label = step == null || done
        ? '$taps'
        : '${step.count} / ${step.goal}';
    final colors = Theme.of(context).colorScheme;
    final accent = colors.brightness == Brightness.dark
        ? const Color(0xff80deca)
        : const Color(0xff0d685b);
    final complete = t('Set complete', 'ተጠናቋል');
    Widget actionLabel(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text));

    return Scaffold(
      appBar: AppBar(
        title: Text(s.tasbih()),
        actions: [
          if (android && phrase != null && !done)
            IconButton(
              key: const ValueKey('listen'),
              tooltip: speaking ? t('Stop', 'አቁም') : t('Listen', 'አዳምጥ'),
              icon: Icon(
                speaking
                    ? Icons.stop_circle_outlined
                    : Icons.volume_up_outlined,
              ),
              onPressed: listen,
            ),
          IconButton(
            key: const ValueKey('tasbih-options'),
            tooltip: t('Counter settings', 'የቆጣሪ ቅንብሮች'),
            icon: const Icon(Icons.tune_rounded),
            onPressed: p == null ? null : () => options(phrase),
          ),
        ],
      ),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: _CounterLayout(
                selector: TextButton(
                  key: const ValueKey('choose-set'),
                  style: TextButton.styleFrom(
                    foregroundColor: accent,
                    backgroundColor: accent.withValues(alpha: .09),
                    padding: const EdgeInsetsDirectional.only(
                      start: 20,
                      end: 14,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: choose,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          t(current.en, current.am),
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.expand_more_rounded, size: 22),
                    ],
                  ),
                ),
                reading: step == null || done
                    ? null
                    : _PhraseView(
                        phrase: step.phrase,
                        type: AdhkarType(p),
                        controller: scroll,
                        index: step.index,
                        length: current.targets.length,
                        accent: accent,
                      ),
                counter: PrayerBeads(
                  key: ValueKey((current.key, phrase?.id)),
                  taps: done ? taps : step?.count ?? taps,
                  goal: done ? current.total : step?.goal,
                  label: done
                      ? '$complete. $label'
                      : t(
                          interfaceText(context, "Count one. {v0}", [label]),
                          'አንድ ጨምር። $label',
                        ),
                  hint: done ? complete : t('Tap to count', 'ለመቁጠር ይጫኑ'),
                  count: done ? null : () => change(taps + 1),
                ),
                controls: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(foregroundColor: accent),
                        onPressed: taps > 0 ? () => change(taps - 1) : null,
                        icon: const Icon(Icons.undo_rounded),
                        label: actionLabel(t('Undo', 'መልስ')),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Flexible(
                      child: done
                          ? FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: accent,
                                foregroundColor: colors.surface,
                              ),
                              onPressed: reset,
                              icon: const Icon(Icons.refresh_rounded),
                              label: actionLabel(t('Start again', 'እንደገና ጀምር')),
                            )
                          : TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: colors.onSurfaceVariant,
                              ),
                              onPressed: taps > 0 ? reset : null,
                              icon: const Icon(Icons.restart_alt_rounded),
                              label: actionLabel(t('Reset', 'ዳግም ጀምር')),
                            ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PhraseView extends StatelessWidget {
  const _PhraseView({
    required this.phrase,
    required this.type,
    required this.controller,
    required this.index,
    required this.length,
    required this.accent,
  });
  final Phrase phrase;
  final AdhkarType type;
  final ScrollController controller;
  final int index, length;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final position = words(
      context,
      interfaceText(context, "Phrase {v0} of {v1}", [index + 1, length]),
      'ጽሑፍ ${index + 1} ከ$length',
    );
    return Scrollbar(
      controller: controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: controller,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                phrase.arabic,
                key: ValueKey(phrase.id),
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: type.arabic(
                  context,
                  fontSize: phrase.arabic.length < 32
                      ? type.size * 1.35
                      : type.size,
                ),
              ),
            ),
            Text(
              phrase.latin,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              style: type
                  .body(context, latin: true)
                  .copyWith(color: colors.onSurfaceVariant),
            ),
            if (length > 1) ...[
              const SizedBox(height: 18),
              if (length > 8)
                Text(position, style: Theme.of(context).textTheme.labelLarge)
              else
                Semantics(
                  label: position,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < length; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == index ? 22 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i <= index
                                ? accent
                                : accent.withValues(alpha: .2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Keep the touch target in one place as phrases change. On a short, wide
/// screen the reading gets its own column beside the dial.
class _CounterLayout extends StatelessWidget {
  const _CounterLayout({
    required this.selector,
    required this.reading,
    required this.counter,
    required this.controls,
  });

  final Widget selector, counter, controls;
  final Widget? reading;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 520 && box.maxWidth > box.maxHeight;
        final gap = (box.maxHeight * .035).clamp(6.0, 28.0);
        final picker = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: selector,
        );
        final actions = Padding(
          padding: EdgeInsets.only(bottom: gap),
          child: controls,
        );
        if (wide) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(height: gap),
                        picker,
                        if (reading != null)
                          Expanded(child: Center(child: reading)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 400),
                              child: counter,
                            ),
                          ),
                        ),
                        actions,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        final diameter = (box.maxWidth * .88).clamp(0.0, 380.0);
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: gap / 2),
                picker,
                if (reading != null)
                  Expanded(flex: 4, child: Center(child: reading)),
                SizedBox(height: reading == null ? gap * 2 : 10),
                Flexible(
                  flex: 6,
                  child: SizedBox(height: diameter, child: counter),
                ),
                SizedBox(height: gap * 1.4),
                actions,
              ],
            ),
          ),
        );
      },
    );
  }
}
