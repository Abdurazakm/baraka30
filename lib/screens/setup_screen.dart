import 'package:baraka30/services/interface_text.dart';
import '../services/prayer_schedule.dart' as calc;
import '../services/prayer_location.dart';
import 'package:geolocator/geolocator.dart';
import 'reminders_screen.dart';
import '../services/khatmah.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import 'azkar_screen.dart';
import 'downloads_screen.dart';
import 'feature_tour.dart';
import 'prayer_screen.dart';
import 'prayer_alerts.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;

const setupDoneKey = 'setup.finished.v1';

bool needsSetup(SharedPreferences prefs) {
  // Leave existing installations alone, including those with only a bookmark.
  return prefs.getKeys().isEmpty || prefs.getBool(setupDoneKey) == false;
}

const _names = {
  'Addis Ababa': 'አዲስ አበባ',
  'Dire Dawa': 'ድሬዳዋ',
  'Riyadh': 'ሪያድ',
  'Makkah': 'መካ',
  'Madinah': 'መዲና',
  'Jeddah': 'ጅዳ',
};

// A dismissed sheet returns null. The device option is never a saved city.
const _device = '';

Future<bool> usePrayerDevice(
  BuildContext context,
  SharedPreferences prefs,
) async {
  final location = PrayerLocation.of(prefs);
  final success = await location.refresh(explicit: true);
  if (success || !context.mounted) return success;
  final strings = AppStrings.of(context);
  final message = switch (location.status) {
    LocationStatus.serviceOff => strings.locationServiceOffMessage(),
    LocationStatus.deniedForever => strings.locationDeniedForeverMessage(),
    LocationStatus.denied => strings.locationDeniedMessage(),
    LocationStatus.unable => strings.locationUnableMessage(),
    _ => null,
  };
  if (message != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: switch (location.status) {
          LocationStatus.serviceOff => SnackBarAction(
            label: strings.locationSettings(),
            onPressed: Geolocator.openLocationSettings,
          ),
          LocationStatus.deniedForever => SnackBarAction(
            label: strings.appSettings(),
            onPressed: Geolocator.openAppSettings,
          ),
          _ => null,
        },
      ),
    );
  }
  return false;
}

Future<bool> choosePrayerLocation(
  BuildContext context,
  SharedPreferences prefs,
) async {
  final choice = await chooseCity(context, allowDevice: true);
  if (!context.mounted || choice == null) return false;
  if (choice == _device) return usePrayerDevice(context, prefs);
  await PrayerLocation.of(prefs).selectCity(choice);
  return true;
}

