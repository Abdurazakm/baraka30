import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_language.dart';
import '../services/tour_copy.dart';

const _sky = Color(0xff112f73);
const _night = Color(0xff091d46);
const _peach = Color(0xffffc094);
const _ivory = Color(0xfffffcf1);
const _artwork = ['prayer', 'quran', 'dhikr'];

/// With no callbacks this is a replay from More, independent of setup progress.
class FeatureTour extends StatefulWidget {
  const FeatureTour({super.key, this.onSetup, this.onSkip, this.busy = false});

  final VoidCallback? onSetup;
  final VoidCallback? onSkip;
  final bool busy;

  @override
  State<FeatureTour> createState() => _FeatureTourState();
}

class _FeatureTourState extends State<FeatureTour> {
  final _pages = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _close() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) {
    final language = AppLanguageScope.of(context);
    final copy = TourCopy.forLanguage(language.language);
    final last = _index == _artwork.length - 1;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final start = widget.onSetup == null ? copy.done : copy.start;
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 560 && size.width >= size.height;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _index > 0) _go(_index - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: _night,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: _night,
          body: Column(
            children: [
              ColoredBox(
                color: wide ? _night : _sky,
                child: SafeArea(
                  bottom: false,
                  minimum: const EdgeInsets.fromLTRB(12, 6, 12, 0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Row(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: _LanguagePicker(language),
                            ),
                          ),
                          Image.asset(
                            'assets/branding/baraka_mark.png',
                            height: 42,
                            width: 42,
                            semanticLabel: 'Baraka',
                            errorBuilder: (_, _, _) => const Icon(
                              Icons.mosque_outlined,
                              color: _ivory,
                              size: 42,
                              semanticLabel: 'Baraka',
                            ),
                          ),
                          Expanded(
                            child: Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                onPressed: widget.busy
                                    ? null
                                    : widget.onSkip ?? _close,
                                style: TextButton.styleFrom(
                                  foregroundColor: _ivory,
                                ),
                                child: Text(
                                  copy.skip,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pages,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemCount: _artwork.length,
                  itemBuilder: (context, i) => _TourPage(
                    wide: wide,
                    scene: _artwork[i],
                    title: copy.titles[i],
                    description: copy.descriptions[i],
                  ),
                ),
              ),
              SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(24, 12, 24, 22),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 432),
                  child: Column(
                    children: [
                      Semantics(
                        liveRegion: true,
                        label:
                            '${copy.titles[_index]}, ${_index + 1} / ${_artwork.length}',
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (var i = 0; i < _artwork.length; i++)
                              AnimatedContainer(
                                duration: reduced
                                    ? Duration.zero
                                    : const Duration(milliseconds: 220),
                                curve: Curves.easeOut,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                height: 7,
                                width: _index == i ? 26 : 7,
                                decoration: BoxDecoration(
                                  color: _index == i
                                      ? _peach
                                      : const Color(0xff61779d),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          if (_index > 0) ...[
                            IconButton.outlined(
                              tooltip: copy.back,
                              style: IconButton.styleFrom(
                                minimumSize: const Size.square(56),
                                foregroundColor: _ivory,
                                side: const BorderSide(
                                  color: Color(0xff657b9f),
                                ),
                              ),
                              onPressed: () => _go(_index - 1),
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: _peach,
                                foregroundColor: _night,
                                minimumSize: const Size(0, 56),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                shape: const StadiumBorder(),
                                textStyle: Theme.of(context)
                                    .textTheme
                                    .labelLarge!
                                    .copyWith(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0,
                                    ),
                              ),
                              onPressed: widget.busy
                                  ? null
                                  : last
                                  ? widget.onSetup ?? _close
                                  : () => _go(_index + 1),
                              iconAlignment: IconAlignment.end,
                              icon: Icon(
                                last && widget.onSetup == null
                                    ? Icons.check_rounded
                                    : Icons.arrow_forward_rounded,
                                size: 22,
                              ),
                              label: Text(
                                last ? start : copy.next,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker(this.controller);
  final AppLanguageController controller;

  @override
  Widget build(BuildContext context) {
    final language = controller.language;
    return PopupMenuButton<AppLanguage>(
      tooltip: AppStrings.of(context).languageLabel(),
      initialValue: language,
      onSelected: controller.setLanguage,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final option in AppLanguage.values)
          CheckedPopupMenuItem(
            value: option,
            checked: language == option,
            child: Text(option.label),
          ),
      ],
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.language_rounded, size: 20, color: _ivory),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  language.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 19,
                color: _ivory,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TourPage extends StatelessWidget {
  const _TourPage({
    required this.wide,
    required this.scene,
    required this.title,
    required this.description,
  });

  final String scene, title, description;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final lang = AppLanguageScope.of(context).language;
    final useAmiri = lang == AppLanguage.english || lang == AppLanguage.arabic;
    final caption = SafeArea(
      top: false,
      bottom: false,
      minimum: const EdgeInsets.symmetric(horizontal: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 416),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: useAmiri ? 'Amiri' : null,
                  fontSize: useAmiri
                      ? (MediaQuery.sizeOf(context).width < 370 ? 33 : 39)
                      : 30,
                  color: _ivory,
                  fontWeight: useAmiri ? FontWeight.w400 : FontWeight.w600,
                  height: 1.22,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xffcbd9f4),
                fontSize: 16,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 18),
          ],
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, size) {
        final illustration = Image.asset(
          'assets/onboarding/$scene.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Center(
            child: Icon(
              switch (scene) {
                'prayer' => Icons.mosque_outlined,
                'quran' => Icons.menu_book_outlined,
                _ => Icons.wb_twilight_outlined,
              },
              size: 100,
              color: _peach,
            ),
          ),
          excludeFromSemantics: true,
        );
        if (wide) {
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Row(
                children: [
                  Expanded(
                    child: Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: AspectRatio(
                          aspectRatio: 1.18,
                          child: illustration,
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: SingleChildScrollView(child: caption)),
                ],
              ),
            ),
          );
        }
        // Keep navigation reachable while large text can scroll freely.
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: size.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  Expanded(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.min(size.maxWidth * .74, 320),
                      ),
                      child: _Scene(
                        width: size.maxWidth,
                        illustration: illustration,
                      ),
                    ),
                  ),
                  caption,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Scene extends StatelessWidget {
  const _Scene({required this.width, required this.illustration});
  final double width;
  final Widget illustration;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _sky,
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: width,
                height: width * 1.06,
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        _sky,
                        Color(0x00112f73),
                        Color(0x00091d46),
                        _night,
                      ],
                      stops: [0, .18, .70, 1],
                    ),
                  ),
                  child: illustration,
                ),
              ),
            ),
          ),
          const Positioned.fill(child: CustomPaint(painter: _Starlight())),
        ],
      ),
    );
  }
}

class _Starlight extends CustomPainter {
  const _Starlight();

  @override
  void paint(Canvas canvas, Size size) {
    // Extend the painted sky into the space above the art on taller phones.
    final sky = math.max(0.0, size.height - size.width * .92);
    if (sky < 56) return;
    final random = math.Random(12);
    final light = Paint()..color = const Color(0x80ffedce);
    for (var i = 0; i < 22; i++) {
      final point = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * sky,
      );
      canvas.drawCircle(point, .4 + random.nextDouble() * .65, light);
      if (i % 8 == 0) {
        canvas.drawLine(point.translate(0, -3), point.translate(0, 3), light);
        canvas.drawLine(point.translate(-2, 0), point.translate(2, 0), light);
      }
    }
  }

  @override
  bool shouldRepaint(_Starlight oldDelegate) => false;
}
