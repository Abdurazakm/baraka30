import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/library.dart';
import 'feeling_data.dart';
import 'comfort.dart';
import 'reader.dart';
export 'feeling_data.dart';

Future<void> openFeelings(BuildContext context, SharedPreferences prefs) async {
  try {
    final repo = await AdhkarRepository.load();
    if (!context.mounted) return;
    final store = ReadingStore(prefs);
    await showPicker(context, repo.categories, (c, e) async {
      if (context.mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                AdhkarDetailScreen(category: c, store: store, initial: e),
          ),
        );
      }
    });
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            interfaceText(context, "Could not open Adhkar. Try again."),
          ),
        ),
      );
    }
  }
}

Future<void> showPicker(
  BuildContext context,
  List<AdhkarCategory> categories,
  OpenReading open,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _FeelingPicker(categories: categories, open: open),
);

class _Emoji extends StatelessWidget {
  const _Emoji(this.feeling, {this.size = 34});
  final Feeling feeling;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Text(
      feeling.emoji,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: size,
        height: 1.25,
        fontWeight: FontWeight.normal,
        fontFamilyFallback: const [
          'Noto Color Emoji',
          'Apple Color Emoji',
          'Segoe UI Emoji',
        ],
      ),
    ),
  );
}

class FeelingsCard extends StatelessWidget {
  const FeelingsCard({super.key, required this.categories, required this.open});
  final List<AdhkarCategory> categories;
  final OpenReading open;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final compact =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Material(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showPicker(context, categories, open),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                if (compact)
                  const _Emoji(Feeling.happy, size: 30)
                else
                  const SizedBox(
                    width: 68,
                    height: 54,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          top: -3,
                          child: _Emoji(Feeling.worried, size: 24),
                        ),
                        Positioned(
                          right: 0,
                          top: -3,
                          child: _Emoji(Feeling.calm, size: 24),
                        ),
                        Positioned(
                          top: 21,
                          child: _Emoji(Feeling.happy, size: 29),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        interfaceText(context, "What are you feeling?"),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        interfaceText(context, "Find a dua by feeling"),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onPrimaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: colors.onPrimaryContainer,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Keep the selection in this sheet only. A reading opens above the sheet,
// preserving the choices on back without saving a feeling in preferences.
class _FeelingPicker extends StatefulWidget {
  const _FeelingPicker({required this.categories, required this.open});
  final List<AdhkarCategory> categories;
  final OpenReading open;
  @override
  State<_FeelingPicker> createState() => _PickerState();
}

class _PickerState extends State<_FeelingPicker> {
  Feeling? selected;
  bool saved = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final choice = selected;
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        saved
                            ? interfaceText(context, "Saved readings")
                            : interfaceText(
                                context,
                                choice?.label ?? 'What are you feeling?',
                              ),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: interfaceText(context, "Close"),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              key: ValueKey((choice, saved)),
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (saved) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        icon: const Icon(Icons.apps),
                        onPressed: () => setState(() => saved = false),
                        label: Text(interfaceText(context, "Choose a feeling")),
                      ),
                    ),
                    ComfortReadings(
                      categories: widget.categories,
                      open: widget.open,
                    ),
                  ] else if (choice == null) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => setState(() => saved = true),
                        icon: const Icon(Icons.bookmarks_outlined),
                        label: Text(interfaceText(context, "Saved readings")),
                      ),
                    ),
                    Text(
                      interfaceText(
                        context,
                        "Choose a feeling to see related readings.",
                      ),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, box) {
                        final minWidth =
                            MediaQuery.textScalerOf(context).scale(14) * 7.1;
                        final columns = ((box.maxWidth + 10) / (minWidth + 10))
                            .floor()
                            .clamp(1, 4);
                        return Column(
                          children: [
                            for (
                              int i = 0;
                              i < Feeling.values.length;
                              i += columns
                            )
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (int j = 0; j < columns; j++) ...[
                                        if (j != 0) const SizedBox(width: 10),
                                        if (i + j < Feeling.values.length)
                                          Expanded(
                                            child: tile(
                                              context,
                                              Feeling.values[i + j],
                                            ),
                                          )
                                        else
                                          const Spacer(),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      interfaceText(context, "Your feeling isn’t saved."),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ] else
                    ...results(context, choice),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget tile(BuildContext context, Feeling value) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tint = [
      colors.tertiaryContainer,
      colors.secondaryContainer,
      colors.primaryContainer,
    ][value.index % 3];
    return Material(
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      color: Color.lerp(colors.surfaceContainerLow, tint, .34),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => selected = value),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 11),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Emoji(value),
              const SizedBox(height: 4),
              Text(
                interfaceText(context, value.label),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> results(BuildContext context, Feeling choice) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return [
      Row(
        children: [
          _Emoji(choice, size: 40),
          const SizedBox(width: 8),
          Flexible(
            child: TextButton.icon(
              onPressed: () => setState(() => selected = null),
              icon: const Icon(Icons.apps_rounded),
              label: Text(interfaceText(context, "Change feeling")),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      ComfortReadings(
        feeling: choice,
        categories: widget.categories,
        open: widget.open,
      ),
      const SizedBox(height: 12),
      Text(
        interfaceText(
          context,
          "Baraka suggestions · Independent review pending. Open each reading for its context and source.",
        ),
        style: theme.textTheme.bodySmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
    ];
  }
}