Future<String?> chooseCity(BuildContext context, {bool allowDevice = false}) {
  var query = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: StatefulBuilder(
        builder: (ctx, update) {
          String t(String a, String b) => words(ctx, a, b);
          final matches = places.keys.where(
            (name) => '$name ${_names[name] ?? ''} ${zoneIds[name]}'
                .toLowerCase()
                .contains(query),
          );
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            children: [
              if (allowDevice)
                ListTile(
                  leading: const Icon(Icons.my_location),
                  title: Text(t('Use my location', 'ያለሁበትን ቦታ ተጠቀም')),
                  subtitle: Text(t('Phone time zone', 'የስልክ ሰዓት')),
                  onTap: () => Navigator.pop(ctx, _device),
                ),
              TextField(
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  labelText: t('Search cities', 'ከተማ ይፈልጉ'),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) => update(() => query = v.toLowerCase().trim()),
              ),
              if (matches.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    t(
                      'No match. You can use GPS from Home later.',
                      'ከተማው አልተገኘም። በኋላ ከመነሻ ገጽ GPS መጠቀም ይችላሉ።',
                    ),
                  ),
                ),
              if (matches.take(41).length > 40)
                Text(
                  t(
                    'Showing 40 matches. Type more to narrow the list.',
                    '40 ውጤቶች። ተጨማሪ ፊደላት ያስገቡ።',
                  ),
                ),
              for (final name in matches.take(40))
                ListTile(
                  title: Text(name),
                  subtitle: Text(_names[name] ?? zoneIds[name]!),
                  onTap: () => Navigator.pop(ctx, name),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(t('Cancel', 'ይቅር')),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class SetupScreen extends StatefulWidget {
  final SharedPreferences prefs;
  final VoidCallback? onFinished;
  final bool showTour;
  const SetupScreen({
    super.key,
    required this.prefs,
    this.onFinished,
    this.showTour = false,
  });
  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late bool showTour = widget.showTour;
  String? city;
  bool busy = false;
  int step = 0;
  late var method = calc.prayerMethod(widget.prefs);
  late bool hanafi = widget.prefs.getBool('prayer.hanafi') ?? false;
  late int sessions = widget.prefs.getInt("reading.sessions") ?? 1;
  late int rounds = Khatmah(widget.prefs).rounds;
  @override
  void initState() {
    super.initState();
    final current = widget.prefs.getString('prayer.city');
    if (places.containsKey(current)) {
      city = current;
    }
  }

  Future<void> finish({bool skip = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (!skip) {
        final location = PrayerLocation.of(widget.prefs);
        if (city != null && city != widget.prefs.getString('prayer.city')) {
          await location.selectCity(city!);
        } else if (city == null) {
          final applied = await usePrayerDevice(context, widget.prefs);
          if (!mounted) return;
          if (!applied && widget.prefs.containsKey('prayer.city')) {
            setState(() => busy = false);
            return;
          }
        }
        await widget.prefs.setInt('reading.sessions', sessions);
        await widget.prefs.setString('prayer.method', method.name);
        await widget.prefs.setBool('prayer.hanafi', hanafi);
        final plan = Khatmah(widget.prefs);
        final changed = rounds != plan.rounds;
        await widget.prefs.setInt('quran_rounds_goal', rounds);
        if (changed && plan.active) {
          await plan.start(plan.days, plan.done, replan: true);
        }
        locationChanges.value++;
        if (mounted &&
            widget.onFinished != null &&
            !widget.prefs.containsKey('prayer.alerts') &&
            !kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.android ||
                defaultTargetPlatform == TargetPlatform.iOS)) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => PrayerAlerts(widget.prefs, firstSetup: true),
              fullscreenDialog: true,
            ),
          );
        }
      }
      if (!await widget.prefs.setBool(setupDoneKey, true)) {
        throw StateError('setup');
      }
      if (!mounted) return;
      if (widget.onFinished != null) {
        widget.onFinished!();
      } else {
        Navigator.pop(context);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            words(
              context,
              'Could not save. Please try again.',
              'ማስቀመጥ አልተቻለም። እንደገና ይሞክሩ።',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final lang = AppLanguageScope.of(context);
    final first = widget.onFinished != null;
    if (showTour) {
      return FeatureTour(
        onSetup: () => setState(() => showTour = false),
        onSkip: () => finish(skip: true),
        busy: busy,
      );
    }
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.of(context).appTitle()),
        actions: [
          if (first)
            TextButton(
              onPressed: busy ? null : () => finish(skip: true),
              child: Text(t('Skip', 'ዝለል')),
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                LinearProgressIndicator(value: (step + 1) / 3),
                const SizedBox(height: 10),
                if (step == 0) ...[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Image.asset(
                      'assets/branding/baraka_mark.png',
                      height: 54,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      color: theme.colorScheme.primary,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    first
                        ? t('Welcome', 'እንኳን ደህና መጡ')
                        : t('Quick setup', 'ፈጣን ቅንብር'),
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    t(
                      'Choose your language. You can change these settings in More.',
                      'ቋንቋዎን ይምረጡ። እነዚህን ቅንብሮች በተጨማሪ ገጽ መቀየር ይችላሉ።',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      for (final language in AppLanguage.values)
                        ChoiceChip(
                          label: Text(language.label),
                          selected: lang.language == language,
                          onSelected: busy
                              ? null
                              : (_) => lang.setLanguage(language),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: ListTile(
                      leading: Icon(
                        city == null
                            ? Icons.my_location
                            : Icons.location_city_outlined,
                      ),
                      title: Text(
                        city == null
                            ? t('Current location', 'ያሉበት ቦታ')
                            : t(city!, _names[city] ?? city!),
                      ),
                      subtitle: Text(
                        city == null
                            ? t('Choose without GPS', 'ያለ GPS ይምረጡ')
                            : t('Prayer times', 'የሰላት ሰዓት'),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () async {
                              final result = await chooseCity(
                                context,
                                allowDevice: true,
                              );
                              if (mounted && result != null) {
                                setState(
                                  () =>
                                      city = result == _device ? null : result,
                                );
                              }
                            },
                    ),
                  ),
                  if (city == null)
                    Text(
                      t(
                        'Use your device location for prayer times while the app is open. Your last location is saved on this device.',
                        'መተግበሪያው ክፍት ሲሆን የሰላት ሰዓትን ለማስላት ያሉበትን ቦታ ይጠቀማል። የመጨረሻው ቦታዎ በዚህ መሣሪያ ላይ ይቀመጣል።',
                      ),
                    )
                  else
                    Text(
                      t(
                        interfaceText(context, "Local time zone · {v0}", [
                          zoneIds[city],
                        ]),
                        'የአካባቢ ሰዓት · ${zoneIds[city]}',
                      ),
                    ),
                ] else if (step == 1) ...[
                  Text(
                    t('Prayer calculation', 'የሰላት ስሌት'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  for (final entry in calc.methods.entries)
                    ListTile(
                      selected: entry.key == method,
                      title: Text(interfaceText(context, entry.value)),
                      trailing: entry.key == method
                          ? const Icon(Icons.check_circle)
                          : null,
                      onTap: () => setState(() => method = entry.key),
                    ),
                  SwitchListTile(
                    value: hanafi,
                    title: Text(interfaceText(context, "Asr · Hanafi")),
                    subtitle: Text(
                      interfaceText(context, "Off · Shafiʿi, Maliki, Hanbali"),
                    ),
                    onChanged: (v) => setState(() => hanafi = v),
                  ),
                ] else ...[
                  Text(
                    t('Khatmah goal', 'የኸትማ ግብ'),
                    style: theme.textTheme.headlineSmall,
                  ),
                  DropdownButton<int>(
                    isExpanded: true,
                    value: rounds,
                    items: [
                      for (int n = 1; n <= 30; n++)
                        DropdownMenuItem(
                          value: n,
                          child: Text(AppStrings.of(context).roundLabel(n)),
                        ),
                    ],
                    onChanged: (n) => setState(() => rounds = n!),
                  ),
                  Text(t('Weekly Seerah goal', 'ሳምንታዊ የሲራ ግብ')),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [1, 3, 5, 7])
                        ChoiceChip(
                          label: Text('$n ${t("days", "ቀናት")}'),
                          selected: sessions == n,
                          onSelected: (_) => setState(() => sessions = n),
                        ),
                    ],
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications_outlined),
                    title: Text(t('Daily reminders', 'ዕለታዊ ማሳሰቢያዎች')),
                    subtitle: Text(
                      t('Set optional alerts now', 'አማራጭ ማሳሰቢያ ያዘጋጁ'),
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RemindersScreen(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    t('Already offline', 'ያለ ኢንተርኔት ይገኛል'),
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t(
                      'All 604 Quran pages, your bookmarks and your reading planner work without internet. Audio and extra translations need a connection to download.',
                      'ሁሉም 604 የቁርአን ገጾች፣ ዕልባቶች እና የንባብ ዕቅድ ያለ ኢንተርኔት ይሰራሉ። ድምፅ እና ተጨማሪ ትርጉሞችን ለማውረድ ኢንተርኔት ያስፈልጋል።',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const DownloadsScreen(),
                            ),
                          ),
                    icon: const Icon(Icons.download_outlined),
                    label: Text(t('Optional downloads', 'አማራጭ ውርዶች')),
                  ),
                ],
                if (step < 2)
                  FilledButton.tonal(
                    onPressed: busy ? null : () => setState(() => step++),
                    child: Text(
                      step == 0
                          ? t('Next · Prayer calculation', 'ቀጥል · የሰላት ስሌት')
                          : t('Next · Reading & reminders', 'ቀጥል · ንባብና ማሳሰቢያ'),
                    ),
                  ),
                if (step > 0)
                  TextButton(
                    onPressed: busy ? null : () => setState(() => step--),
                    child: Text(t('Back', 'ተመለስ')),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : () => finish(),
                  child: Text(
                    busy
                        ? t('Saving…', 'በመቀመጥ ላይ…')
                        : first
                        ? t('Get started', 'ጀምር')
                        : t('Save', 'አስቀምጥ'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
