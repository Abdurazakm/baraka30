import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Adhkar preferences are separate from the Mushaf and the app's text scale.
class AdhkarType {
  const AdhkarType(this.prefs);
  final SharedPreferences prefs;

  static const naskh = 'NotoNaskhArabic';
  static const amiri = 'Amiri';
  static const sizeKey = 'adhkar.size';
  static const bodyKey = 'adhkar.bodySize';
  static const fontKey = 'adhkar.font';
  static const spacingKey = 'adhkar.spacious';
  static final _arabic = RegExp(
    r'[\u0620-\u065f\u0670-\u06ff\u0750-\u077f\u08a0-\u08ff\ufb50-\ufdff\ufe70-\ufeff]',
  );
  static bool isArabic(String value) => _arabic.hasMatch(value);

  double get size => (prefs.getDouble(sizeKey) ?? 32).clamp(22, 44).toDouble();
  double get bodySize =>
      (prefs.getDouble(bodyKey) ?? 18).clamp(16, 26).toDouble();
  String get family => prefs.getString(fontKey) == amiri ? amiri : naskh;
  bool get spacious => prefs.getBool(spacingKey) ?? false;

  TextStyle arabic(BuildContext context, {double? fontSize}) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: [family == amiri ? naskh : amiri],
    fontVariations: family == naskh ? const [FontVariation.weight(500)] : null,
    fontSize: fontSize ?? size,
    fontWeight: FontWeight.normal,
    letterSpacing: 0,
    wordSpacing: 0,
    height: (family == amiri ? 1.85 : 1.75) + (spacious ? .35 : 0),
    leadingDistribution: TextLeadingDistribution.even,
    color: Theme.of(context).colorScheme.onSurface,
  );

  TextStyle body(BuildContext context, {bool latin = false}) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyLarge!.copyWith(
      fontSize: bodySize,
      height: spacious ? 1.9 : 1.6,
      letterSpacing: .1,
      fontWeight: latin ? FontWeight.w500 : FontWeight.normal,
      color: latin ? theme.colorScheme.primary : theme.colorScheme.onSurface,
    );
  }
}

/// A real passage is used for the preview. Even a long one can be scrolled.
class AdhkarTypeControls extends StatelessWidget {
  const AdhkarTypeControls({
    super.key,
    required this.type,
    required this.sample,
    required this.update,
  });
  final AdhkarType type;
  final String sample;
  final ValueChanged<Future<bool>> update;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget sizeControl(
      String label,
      String key,
      double size,
      double min,
      double max,
    ) {
      void change(double value) => update(type.prefs.setDouble(key, value));
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label · ${size.round()}', style: theme.textTheme.titleMedium),
          Row(
            children: [
              IconButton(
                tooltip: interfaceText(context, "Decrease {v0}", [label]),
                onPressed: size > min
                    ? () => change((size - 2).clamp(min, max))
                    : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              Expanded(
                child: Semantics(
                  label: label,
                  child: Slider(
                    value: size,
                    min: min,
                    max: max,
                    divisions: ((max - min) / 2).round(),
                    semanticFormatterCallback: (v) => '${v.round()}',
                    onChanged: change,
                  ),
                ),
              ),
              IconButton(
                tooltip: interfaceText(context, "Increase {v0}", [label]),
                onPressed: size < max
                    ? () => change((size + 2).clamp(min, max))
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          interfaceText(context, "Adhkar text"),
          style: theme.textTheme.headlineSmall,
        ),
        const SizedBox(height: 10),
        if (sample.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.outlineVariant),
            ),
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .23,
            ),
            child: SingleChildScrollView(
              primary: false,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Text(
                sample,
                key: const ValueKey('adhkar-font-preview'),
                style: type.arabic(context),
                textDirection: TextDirection.rtl,
              ),
            ),
          ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final (value, label) in const [
              (AdhkarType.naskh, 'Noto Naskh'),
              (AdhkarType.amiri, 'Amiri'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: type.family == value,
                onSelected: (_) =>
                    update(type.prefs.setString(AdhkarType.fontKey, value)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        sizeControl('Arabic size', AdhkarType.sizeKey, type.size, 22, 44),
        sizeControl(
          'Translation & transliteration size',
          AdhkarType.bodyKey,
          type.bodySize,
          16,
          26,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(interfaceText(context, "Extra line spacing")),
          value: type.spacious,
          onChanged: (v) =>
              update(type.prefs.setBool(AdhkarType.spacingKey, v)),
        ),
      ],
    );
  }
}
