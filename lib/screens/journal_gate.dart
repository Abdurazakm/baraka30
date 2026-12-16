import '../services/app_errors.dart';
import '../widgets/recovery.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/azan.dart';
import 'azkar_screen.dart' show words;

Future<bool> journalAuth(String title) async {
  try {
    return await AzanDevice.channel.invokeMethod<bool>('authenticate', title) ??
        false;
  } catch (_) {
    return false;
  }
}

class JournalGate extends StatefulWidget {
  final Widget child;
  const JournalGate({super.key, required this.child});
  @override
  State<JournalGate> createState() => _JournalGateState();
}

class _JournalGateState extends State<JournalGate>
    with WidgetsBindingObserver, RecoverableLoad {
  bool? locked;
  bool prompt = false;
  bool protected = false;
  bool hidden = false;
  int session = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadSafely(start);
  }

  Future<void> start() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    protected = p.getBool('private.journal') ?? false;
    if (protected) await secure(true);
    if (mounted) setState(() => locked = protected);
  }

  Future<void> secure(bool on) async {
    try {
      await AzanDevice.channel.invokeMethod<void>('secureJournal', on);
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!protected) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      if (!prompt) session++;
      if (locked == false) {
        Navigator.of(
          context,
        ).popUntil((r) => r == ModalRoute.of(context) || r.isFirst);
        setState(() {
          locked = true;
          hidden = true;
        });
      }
    }
    if (state == AppLifecycleState.resumed && hidden) {
      setState(() => hidden = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (protected) secure(false);
    super.dispose();
  }

  Future<void> unlock() async {
    if (prompt) return;
    final attempt = session;
    setState(() => prompt = true);
    final pass = await journalAuth(
      words(context, 'Unlock my journal', 'ማስታወሻ ክፈት'),
    );
    if (!mounted) return;
    setState(() {
      prompt = false;
      if (pass && attempt == session && !hidden) locked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (locked == false) return widget.child;
    return Scaffold(
      appBar: AppBar(),
      body:
          loadFailure ??
          Center(
            child: locked == null
                ? const CircularProgressIndicator()
                : FilledButton.icon(
                    onPressed: prompt ? null : unlock,
                    icon: const Icon(Icons.lock_open_outlined),
                    label: Text(
                      words(context, 'Unlock my journal', 'ማስታወሻ ክፈት'),
                    ),
                  ),
          ),
    );
  }
}

class JournalPrivacy extends StatefulWidget {
  const JournalPrivacy({super.key});
  @override
  State<JournalPrivacy> createState() => _JournalPrivacyState();
}

class _JournalPrivacyState extends State<JournalPrivacy> with RecoverableLoad {
  bool? enabled;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    loadPreferences((p) => enabled = p.getBool('private.journal') ?? false);
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    if (AzanDevice.supported && loadFailure != null) return loadFailure!;
    if (!AzanDevice.supported || enabled == null) {
      return const SizedBox.shrink();
    }
    return SwitchListTile(
      title: Text(t('Lock my journal', 'ማስታወሻዬን ቆልፍ')),
      subtitle: Text(
        t(
          'Android 10+ · Unlock with biometrics or phone credentials. Journal records are encrypted on this device.',
          'በስልክ የይለፍ ቃል ወይም በባዮሜትሪክ ይክፈቱ። መዝገቦች ተመስጥረው ይቀመጣሉ።',
        ),
      ),
      value: enabled!,
      onChanged: busy
          ? null
          : (v) async {
              setState(() => busy = true);
              var saved = false;
              try {
                final p = await SharedPreferences.getInstance();
                if (!context.mounted) return;
                final ok = await journalAuth(
                  t('Confirm journal privacy', 'የግል ቅንብር ያረጋግጡ'),
                );
                if (!context.mounted) return;
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        t(
                          'Unchanged. Check your phone screen lock or try again.',
                          'ቅንብሩ አልተቀየረም።',
                        ),
                      ),
                    ),
                  );
                  return;
                }
                try {
                  saved = await p.setBool('private.journal', v);
                  if (!saved) throw const SaveFailure();
                } finally {
                  // A failed preference write can leave a stale unlocked cache.
                  if (!saved) await p.reload();
                }
              } catch (_) {
                if (context.mounted) showProblem(context, AppProblem.storage);
                return;
              } finally {
                if (mounted) {
                  setState(() {
                    busy = false;
                    if (saved) enabled = v;
                  });
                }
              }
            },
    );
  }
}
