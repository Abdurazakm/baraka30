import 'package:baraka30/services/interface_text.dart';
import '../features/khatmah/dwell.dart';
import '../features/khatmah/store.dart';
import 'dart:async';
import '../widgets/reader_overlay.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import '../features/adhkar/reader_focus.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../widgets/madani_page.dart';
import 'azkar_screen.dart';

class FocusReader extends StatefulWidget {
  final int initial;
  final int? initialId;
  final int? suppressedId;

  /// Off while a citation is open, so looking around never counts pages.
  final bool credit;
  final SharedPreferences? preferences;
  final Set<String> highlights;
  final FutureOr<void> Function(String) select;
  final ValueChanged<int> changed;
  const FocusReader({
    super.key,
    required this.initial,
    this.initialId,
    this.suppressedId,
    this.credit = true,
    this.preferences,
    required this.highlights,
    required this.select,
    required this.changed,
  });
  @override
  State<FocusReader> createState() => _FocusReaderState();
}

class _FocusReaderState extends State<FocusReader>
    with ReaderFocus<FocusReader> {
  static const platform = MethodChannel('baraka30/reader');
  bool awake = false, volume = false;
  late bool spread = widget.preferences?.getBool('reader.spread') ?? false;
  late String paper = widget.preferences?.getString('reader.paper') ?? 'auto';
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  late int page = widget.initial;
  late final store = widget.preferences == null
      ? null
      : KhatmahStore(widget.preferences!);
  late int offset = widget.initialId == null
      ? store?.plan.offset ?? 0
      : widget.initialId! - widget.initial;
  final dragging = ValueNotifier(false);
  final zoom = TransformationController();
  bool get paired =>
      spread && MediaQuery.orientationOf(context) == Orientation.landscape;
  int get first => paired ? page - (page - 1) % 2 : page;
  @override
  void initState() {
    super.initState();
    if (android) {
      platform.setMethodCallHandler((call) async {
        if (mounted &&
            volume &&
            call.method == 'turn' &&
            ModalRoute.of(context)?.isCurrent == true) {
          turn(call.arguments as int);
        }
      });
    }
  }

  @override
  void dispose() {
    if (android) {
      platform.setMethodCallHandler(null);
      if (awake || volume) {
        configure(false, false);
      }
    }
    dragging.dispose();
    zoom.dispose();
    super.dispose();
  }

  Future<void> configure(bool keep, bool keys) async {
    try {
      await platform.invokeMethod<void>('configure', {
        'awake': keep,
        'volume': keys,
      });
      if (mounted) {
        setState(() {
          awake = keep;
          volume = keys;
        });
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              words(context, 'Unavailable on this device', 'በዚህ ስልክ አይገኝም'),
            ),
          ),
        );
      }
    }
  }

  void turn(int direction) {
    final next = first + direction * (paired ? 2 : 1);
    if (next < 1 || next > 604) return;
    setState(() {
      page = next;
      offset = store?.plan.offset ?? 0;
      zoom.value = Matrix4.identity();
    });
    widget.changed(page);
  }

  void scale(double factor, Size size) {
    final old = zoom.value.getMaxScaleOnAxis();
    final level = (old * factor).clamp(1.0, 5.0);
    final center = size.center(Offset.zero);
    final focal = zoom.toScene(center);
    zoom.value = level == 1
        ? Matrix4.identity()
        : (Matrix4.identity()
            ..translateByDouble(
              center.dx - level * focal.dx,
              center.dy - level * focal.dy,
              0,
              1,
            )
            ..scaleByDouble(level, level, 1, 1));
  }

  Widget _spread(
    int firstPage,
    int stride,
    Paper tone,
    String? selected,
    ValueChanged<String> hold,
  ) => Row(
    textDirection: TextDirection.rtl,
    children: [
      for (int n = firstPage; n < firstPage + stride; n++)
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: paired && n != page
                ? () {
                    setState(() => page = n);
                    widget.changed(n);
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: tone.tint(
                MadaniPage(
                  key: ValueKey(n),
                  number: n,
                  onDecoded: store == null
                      ? null
                      : (image) => ValueListenableBuilder(
                          valueListenable: zoom,
                          child: image,
                          builder: (_, matrix, child) => ReadingDwell(
                            store: store!,
                            id: offset + n,
                            transform: zoom,
                            dragging: dragging,
                            active:
                                widget.credit &&
                                page == n &&
                                widget.suppressedId != offset + n &&
                                selected == null &&
                                (!paired ||
                                    matrix.getMaxScaleOnAxis() <= 1.001),
                            child: child!,
                          ),
                        ),
                  playing: selected,
                  options: hold,
                  highlights: widget.highlights,
                ),
              ),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    final start = first;
    final stride = paired ? 2 : 1;
    final styles = {
      'auto': t('Match theme', 'ከገጽታው ጋር'),
      'original': t('Original paper', 'የመጀመሪያው ገጽ'),
      'sepia': t('Warm paper', 'ሞቅ ያለ ቀለም'),
      'night': t('Night', 'ሌሊት'),
      'black': t('Black', 'ጥቁር'),
    };
    final tone =
        Paper.values.where((v) => v.name == paper).firstOrNull ??
        Paper.automatic(context);
    return Scaffold(
      backgroundColor: tone.background,
      body: LayoutBuilder(
        builder: (context, box) {
          final size = MediaQuery.paddingOf(context).deflateSize(box.biggest);
          return ReaderOverlay(
            paper: tone,
            actions: widget.select,
            canvas: (selected, hold) => InteractiveViewer(
              transformationController: zoom,
              maxScale: 5,
              onInteractionStart: (_) => dragging.value = true,
              onInteractionEnd: (details) {
                dragging.value = false;
                final velocity = details.velocity.pixelsPerSecond;
                if (zoom.value.getMaxScaleOnAxis() <= 1.001 &&
                    velocity.dx.abs() > 220 &&
                    velocity.dx.abs() > velocity.dy.abs()) {
                  turn(velocity.dx > 0 ? 1 : -1);
                }
              },
              // Preserve image elements when turning with a swipe, button
              // or volume key. Only the visible spread can receive input.
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final firstPage in [
                    start,
                    start - stride,
                    start + stride,
                  ])
                    if (firstPage >= 1 && firstPage + stride - 1 <= 604)
                      Offstage(
                        key: ValueKey(('spread', firstPage, stride)),
                        offstage: firstPage != start,
                        child: _spread(firstPage, stride, tone, selected, hold),
                      ),
                ],
              ),
            ),

            top: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton.filledTonal(
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
                if (paired && store != null)
                  Flexible(
                    child: Text(
                      t(
                        interfaceText(
                          context,
                          "Reading page {v0} · Tap the other page to switch",
                          [page],
                        ),
                        'ገጽ $page · ለመቀየር ሌላውን ገጽ ይንኩ',
                      ),
                      style: TextStyle(color: tone.ink),
                      textAlign: TextAlign.center,
                    ),
                  ),
                Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  shape: const CircleBorder(),
                  child: PopupMenuButton<String>(
                    tooltip: t('Reading options', 'የንባብ አማራጮች'),
                    onSelected: (v) {
                      if (v == 'spread') {
                        setState(() {
                          spread = !spread;
                          zoom.value = Matrix4.identity();
                        });
                      }
                      if (v == 'spread') {
                        widget.preferences?.setBool('reader.spread', spread);
                      }
                      if (styles.containsKey(v)) {
                        setState(() => paper = v);
                        widget.preferences?.setString('reader.paper', v);
                      }
                      if (v == 'awake') {
                        configure(!awake, volume);
                      }
                      if (v == 'volume') {
                        configure(awake, !volume);
                      }
                    },
                    itemBuilder: (_) => [
                      CheckedPopupMenuItem(
                        value: 'spread',
                        checked: spread,
                        child: Text(
                          t('Two pages in landscape', 'በአግድም ሁለት ገጾች'),
                        ),
                      ),
                      if (android)
                        CheckedPopupMenuItem(
                          value: 'awake',
                          checked: awake,
                          child: Text(t('Keep screen on', 'ማያ ገጹ እንዳይጠፋ')),
                        ),
                      if (android)
                        CheckedPopupMenuItem(
                          value: 'volume',
                          checked: volume,
                          child: Text(
                            t('Volume keys turn pages', 'በድምፅ ቁልፍ ገጽ ይቀይሩ'),
                          ),
                        ),
                      const PopupMenuDivider(),
                      for (final style in styles.entries)
                        CheckedPopupMenuItem(
                          value: style.key,
                          checked: paper == style.key,
                          child: Text(style.value),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            bottom: Align(
              alignment: Alignment.bottomCenter,
              child: Material(
                elevation: 2,
                color: Theme.of(context).colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(26),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      tooltip: t('Next page', 'ቀጣይ ገጽ'),
                      onPressed: start + (paired ? 2 : 1) > 604
                          ? null
                          : () => turn(1),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    IconButton(
                      tooltip: t('Zoom out', 'አሳንስ'),
                      onPressed: () => scale(1 / 1.5, size),
                      icon: const Icon(Icons.remove),
                    ),
                    TextButton(
                      onPressed: () => zoom.value = Matrix4.identity(),
                      child: Text(paired ? '$start–${start + 1}' : '$start'),
                    ),
                    IconButton(
                      tooltip: t('Zoom in', 'አጉላ'),
                      onPressed: () => scale(1.5, size),
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: t('Previous page', 'ቀዳሚ ገጽ'),
                      onPressed: start == 1 ? null : () => turn(-1),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
