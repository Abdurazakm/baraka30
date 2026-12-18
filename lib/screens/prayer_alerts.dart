import 'package:baraka30/services/content_store.dart';
import 'package:baraka30/services/interface_text.dart';
import '../services/app_language.dart';
import 'package:flutter/material.dart';
import 'alarm_check.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/azan.dart';
import '../services/notification_service.dart';
import '../services/prayer_schedule.dart';
import '../services/places.dart';
import 'azkar_screen.dart';
import 'setup_screen.dart' show choosePrayerLocation;
import '../services/prayer_location.dart';

class PrayerAlerts extends StatefulWidget {
  final SharedPreferences prefs;
  final bool firstSetup;
  const PrayerAlerts(this.prefs, {super.key, this.firstSetup = false});
  @override
  State<PrayerAlerts> createState() => _PrayerAlerts();
}

class _PrayerAlerts extends State<PrayerAlerts> with WidgetsBindingObserver {
  late final enabled = (widget.prefs.getStringList('prayer.alerts') ?? [])
      .toSet();
  late final azan = AzanSettings.from(widget.prefs);
  late int early = widget.prefs.getInt('prayer.early') ?? 0;
  Map<String, bool> status = {};
  bool busy = false;
  bool daily = true, dhikr = true, reciteDhikr = true;
  bool get offerDefaults =>
      widget.firstSetup &&
      android &&
      !widget.prefs.containsKey(NotificationService.defaultsKey);
  String? error;
  String t(String en, String am) => words(context, en, am);
  bool get android => AzanDevice.supported;

  @override
  void initState() {
    super.initState();
    if (widget.firstSetup && !widget.prefs.containsKey('prayer.alerts')) {
      enabled.addAll(prayerKeys);
      if (android) azan.full.addAll(prayerKeys);
    }
    WidgetsBinding.instance.addObserver(this);
    PrayerLocation.of(widget.prefs).addListener(locationChanged);
    check();
  }

