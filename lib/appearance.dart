import 'services/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'screens/azkar_screen.dart';

enum Appearance { system, light, dark, black, emerald, gold, sepia }

final appearance = ValueNotifier(Appearance.system);
final simpleHome = ValueNotifier(false);
final arabicScript = ValueNotifier('Amiri');
final readerLeading = ValueNotifier(1.75);
final readingScale = ValueNotifier(1.0);
final easyRead = ValueNotifier(false);

void loadAppearance(SharedPreferences prefs) {
  readerPaper.value = (prefs.getInt('ui.paper') ?? 0).clamp(0, 4);
  readerTint.value = (prefs.getDouble('ui.tint') ?? .5).clamp(0, 1);
  readerLeading.value = (prefs.getDouble('ui.leading') ?? 1.75).clamp(1.4, 2.4);
  arabicScript.value = prefs.getString('ui.script') == 'Uthmanic'
      ? 'Uthmanic'
      : 'Amiri';
  readingScale.value = (prefs.getDouble('ui.scale') ?? 1).clamp(.9, 1.5);
  appearance.value =
      Appearance.values
          .where((v) => v.name == prefs.getString('ui.appearance'))
          .firstOrNull ??
      Appearance.system;
  simpleHome.value = prefs.getBool('ui.simple') ?? false;
  easyRead.value = prefs.getBool('ui.easyRead') ?? false;
}

