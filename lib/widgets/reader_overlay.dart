import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum Paper {
  original(Colors.white, Colors.black),
  cream(Color(0xfffffdf7), Color(0xff211e19)),
  sepia(Color(0xfff8ebce), Color(0xff321e10)),
  night(Color(0xff172321), Color(0xfff3eada)),
  black(Colors.black, Color(0xffeeeeee));

  const Paper(this.background, this.ink);
  final Color background, ink;
  static Paper automatic(BuildContext context) {
    final theme = Theme.of(context);
    return theme.brightness == Brightness.light
        ? cream
        : theme.scaffoldBackgroundColor == Colors.black
        ? black
        : night;
  }

  SystemUiOverlayStyle get system {
    final dark = background.computeLuminance() < 0.4;
    return (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
        .copyWith(
          statusBarColor: background,
          systemNavigationBarColor: background,
          systemNavigationBarDividerColor: background,
          systemNavigationBarIconBrightness: dark
              ? Brightness.light
              : Brightness.dark,
          systemNavigationBarContrastEnforced: false,
          systemStatusBarContrastEnforced: false,
        );
  }

  Widget tint(Widget child) {
    if (this == original) return child;
    final low = [ink.r, ink.g, ink.b],
        high = [background.r, background.g, background.b];
    return ColorFiltered(
      colorFilter: ColorFilter.matrix([
        for (int i = 0; i < 3; i++) ...[
          for (int j = 0; j < 3; j++) i == j ? high[i] - low[i] : 0.0,
          0,
          255 * low[i],
        ],
        0,
        0,
        0,
        1,
        0,
      ]),
      child: child,
    );
  }
}

/// The canvas keeps its constraints through every chrome transition.
class ReaderOverlay extends StatefulWidget {
  const ReaderOverlay({
    super.key,
    required this.paper,
    required this.top,
    required this.bottom,
    required this.canvas,
    required this.actions,
    this.active = true,
  });
  final Paper paper;
  final Widget top, bottom;
  final bool active;
  final FutureOr<void> Function(String) actions;
  final Widget Function(String? selected, ValueChanged<String> hold) canvas;
  @override
  State<ReaderOverlay> createState() => _ReaderOverlayState();
}

class _ReaderOverlayState extends State<ReaderOverlay>
    with WidgetsBindingObserver {
  bool visible = true, current = false, foreground = true;
  Timer? timer;
  String? selected;
  final pointers = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.isCurrentOf(context) ?? true;
    if (next != current) {
      current = next;
      restart();
    }
  }

  @override
  void didUpdateWidget(ReaderOverlay old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      visible = true;
      restart();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (foreground && mounted) setState(() => visible = true);
    restart();
  }

  void restart() {
    timer?.cancel();
    if (widget.active &&
        visible &&
        foreground &&
        current &&
        pointers.isEmpty &&
        selected == null) {
      timer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) setState(() => visible = false);
      });
    }
  }

  void up(PointerEvent event) {
    pointers.remove(event.pointer);
    restart();
  }

  Future<void> hold(String ref) async {
    if (selected != null) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => selected = ref);
    timer?.cancel();
    try {
      await widget.actions(ref);
    } finally {
      if (mounted) {
        setState(() => selected = null);
        restart();
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Widget bar(bool top, Widget child) {
    const duration = Duration(milliseconds: 220);
    return Positioned(
      left: 0,
      right: 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      child: IgnorePointer(
        ignoring: !visible,
        child: ExcludeSemantics(
          excluding: !visible,
          child: AnimatedSlide(
            duration: duration,
            curve: Curves.easeOutCubic,
            offset: visible ? Offset.zero : Offset(0, top ? -1 : 1),
            child: AnimatedOpacity(
              duration: duration,
              opacity: visible ? 1 : 0,
              child: Material(
                color: widget.paper.background,
                child: SafeArea(top: top, bottom: !top, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: widget.paper.system,
    child: Listener(
      onPointerDown: (e) {
        pointers.add(e.pointer);
        timer?.cancel();
      },
      onPointerUp: up,
      onPointerCancel: up,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() => visible = !visible);
              restart();
            },
            child: SafeArea(child: widget.canvas(selected, hold)),
          ),
          bar(true, widget.top),
          bar(false, widget.bottom),
        ],
      ),
    ),
  );
}