  void locationChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PrayerLocation.of(widget.prefs).removeListener(locationChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) check();
  }

  Future<void> check() async {
    if (!android) return;
    try {
      final result = await AzanDevice.status();
      if (mounted) setState(() => status = result);
    } catch (_) {
      /* A non-Android test host may have no alarm channel. */
    }
  }

  Future<void> action(Future<void> Function() run) async {
    try {
      await run();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Unavailable. Check Android settings or select another audio file.',
                'የአንድሮይድ ቅንብሮችን ወይም ፋይሉን ያረጋግጡ።',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> save() async {
    final requestedScreen = android && azan.full.isNotEmpty && azan.popup;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (android && azan.full.contains('fajr')) {
        await ContentStore.azan(azan.fajr);
      }
      if (android && azan.full.any((key) => key != 'fajr')) {
        await ContentStore.azan(azan.voice);
      }
      if (offerDefaults) {
        await NotificationService.instance.configureDefaults(
          widget.prefs,
          dhikr: dhikr,
          reciteDhikr: reciteDhikr,
          daily: daily,
        );
      }
      await NotificationService.instance.setPrayerAlerts(
        widget.prefs,
        enabled.toList(),
        early,
        settings: azan,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            enabled.isEmpty
                ? t('Prayer alerts off', 'ማሳወቂያዎች ጠፍተዋል')
                : requestedScreen && !azan.popup
                ? interfaceText(
                    context,
                    'Azan saved. Full-screen access is off.',
                  )
                : t('Prayer alerts saved', 'ማሳወቂያዎች ተቀምጠዋል'),
          ),
        ),
      );
      Navigator.pop(context);
    } catch (failure) {
      await check();
      if (mounted) {
        setState(
          () => error =
              failure is AlarmAccessDenied ||
                  (azan.full.isNotEmpty &&
                      status['exact'] == false &&
                      status['notify'] == true)
              ? t(
                  'Allow alarms & reminders or choose notification only.',
                  'ማንቂያዎችን ይፍቀዱ ወይም ማሳወቂያ ብቻ ይምረጡ።',
                )
              : t(
                  'Could not save. Check notification access, alarm access and location.',
                  'የማሳወቂያና የማንቂያ ፈቃድ እና ቦታዎን ያረጋግጡ።',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  int modeFor(String key) => azan.full.contains(key)
      ? 2
      : enabled.contains(key)
      ? 1
      : 0;

  Future<void> mode(String? key, String name) async {
    final result = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: Theme.of(sheet).textTheme.titleLarge),
              for (final (value, icon, label) in [
                if (android)
                  (2, Icons.volume_up_outlined, t('Full Azan', 'ሙሉ አዛን')),
                (
                  1,
                  Icons.notifications_outlined,
                  t('Notification only', 'ማሳወቂያ ብቻ'),
                ),
                (0, Icons.notifications_off_outlined, t('Off', 'ዝግ')),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  selected: key == null
                      ? prayerKeys.every((k) => modeFor(k) == value)
                      : modeFor(key) == value,
                  onTap: () => Navigator.pop(sheet, value),
                ),
            ],
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      error = null;
      for (final k in key == null ? prayerKeys : [key]) {
        if (result == 0) {
          enabled.remove(k);
        } else {
          enabled.add(k);
        }
        if (result == 2) {
          azan.full.add(k);
        } else {
          azan.full.remove(k);
        }
      }
    });
  }

  String recording(String id) => switch (id) {
    'first' => 'Ahmed Khalaf · 1',
    'second' => 'Ahmed Khalaf · 2',
    'dawn' => t('Ahmed Khalaf · Fajr', 'Ahmed Khalaf · ፈጅር'),
    'madinah' => interfaceText(context, 'Madinah · Al-Masjid an-Nabawi'),
    'malmo' => 'Besim Azemi · Malmö',
    _ => t('Your recording', 'የእርስዎ ድምፅ'),
  };

  Future<void> choose(bool dawn) async {
    final current = dawn ? azan.fajr : azan.voice;
    final result = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dawn ? t('Fajr recording', 'የፈጅር አዛን') : t('Muezzin', 'ሙአዚን'),
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              for (final id
                  in dawn ? ['dawn', 'malmo'] : ['first', 'second', 'madinah'])
                ListTile(
                  leading: IconButton.filledTonal(
                    tooltip: interfaceText(context, 'Preview {v0}', [
                      recording(id),
                    ]),
                    icon: const Icon(Icons.play_arrow_rounded),
                    onPressed: () => action(
                      () => AzanDevice.preview(
                        AzanSettings(
                          {},
                          voice: dawn ? azan.voice : id,
                          fajr: dawn ? id : azan.fajr,
                          volume: azan.volume,
                          fade: azan.fade,
                        ),
                        dawn,
                        t('en', 'am') == 'am',
                      ),
                    ),
                  ),
                  title: Text(recording(id)),
                  selected: current == id,
                  trailing: current == id ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(sheet, id),
                ),
              ListTile(
                leading: const Icon(Icons.audio_file_outlined),
                title: Text(
                  t('Choose a recording on this phone', 'ከስልክዎ ይምረጡ'),
                ),
                subtitle: Text(
                  dawn
                      ? t(
                          'Use a trusted Fajr call. Preview before saving.',
                          'የፈጅር አዛን ይምረጡ።',
                        )
                      : t(
                          'Choose a trusted Azan up to 10 minutes. Keep the file on this phone.',
                          'እስከ 10 ደቂቃ የሚቆይ አዛን ይምረጡ።',
                        ),
                ),
                onTap: () => Navigator.pop(sheet, 'pick'),
              ),
            ],
          ),
        ),
      ),
    );
    if (result == null || !mounted) return;
    final id = result == 'pick' ? await AzanDevice.choose() : result;
    if (id != null && mounted) {
      setState(() {
        if (dawn) {
          azan.fajr = id;
        } else {
          azan.voice = id;
        }
      });
    }
  }

  Widget voice(bool dawn) {
    final label = dawn ? t('Fajr', 'ፈጅር') : t('Other prayers', 'ሌሎች ሰላቶች');
    return ListTile(
      title: Text(label),
      subtitle: Text(recording(dawn ? azan.fajr : azan.voice)),
      onTap: () => action(() => choose(dawn)),
      leading: IconButton.filledTonal(
        tooltip: t(
          interfaceText(context, "Preview {v0}", [label]),
          'ያዳምጡ $label',
        ),
        onPressed: () =>
            action(() => AzanDevice.preview(azan, dawn, t('en', 'am') == 'am')),
        icon: const Icon(Icons.play_arrow_rounded),
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }

  Widget access(String key, String text) => ListTile(
    title: Text(text),
    leading: const Icon(Icons.settings_outlined),
    trailing: const Icon(Icons.open_in_new),
    onTap: () => action(() => AzanDevice.settings(key)),
  );

  Future<void> selectCity() async {
    if (await choosePrayerLocation(context, widget.prefs) && mounted) {
      setState(() => error = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final city = p.getString('prayer.city');
    final local = prayerClock(DateTime.now(), city);
    final place = selectedPlace(p);
    final times = place == null
        ? null
        : calculate(
            place,
            local,
            p.getBool('prayer.hanafi') ?? false,
            method: prayerMethod(p),
          );
    final prayers = times == null
        ? <DateTime>[]
        : schedule(times).values.toList();
    final names = AppStrings.of(context).language.prayerNames;
    final days = AppStrings.of(context).language.weekdays;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Widget heading(String label) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 4),
      child: Text(label, style: theme.textTheme.titleMedium),
    );
    final full = android && azan.full.isNotEmpty;
    final screenSwitch = SwitchListTile(
      value: azan.popup,
      onChanged: (v) => setState(() => azan.popup = v),
      title: Text(t('Full screen when locked', 'ሲቆለፍ ሙሉ ማያ')),
      subtitle: Text(
        t(
          'Shows the prayer name and time. While unlocked, Android may show a banner. Tap it to open the prayer screen.',
          'ስልኩ ሲቆለፍ የሰላት ስምና ሰዓት ያሳያል።',
        ),
      ),
    );
    final valid = enabled.isEmpty || (times != null && azan.days != 0);
    final needsCity = widget.firstSetup && place == null && enabled.isNotEmpty;
    final all = interfaceText(context, 'All prayers');
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t('Azan alerts', 'የአዛን ማሳወቂያዎች')),
          actions: [
            if (widget.firstSetup)
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: Text(t('Skip', 'ዝለል')),
              ),
          ],
        ),
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      colors: [Color(0xff142b60), Color(0xff275a95)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            color: Color(0xffffdb9c),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              place == null
                                  ? t('Set your location', 'ቦታዎን ይምረጡ')
                                  : city ??
                                        (PrayerLocation.of(p).status ==
                                                LocationStatus.ready
                                            ? t('Current location', 'ያሉበት ቦታ')
                                            : t(
                                                'Last GPS location',
                                                'የመጨረሻ GPS ቦታ',
                                              )),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        interfaceText(context, methods[prayerMethod(p)]!),
                        style: const TextStyle(color: Color(0xffd5eaff)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        t(
                          interfaceText(
                            context,
                            "{v0} of 5 alerts  ·  {v1} full Azan",
                            [enabled.length, azan.full.length],
                          ),
                          '${enabled.length} ከ5 ማሳወቂያዎች · ${azan.full.length} ሙሉ አዛን',
                        ),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (widget.firstSetup && enabled.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          interfaceText(
                            context,
                            full
                                ? 'Allow notifications and alarms to hear the full Azan. You can change this later in Azan alerts.'
                                : 'Allow notifications for prayer reminders. You can change this later in Azan alerts.',
                          ),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.firstSetup && full) Card(child: screenSwitch),
                if (offerDefaults) ...[
                  SwitchListTile(
                    title: Text(t('Perpetual Dhikr', 'ቀጣይ ዚክር')),
                    subtitle: Text(
                      t(
                        'Hourly from 7 am until 10 pm',
                        'ከጠዋቱ 7 እስከ ማታ 10 በየሰዓቱ',
                      ),
                    ),
                    value: dhikr,
                    onChanged: busy ? null : (v) => setState(() => dhikr = v),
                  ),
                  if (dhikr)
                    SwitchListTile(
                      secondary: const Icon(Icons.volume_up_outlined),
                      title: Text(
                        t('Recite each Dhikr', 'እያንዳንዱን ዚክር በድምፅ አሰማ'),
                      ),
                      subtitle: Text(
                        t(
                          'Play the matching recording with a banner or lock-screen notification. Personal phrases have no recording.',
                          'ስልኩ ተቆልፎም ዚክሩን በማሳወቂያ ያሳዩና ቅጂውን ያጫውቱ። የግል ዚክሮች ቅጂ የላቸውም።',
                        ),
                      ),
                      value: reciteDhikr,
                      onChanged: busy
                          ? null
                          : (v) => setState(() => reciteDhikr = v),
                    ),
                  SwitchListTile(
                    title: Text(
                      t('Daily and weekly reminders', 'ዕለታዊና ሳምንታዊ ማሳሰቢያዎች'),
                    ),
                    subtitle: Text(
                      t(
                        'Azkar, Quran reading and listening, Seerah, fasting and Friday Al-Kahf. Change times in Daily reminders.',
                        'አዝካር፣ ቁርአን፣ ሲራ፣ ጾም እና የጁምዓ አልካህፍ።',
                      ),
                    ),
                    value: daily,
                    onChanged: busy ? null : (v) => setState(() => daily = v),
                  ),
                ],
                if (android && !widget.firstSetup)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.alarm_on_outlined),
                      title: Text(t('Alarm check', 'የማንቂያ ምርመራ')),
                      subtitle: Text(
                        t(
                          'Test in one minute · Mosque mode',
                          'የአንድ ደቂቃ ሙከራ · የመስጂድ ሁኔታ',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => AlarmCheck(azan)),
                        );
                        if (mounted) await check();
                      },
                    ),
                  ),
                heading(
                  t('Choose an alert for each prayer', 'ለእያንዳንዱ ሰላት ይምረጡ'),
                ),
                Card(
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.tune_rounded),
                        title: Text(all),
                        trailing: const Icon(Icons.expand_more),
                        onTap: () => mode(null, all),
                      ),
                      const Divider(height: 1),
                      for (final (i, key) in prayerKeys.indexed)
                        ListTile(
                          onTap: () => mode(key, names[i]),
                          leading: Icon(
                            azan.full.contains(key)
                                ? Icons.volume_up_outlined
                                : enabled.contains(key)
                                ? Icons.notifications_active_outlined
                                : Icons.notifications_off_outlined,
                            color: enabled.contains(key)
                                ? colors.primary
                                : colors.onSurfaceVariant,
                          ),
                          title: Text(
                            names[i],
                            style: theme.textTheme.titleMedium,
                          ),
                          subtitle: Text(
                            azan.full.contains(key)
                                ? t('Full Azan', 'ሙሉ አዛን')
                                : enabled.contains(key)
                                ? t('Notification only', 'ማሳወቂያ ብቻ')
                                : t('Off', 'ዝግ'),
                          ),
                          trailing: prayers.isEmpty
                              ? null
                              : Text(
                                  TimeOfDay.fromDateTime(
                                    prayerClock(prayers[i], city),
                                  ).format(context),
                                ),
                        ),
                    ],
                  ),
                ),
                if (android) ...[
                  heading(t('Muezzin & sound', 'ሙአዚን እና ድምፅ')),
                  SwitchListTile(
                    title: Text(t('Gentle start', 'ቀስ ብሎ ይጀምር')),
                    subtitle: Text(
                      t(
                        'Raise the volume gradually over 10 seconds.',
                        'ድምፁ በ10 ሰከንድ ቀስ ብሎ ይጨምራል።',
                      ),
                    ),
                    value: azan.fade,
                    onChanged: (v) => setState(() => azan.fade = v),
                  ),
                  Card(
                    child: Column(
                      children: [
                        voice(false),
                        voice(true),
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                          child: Text(
                            t(
                              interfaceText(
                                context,
                                "Volume · {v0}% of alarm volume",
                                [azan.volume],
                              ),
                              'ድምፅ · ${azan.volume}%',
                            ),
                          ),
                        ),
                        Slider(
                          min: 10,
                          max: 100,
                          divisions: 9,
                          value: azan.volume.toDouble(),
                          label: '${azan.volume}%',
                          onChanged: (v) =>
                              setState(() => azan.volume = v.round()),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Text(
                            t(
                              'Tap a voice to change it. Play to test the sound and screen. Silent mode and Do Not Disturb mute the call.',
                              'ድምፅ ለመቀየር ይንኩ። በጸጥታ ሁኔታ አዛን አይሰማም።',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (full) ...[
                    heading(t('Alarm access', 'የማንቂያ ፈቃድ')),
                    Card(
                      child: Column(
                        children: [
                          if (status['exact'] != true)
                            access(
                              'exact',
                              t('Allow alarms & reminders', 'ማንቂያዎችን ይፍቀዱ'),
                            ),
                          if (status['sound'] == false)
                            ListTile(
                              leading: const Icon(Icons.volume_off_outlined),
                              title: Text(
                                t(
                                  'Audio is currently muted or unavailable',
                                  'ድምፅ አይገኝም',
                                ),
                              ),
                            ),
                          if (!widget.firstSetup) screenSwitch,
                          if (azan.popup && status['screen'] != true)
                            access(
                              'screen',
                              t('Allow full-screen alerts', 'ሙሉ ማያ ይፍቀዱ'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
                if (android && enabled.isNotEmpty && status['notify'] == false)
                  access(
                    'notifications',
                    t('Check notification access', 'የማሳወቂያ ፈቃድ'),
                  ),
                heading(t('Repeat & reminders', 'ቀናት እና ማስታወሻዎች')),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final (index, day) in days.indexed)
                              FilterChip(
                                label: Text(day),
                                selected: azan.days & (1 << index) != 0,
                                onSelected: (_) =>
                                    setState(() => azan.days ^= 1 << index),
                              ),
                          ],
                        ),
                        if (azan.days == 0)
                          Text(
                            t('Choose at least one day', 'ቢያንስ አንድ ቀን ይምረጡ'),
                            style: TextStyle(color: colors.error),
                          ),
                        const SizedBox(height: 14),
                        DropdownButtonFormField<int>(
                          initialValue: early,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: t('Notification time', 'የማሳወቂያ ሰዓት'),
                          ),
                          items: [
                            for (final n in prayerLeadMinutes)
                              DropdownMenuItem(
                                value: n,
                                child: Text(
                                  n == 0
                                      ? t('At prayer time', 'በሰላት ሰዓት')
                                      : t(
                                          interfaceText(
                                            context,
                                            "{v0} minutes before",
                                            [n],
                                          ),
                                          'ከ$n ደቂቃ በፊት',
                                        ),
                                ),
                              ),
                          ],
                          onChanged: (value) => setState(() => early = value!),
                        ),
                        const SizedBox(height: 12),
                        if (android &&
                            (early > 0 ||
                                enabled.length > azan.full.length)) ...[
                          DropdownButtonFormField<PrayerTone>(
                            initialValue: azan.tone,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: interfaceText(
                                context,
                                'Reminder sound',
                              ),
                            ),
                            items: [
                              for (final tone in PrayerTone.values)
                                DropdownMenuItem(
                                  value: tone,
                                  child: Text(
                                    interfaceText(context, switch (tone) {
                                      PrayerTone.device => 'Device default',
                                      PrayerTone.chime => 'Soft chime',
                                      PrayerTone.vibrate => 'Vibrate only',
                                      PrayerTone.silent => 'Silent',
                                    }),
                                  ),
                                ),
                            ],
                            onChanged: (tone) =>
                                setState(() => azan.tone = tone!),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (full)
                          Text(
                            t(
                              'Full Azan plays at prayer time. Early reminders are separate. Reopen within 30 days to renew alarms.',
                              'ሙሉ አዛን በሰላት ሰዓት ይሰማል። በ30 ቀናት ውስጥ መተግበሪያውን ይክፈቱ።',
                            ),
                          ),
                        Text(
                          t(
                            'Standard reminders may arrive late. Reopen weekly to renew them. Check prayer times with your mosque.',
                            'ማሳወቂያዎች ሊዘገዩ ይችላሉ። በየሳምንቱ መተግበሪያውን ይክፈቱ።',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (android)
                  ExpansionTile(
                    title: Text(t('Recording credits', 'የድምፅ ምንጭ')),
                    children: const [
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: SelectableText(
                          'Ahmed Khalaf · Developer Athan 1, 2 and 3 Fajr · Unmodified\nhttps://github.com/nandxorandor/Athan\nCC BY 4.0 · https://creativecommons.org/licenses/by/4.0/\n\n'
                          'ejaz215 · 33937 call-to-prayer-from-the-prophet-s-mo · Madinah\nhttps://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg\n\n'
                          'Islamic Center Malmö · Besim Azemi · Eid al-Fitr Fajr azan at Malmö Mosque · 19 August 2012\nhttps://commons.wikimedia.org/wiki/File:Eid_al-Fitr_Fajr_azan_at_Malmö_Mosque_-_19_August_2012.webm\n\n'
                          'Madinah & Malmö · Audio excerpts, level adjusted and converted to MP3 · CC BY 3.0 · https://creativecommons.org/licenses/by/3.0/\nIndependent review pending',
                        ),
                      ),
                    ],
                  ),
                if (times == null)
                  Text(
                    t(
                      'Check your prayer location and calculation settings.',
                      'የስሌት ቅንብሮችን ያረጋግጡ።',
                    ),
                  ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (error != null)
                  Text(error!, style: TextStyle(color: colors.error)),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: busy
                        ? null
                        : needsCity
                        ? selectCity
                        : !valid
                        ? null
                        : save,
                    icon: Icon(needsCity ? Icons.location_city : Icons.check),
                    label: Text(
                      busy
                          ? t('Saving…', 'በመቀመጥ ላይ…')
                          : needsCity
                          ? t('Set your location', 'ቦታዎን ይምረጡ')
                          : widget.firstSetup &&
                                (enabled.isNotEmpty ||
                                    offerDefaults && (dhikr || daily))
                          ? interfaceText(context, 'Allow and save')
                          : t('Save alerts', 'አስቀምጥ'),
                    ),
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