ThemeData barakaTheme({
  bool dark = false,
  bool black = false,
  Appearance? palette,
}) {
  final surface = dark
      ? (black ? Colors.black : const Color(0xff101827))
      : const Color(0xfff4f7fc);
  final panel = palette == Appearance.sepia
      ? const Color(0xfffff9ec)
      : dark
      ? (black ? const Color(0xff101116) : const Color(0xff1b273a))
      : Colors.white;
  final ink = palette == Appearance.sepia
      ? const Color(0xff392c20)
      : dark
      ? const Color(0xfff1f5ff)
      : const Color(0xff162443);
  final muted = dark ? const Color(0xffc3cee3) : const Color(0xff485976);
  final blue = dark ? const Color(0xffadcaff) : const Color(0xff254fb3);
  final soft = dark ? const Color(0xff233f71) : const Color(0xffe0ebff);
  final border = palette == Appearance.sepia
      ? const Color(0xffdbcaa9)
      : dark
      ? const Color(0xff36465c)
      : const Color(0xffd9e2f1);
  var colors =
      ColorScheme.fromSeed(
        seedColor: const Color(0xff3157be),
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: blue,
        onPrimary: dark ? const Color(0xff092456) : Colors.white,
        primaryContainer: soft,
        onPrimaryContainer: dark
            ? const Color(0xffe2eeff)
            : const Color(0xff123778),
        secondary: dark ? const Color(0xffa6dcea) : const Color(0xff08637a),
        secondaryContainer: soft,
        onSecondaryContainer: ink,
        tertiary: dark ? const Color(0xffffbc9b) : const Color(0xff98411d),
        tertiaryContainer: dark
            ? const Color(0xff552e20)
            : const Color(0xffffe5d6),
        onTertiaryContainer: dark
            ? const Color(0xffffe5d6)
            : const Color(0xff762e0c),
        surface: surface,
        onSurface: ink,
        onSurfaceVariant: muted,
        surfaceContainerLowest: panel,
        surfaceContainerLow: panel,
        surfaceContainer: panel,
        surfaceContainerHighest: dark
            ? const Color(0xff2b3950)
            : const Color(0xffe6ecf6),
        outlineVariant: border,
      );
  if (palette == Appearance.emerald || palette == Appearance.gold) {
    final green = palette == Appearance.emerald;
    colors =
        ColorScheme.fromSeed(
          seedColor: green ? const Color(0xff036b51) : const Color(0xff925300),
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: green ? const Color(0xff04634f) : const Color(0xff78400d),
          primaryContainer: green
              ? const Color(0xffc7f1df)
              : const Color(0xffffe4be),
          onPrimaryContainer: green
              ? const Color(0xff003e32)
              : const Color(0xff502804),
          surface: green ? const Color(0xfff0f8f4) : const Color(0xfffff8ec),
          surfaceContainer: Colors.white,
          surfaceContainerLow: Colors.white,
        );
  }
  if (palette == Appearance.sepia) {
    colors = ColorScheme.fromSeed(seedColor: const Color(0xff145744)).copyWith(
      primary: const Color(0xff135746),
      surface: const Color(0xfff6ecd8),
      primaryContainer: const Color(0xffd3e8d8),
      onSurface: ink,
      surfaceContainer: panel,
      surfaceContainerLow: panel,
      outlineVariant: border,
    );
  }
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    fontFamily: "Roboto",
    fontFamilyFallback: [arabicScript.value],
  );
  final type = base.textTheme.apply(bodyColor: ink, displayColor: ink);
  return base.copyWith(
    scaffoldBackgroundColor: colors.surface,
    cardColor: panel,
    dividerColor: border,
    textTheme: type.copyWith(
      titleLarge: type.titleLarge!.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -.4,
      ),
      titleMedium: type.titleMedium!.copyWith(fontWeight: FontWeight.w700),
      bodyMedium: type.bodyMedium!.copyWith(fontSize: 15, height: 1.45),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: ink,
      centerTitle: false,
      scrolledUnderElevation: 0,
      titleTextStyle: type.titleLarge!.copyWith(
        color: ink,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
      ),
    ),
    cardTheme: CardThemeData(
      color: panel,
      elevation: 0,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: border),
      ),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: colors.primary,
      textColor: ink,
      minVerticalPadding: 12,
      subtitleTextStyle: type.bodyMedium!.copyWith(color: muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: panel,
      selectedColor: colors.primaryContainer,
      side: BorderSide(color: border),
      iconTheme: IconThemeData(color: colors.primary, size: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: panel,
      indicatorColor: colors.primaryContainer,
      elevation: 0,
      height: 76,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? colors.onPrimaryContainer
              : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => TextStyle(
          fontSize: 12,
          fontWeight: s.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: s.contains(WidgetState.selected) ? colors.primary : muted,
        ),
      ),
    ),
  );
}

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});
  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    return Scaffold(
      appBar: AppBar(title: Text(t('Appearance', 'ገጽታ'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            t('Choose a theme', 'ገጽታ ይምረጡ'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          ValueListenableBuilder(
            valueListenable: appearance,
            builder: (context, current, _) => Card(
              child: Column(
                children: [
                  for (final mode in Appearance.values)
                    ListTile(
                      selected: current == mode,
                      leading: Icon(
                        [
                          Icons.brightness_auto_outlined,
                          Icons.light_mode_outlined,
                          Icons.dark_mode_outlined,
                          Icons.circle,
                          Icons.eco_outlined,
                          Icons.wb_sunny_outlined,
                          Icons.menu_book_outlined,
                        ][mode.index],
                      ),
                      title: Text(
                        [
                          t('Use phone settings', 'የስልክ ቅንብር'),
                          t('Light', 'ብርሃን'),
                          t('Midnight Blue', 'ጥቁር ሰማያዊ'),
                          t('Black • AMOLED', 'ጥቁር • AMOLED'),
                          t('Emerald', 'አረንጓዴ'),
                          t('Desert Gold', 'ወርቃማ'),
                          t('Warm sepia', 'የብራና ቀለም'),
                        ][mode.index],
                      ),
                      trailing: current == mode
                          ? const Icon(Icons.check_circle)
                          : null,
                      onTap: () async {
                        appearance.value = mode;
                        await (await SharedPreferences.getInstance()).setString(
                          'ui.appearance',
                          mode.name,
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: Listenable.merge([
              arabicScript,
              readingScale,
              readerLeading,
            ]),
            builder: (context, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      'رَبِّ زِدْنِي عِلْمًا',
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 32,
                        height: readerLeading.value,
                        fontFamily: arabicScript.value,
                      ),
                    ),
                    Text(t('Line spacing', 'የመስመር ርቀት')),
                    Slider(
                      min: 1.4,
                      max: 2.4,
                      divisions: 20,
                      value: readerLeading.value,
                      label: readerLeading.value.toStringAsFixed(2),
                      onChanged: (v) => readerLeading.value = v,
                      onChangeEnd: (v) async {
                        await (await SharedPreferences.getInstance()).setDouble(
                          'ui.leading',
                          v,
                        );
                      },
                    ),
                    Text(t('Arabic script', 'የአረብኛ ቅርጸ ቁምፊ')),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final name in ['Amiri', 'Uthmanic'])
                          ChoiceChip(
                            label: Text(name),
                            selected: arabicScript.value == name,
                            onSelected: (_) async {
                              arabicScript.value = name;
                              await (await SharedPreferences.getInstance())
                                  .setString('ui.script', name);
                            },
                          ),
                      ],
                    ),
                    Text(
                      '${t("Text size", "የጽሑፍ መጠን")} · ${(readingScale.value * 100).round()}%',
                    ),
                    Slider(
                      min: .9,
                      max: 1.5,
                      divisions: 12,
                      value: readingScale.value,
                      onChanged: (v) => readingScale.value = v,
                      onChangeEnd: (v) async =>
                          (await SharedPreferences.getInstance()).setDouble(
                            'ui.scale',
                            v,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ValueListenableBuilder(
            valueListenable: easyRead,
            builder: (context, on, _) => Card(
              child: SwitchListTile(
                title: Text(t('Easy reading', 'ቀላል ንባብ')),
                subtitle: Text(
                  t(
                    'Larger text and reduced motion',
                    'ትልቅ ጽሑፍ እና አነስተኛ እንቅስቃሴ',
                  ),
                ),
                value: on,
                onChanged: (value) async {
                  easyRead.value = value;
                  await (await SharedPreferences.getInstance()).setBool(
                    'ui.easyRead',
                    value,
                  );
                  await NotificationService.instance.renewPrayers().catchError(
                    (Object _) {},
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder(
            valueListenable: simpleHome,
            builder: (context, on, _) => Card(
              child: SwitchListTile(
                title: Text(t('Simple Home', 'ቀላል መነሻ')),
                subtitle: Text(
                  t(
                    'Show prayer times, Quran and shortcuts only. Your checklist stays saved.',
                    'የሰላት ሰዓት፣ ቁርአን እና አቋራጮችን ብቻ ያሳያል። ዝርዝርዎ ይቀመጣል።',
                  ),
                ),
                value: on,
                onChanged: (value) async {
                  simpleHome.value = value;
                  await (await SharedPreferences.getInstance()).setBool(
                    'ui.simple',
                    value,
                  );
                },
              ),
            ),
          ),
          const PaperPalette(),
        ],
      ),
    );
  }
}

final readerPaper = ValueNotifier(0);
final readerTint = ValueNotifier(.5);
Color paperColor(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  final base = colors.surface;
  if (readerPaper.value == 0) return base;
  final tone = [
    base,
    const Color(0xffcc9140),
    const Color(0xff18956c),
    const Color(0xff427ada),
    const Color(0xffb96982),
  ][readerPaper.value];
  return Color.alphaBlend(tone.withValues(alpha: readerTint.value * .2), base);
}

class PaperPalette extends StatelessWidget {
  const PaperPalette({super.key});
  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    return ListenableBuilder(
      listenable: Listenable.merge([readerPaper, readerTint]),
      builder: (_, _) => Card(
        color: paperColor(context),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(
                t('Reading paper', 'የንባብ ዳራ'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(t('Seerah and Hadith', 'ሲራና ሐዲስ')),
              Wrap(
                spacing: 6,
                alignment: WrapAlignment.center,
                children: [
                  for (final (i, label) in [
                    t('Default', 'ነባሪ'),
                    t('Sand', 'አሸዋ'),
                    t('Mint', 'አረንጓዴ'),
                    t('Sky', 'ሰማያዊ'),
                    t('Rose', 'ሮዝ'),
                  ].indexed)
                    ChoiceChip(
                      label: Text(label),
                      selected: readerPaper.value == i,
                      onSelected: (_) async {
                        readerPaper.value = i;
                        await (await SharedPreferences.getInstance()).setInt(
                          'ui.paper',
                          i,
                        );
                      },
                    ),
                ],
              ),
              if (readerPaper.value > 0)
                Slider(
                  value: readerTint.value,
                  onChanged: (v) => readerTint.value = v,
                  onChangeEnd: (v) async {
                    await (await SharedPreferences.getInstance()).setDouble(
                      'ui.tint',
                      v,
                    );
                  },
                  label: t('Tint', 'ቀለም'),
                  divisions: 10,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
