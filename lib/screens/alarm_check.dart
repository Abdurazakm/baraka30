import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import '../appearance.dart' show easyRead;
import 'package:flutter/material.dart';
import '../services/azan.dart';
import '../services/notification_service.dart';
import 'azkar_screen.dart' show words;

class AlarmCheck extends StatefulWidget {
  const AlarmCheck(this.options, {super.key});
  final AzanSettings options;
  @override
  State<AlarmCheck> createState() => _AlarmCheckState();
}

class _AlarmCheckState extends State<AlarmCheck> with WidgetsBindingObserver {
  Map<String, dynamic>? data;
  Timer? timer;
  String? message;
  bool working = false;
  String t(String a, String b) => words(context, a, b);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
    timer = Timer.periodic(const Duration(seconds: 10), (_) => refresh());
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> refresh() async {
    try {
      final result = await AzanDevice.channel.invokeMapMethod<String, dynamic>(
        'health',
      );
      if (mounted) setState(() => data = result ?? {});
    } catch (_) {
      if (mounted) setState(() => data = {});
    }
  }

  Future<void> run(String action, [Object? args]) async {
    if (working) return;
    setState(() {
      working = true;
      message = null;
    });
    try {
      if (action == 'permission') {
        await NotificationService.instance.requestAlarmNotificationAccess();
      } else {
        await AzanDevice.channel.invokeMethod<void>(action, args);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => message = t(
            'Could not complete this step. Check access and avoid testing near a scheduled call.',
            'ፈቃዱን ያረጋግጡ። በሰላት ሰዓት አቅራቢያ ሙከራ አያድርጉ።',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => working = false);
        await refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = data;
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final now = DateTime.now().millisecondsSinceEpoch;
    int time(String key) => m?[key] as int? ?? 0;
    String clock(int ms) => TimeOfDay.fromDateTime(
      DateTime.fromMillisecondsSinceEpoch(ms),
    ).format(context);
    final quiet = time('quiet') > now;
    final test = time('test') > now;
    final scheduled = time('next') > now;
    final ok =
        m?['exact'] == true &&
        m?['notify'] == true &&
        m?['sound'] == true &&
        !quiet;
    Widget check(String label, bool pass, String hint, String action) =>
        ListTile(
          leading: Icon(
            pass ? Icons.check_circle_outline : Icons.error_outline,
            color: pass ? color.primary : color.error,
          ),
          title: Text(label),
          subtitle: Text(hint),
          onTap: () => run(action),
          trailing: const Icon(Icons.open_in_new, size: 18),
        );
    return Scaffold(
      appBar: AppBar(title: Text(t('Alarm check', 'የማንቂያ ምርመራ'))),
      body: m == null
          ? const Center(child: CircularProgressIndicator())
          : m.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    t(
                      'Could not check alarm access. Try again or check your device settings.',
                      'የማንቂያ ፈቃድን ማረጋገጥ አልተቻለም። ቅንብሮችን ያረጋግጡ።',
                    ),
                    textAlign: TextAlign.center,
                  ),
                  TextButton(
                    onPressed: refresh,
                    child: Text(t('Retry checks', 'እንደገና ይሞክሩ')),
                  ),
                ],
              ),
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  Card(
                    color: color.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t('Next saved Azan', 'ቀጣይ አዛን'),
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            scheduled
                                ? "${m['name']} · ${m['clock']}"
                                : t('No full Azan scheduled', 'ሙሉ አዛን አልተመደበም'),
                            style: theme.textTheme.headlineSmall,
                          ),
                          if (scheduled)
                            Text(
                              t(
                                interfaceText(
                                  context,
                                  "Phone time · {v0} · {v1}",
                                  [
                                    MaterialLocalizations.of(
                                      context,
                                    ).formatMediumDate(
                                      DateTime.fromMillisecondsSinceEpoch(
                                        time("next"),
                                      ),
                                    ),
                                    clock(time("next")),
                                  ],
                                ),
                                'የስልክ ሰዓት · ${clock(time("next"))}',
                              ),
                            ),
                          Text(
                            !ok
                                ? t(
                                    'Sound or access needs attention.',
                                    'ድምፁን እና ፈቃዱን ያረጋግጡ።',
                                  )
                                : t(
                                    'Audio and alarm access available. Test actual delivery below.',
                                    'ድምፅና ማንቂያ ተፈቅደዋል። ከታች ይሞክሩ።',
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Card(
                    child: Column(
                      children: [
                        check(
                          t('Exact alarms', 'ትክክለኛ ማንቂያ'),
                          m['exact'] == true,
                          m['exact'] == true
                              ? t('Allowed', 'ተፈቅዷል')
                              : t('Allow alarms & reminders', 'ማንቂያ ይፍቀዱ'),
                          m['exact'] == true ? 'appSettings' : 'exact',
                        ),
                        check(
                          t('Notifications', 'ማሳወቂያዎች'),
                          m['notify'] == true && m['banner'] != false,
                          m['notify'] != true
                              ? t('Allow notifications', 'ማሳወቂያ ይፍቀዱ')
                              : m['banner'] == false
                              ? t('Banners may be hidden', 'ሊደበቅ ይችላል')
                              : t('Allowed', 'ተፈቅዷል'),
                          'notifications',
                        ),
                        if (m['notify'] == false)
                          TextButton(
                            onPressed: () => run('permission'),
                            child: Text(t('Request permission', 'ፈቃድ ይጠይቁ')),
                          ),
                        check(
                          t('Alarm sound', 'የማንቂያ ድምፅ'),
                          m['sound'] == true,
                          m['dnd'] == true
                              ? t('Do Not Disturb is on', 'አትረብሽ በርቷል')
                              : m['silent'] == true
                              ? t('Silent or vibrate mode', 'ጸጥታ ወይም ንዝረት')
                              : m['sound'] != true
                              ? t('Audio unavailable', 'ድምፅ የለም')
                              : t(
                                  interfaceText(context, "Volume {v0} / {v1}", [
                                    m['volume'],
                                    m['maxVolume'],
                                  ]),
                                  "ድምፅ ${m['volume']} / ${m['maxVolume']}",
                                ),
                          'soundSettings',
                        ),
                        check(
                          t('Background & battery', 'ባትሪ እና የጀርባ አገልግሎት'),
                          m['restricted'] != true && m['battery'] != true,
                          m['restricted'] == true
                              ? t(
                                  'Background activity restricted',
                                  'የጀርባ አገልግሎት ታግዷል',
                                )
                              : m['battery'] == true
                              ? t('Battery saver is on', 'ባትሪ ቆጣቢ በርቷል')
                              : t(
                                  'No system restriction detected',
                                  'እገዳ አልተገኘም',
                                ),
                          'appSettings',
                        ),
                        if (widget.options.popup || m['popup'] == true)
                          check(
                            t('Lock screen', 'የተቆለፈ ማያ'),
                            m['screen'] == true,
                            m['screen'] == true
                                ? t('Allowed', 'ተፈቅዷል')
                                : t('Allow full-screen alerts', 'ሙሉ ማያ ይፍቀዱ'),
                            m['screen'] == true ? 'appSettings' : 'screen',
                          ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    value: quiet,
                    onChanged: working ? null : (v) => run('quiet', v ? 30 : 0),
                    title: Text(t('Mosque mode', 'የመስጂድ ሁኔታ')),
                    subtitle: Text(
                      quiet
                          ? t(
                              interfaceText(context, "Azan paused until {v0}", [
                                clock(time("quiet")),
                              ]),
                              'አዛን እስከ ${clock(time("quiet"))} ቆሟል',
                            )
                          : t(
                              'Pause full Azan for 30 minutes. Other notifications stay unchanged.',
                              'ሙሉ አዛን ለ30 ደቂቃ ያቁሙ። ሌሎች ማሳወቂያዎች አይቀየሩም።',
                            ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    t(
                      'The test uses the selected recording for other prayers and your current volume. Lock your phone after starting. It does not save changes.',
                      'ሙከራው የተመረጠውን ድምፅ ይጠቀማል። ከጀመሩ በኋላ ስልክዎን ይቆልፉ።',
                    ),
                  ),
                  if (message != null)
                    Text(message!, style: TextStyle(color: color.error)),
                  if (time('lastTest') > 0)
                    Text(
                      t(
                        interfaceText(
                          context,
                          "Last test received by Android at {v0}",
                          [clock(time("lastTest"))],
                        ),
                        'የመጨረሻ ሙከራ · ${clock(time("lastTest"))}',
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: working
                        ? null
                        : test
                        ? () => run('cancelTest')
                        : !ok
                        ? null
                        : () => run('test', {
                            ...widget.options.options,
                            'reduced': easyRead.value,
                            'am': t('en', 'am') == 'am',
                          }),
                    icon: Icon(test ? Icons.cancel_outlined : Icons.alarm),
                    label: Text(
                      test
                          ? t(
                              interfaceText(context, "Cancel test · {v0}", [
                                clock(time("test")),
                              ]),
                              'ሙከራ ይሰርዙ',
                            )
                          : t('Test in one minute', 'ከአንድ ደቂቃ በኋላ ይሞክሩ'),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
