import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/app_errors.dart';
import '../../widgets/recovery.dart';
import '../streak/records.dart' show StreakActivity;
import '../streak/store.dart';
import 'plan.dart';
import 'store.dart';

/// Mounted only after the page image has decoded. Cached neighbours and
/// partially visible pages never accrue time.
class ReadingDwell extends StatefulWidget {
  const ReadingDwell({
    super.key,
    required this.store,
    required this.id,
    required this.active,
    required this.child,
    this.controller,
    this.folio,
    this.transform,
    this.dragging,
  });
  final KhatmahStore store;
  final int id;
  final int? folio;
  final bool active;
  final PageController? controller;
  final TransformationController? transform;
  final ValueNotifier<bool>? dragging;
  final Widget child;

  @override
  State<ReadingDwell> createState() => _ReadingDwellState();
}

class _ReadingDwellState extends State<ReadingDwell>
    with WidgetsBindingObserver {
  Timer? timer, fade;
  bool current = false, check = false;
  VoidCallback? confirmPage;
  int? timingSeconds;
  int? timingPlan;
  Stopwatch? elapsed;
  void closeSample(ReadingDwell view) {
    final watch = elapsed;
    elapsed = null;
    if (watch == null || timingSeconds == null || timingPlan == null) return;
    final duration = watch.elapsed.inSeconds;
    // Only genuine, completed visits inform the estimate. Idle time is bounded.
    if (duration <= timingSeconds! ||
        view.folio != null ||
        !view.store.plan.pages.containsKey(view.id)) {
      return;
    }
    final extra = duration.clamp(0, 600) - timingSeconds!;
    unawaited(
      view.store
          .logTime(
            view.id,
            DateTime.now(),
            extra,
            'read',
            duration: duration <= 600 ? duration : null,
            session: timingPlan,
          )
          .catchError((Object _) => false),
    );
  }

  // A page the plan does not count can still be today's reading: a reread, an
  // extra page, or reading while a plan is paused. It never changes the plan.
  Timer? extra;
  Stopwatch? extraTime;
  VoidCallback? confirmExtra;
  int? extraSeconds;

  void resetExtra() {
    extra?.cancel();
    extra = null;
    extraTime = null;
    extraSeconds = null;
    if (confirmExtra == null) return;
    confirmExtra = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void updateExtra({required bool planned}) {
    final seconds = widget.store.minimumSeconds;
    final wanted =
        !planned && visible && StreakStore(widget.store.prefs).wantsPage;
    if (!wanted) {
      resetExtra();
      return;
    }
    if ((extra != null || confirmExtra != null) && extraSeconds == seconds) {
      return;
    }
    resetExtra();
    extraSeconds = seconds;
    extraTime = Stopwatch()..start();
    final token = visit, id = widget.id, folio = widget.folio;
    extra = Timer(Duration(seconds: seconds), () {
      extra = null;
      if (!mounted || token != visit || widget.id != id || !visible) return;
      // A suspended phone is not reading time.
      if ((extraTime?.elapsed.inSeconds ?? 0) > seconds + 10) {
        resetExtra();
        return;
      }
      if (!widget.store.confirm) {
        recordExtra(id, folio);
        return;
      }
      setState(
        () => confirmExtra = () {
          setState(() => confirmExtra = null);
          if (token == visit && widget.id == id && visible) {
            recordExtra(id, folio);
          }
        },
      );
    });
  }

  Future<void> recordExtra(int id, int? folio) async {
    final streak = StreakStore(widget.store.prefs);
    if (!streak.wantsPage) return;
    try {
      await streak.complete(
        StreakActivity.quran,
        folio == null
            ? 'page:${KhatmahPlan.number(id)}'
            : 'leaf:${(folio - 1) % 610 + 1}',
      );
    } catch (_) {
      if (mounted) showProblem(context, AppProblem.storage);
    }
  }

  int visit = 0;
  bool resumed =
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  ScrollPosition? position;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    listen(widget);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) update();
    });
  }

  void listen(ReadingDwell view) {
    view.store.addListener(update);
    view.controller?.addListener(moved);
    view.transform?.addListener(moved);
    view.dragging?.addListener(moved);
  }

  void unlisten(ReadingDwell view) {
    view.store.removeListener(update);
    view.controller?.removeListener(moved);
    view.transform?.removeListener(moved);
    view.dragging?.removeListener(moved);
  }

  void reset() {
    resetExtra();
    closeSample(widget);
    timer?.cancel();
    timer = null;
    timingPlan = null;
    timingSeconds = null;
    if (confirmPage != null) {
      confirmPage = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    visit++;
  }

  void moved() {
    reset();
    update();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    current = ModalRoute.isCurrentOf(context) ?? true;
    update();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    resumed = state == AppLifecycleState.resumed;
    update();
  }

  @override
  void didUpdateWidget(ReadingDwell old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id || old.store != widget.store) closeSample(old);
    if (old.controller != widget.controller ||
        old.store != widget.store ||
        old.transform != widget.transform ||
        old.dragging != widget.dragging) {
      unlisten(old);
      listen(widget);
      reset();
    }
    if (old.id != widget.id ||
        old.store != widget.store ||
        old.folio != widget.folio) {
      reset();
      fade?.cancel();
      check = false;
    }
    update();
  }

  bool get visible {
    if (!current ||
        !resumed ||
        !widget.active ||
        widget.dragging?.value == true) {
      return false;
    }
    final c = widget.controller;
    if (c == null) return true;
    return c.hasClients &&
        c.position.hasContentDimensions &&
        !c.position.isScrollingNotifier.value &&
        ((c.page ?? -1) - (KhatmahPlan.number(widget.id) - 1)).abs() < 1e-6;
  }

  void update() {
    final c = widget.controller;
    final next = c != null && c.hasClients ? c.position : null;
    if (position != next) {
      reset();
      position?.isScrollingNotifier.removeListener(update);
      position = next;
      position?.isScrollingNotifier.addListener(update);
    }
    final store = widget.store;
    final plan = store.plan;
    final id = widget.id;
    final seconds = store.minimumSeconds;
    if (!visible || store.paused || timingPlan != store.generation) {
      closeSample(widget);
    }
    if (!visible ||
        store.paused ||
        id < plan.first ||
        (widget.folio == null
            ? plan.pages.containsKey(id)
            : plan.folios.contains(widget.folio)) ||
        id != plan.idFor(KhatmahPlan.number(id))) {
      if (timer != null || confirmPage != null) reset();
      updateExtra(planned: false);
      return;
    }
    updateExtra(planned: true);
    if ((timer != null || confirmPage != null) &&
        timingSeconds == seconds &&
        timingPlan == store.generation) {
      return;
    }
    reset();
    timingPlan = store.generation;
    elapsed = Stopwatch()..start();
    timingSeconds = seconds;
    final token = visit;
    timer = Timer(
      Duration(seconds: seconds),
      () => record(token, id, timingPlan!, seconds),
    );
  }

  Future<void> record(
    int token,
    int id,
    int plan,
    int seconds, {
    bool confirmed = false,
  }) async {
    if (!mounted || token != visit || widget.id != id) return;
    timer = null;
    if (!visible) return;
    try {
      if (!confirmed && (elapsed?.elapsed.inSeconds ?? 0) > seconds + 10) {
        reset();
        return;
      }
      if (widget.store.confirm && !confirmed) {
        setState(
          () => confirmPage = () {
            if (token != visit || !visible) return;
            setState(() => confirmPage = null);
            unawaited(record(token, id, plan, seconds, confirmed: true));
          },
        );
        return;
      }
      if (!await widget.store.creditVisit(
            id,
            plan,
            seconds,
            folio: widget.folio,
            confirmed: confirmed,
          ) ||
          !mounted ||
          token != visit ||
          widget.id != id ||
          !visible) {
        return;
      }
      setState(() => check = true);
      fade?.cancel();
      fade = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) setState(() => check = false);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(
                context,
                "Page could not be saved. Try marking it again.",
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    closeSample(widget);
    timer?.cancel();
    extra?.cancel();
    fade?.cancel();
    position?.isScrollingNotifier.removeListener(update);
    unlisten(widget);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.passthrough,
    children: [
      widget.child,
      if (confirmPage ?? confirmExtra case final confirm?)
        PositionedDirectional(
          bottom: 12,
          start: 8,
          end: 8,
          child: Center(
            child: FilledButton.icon(
              onPressed: confirm,
              icon: const Icon(Icons.check),
              label: Text(widget.store.copy('Count this page')),
            ),
          ),
        ),
      if (check)
        PositionedDirectional(
          end: 6,
          bottom: 6,
          child: IgnorePointer(
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Color(0xff155745),
              child: Icon(
                Icons.done_rounded,
                size: 18,
                color: Colors.white,
                semanticLabel: interfaceText(context, "Page recorded"),
              ),
            ),
          ),
        ),
    ],
  );
}
