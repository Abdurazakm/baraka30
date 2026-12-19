import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'dart:convert';
import '../services/reading_privacy.dart';
import '../features/khatmah/store.dart';
import '../features/library/store.dart';
import '../features/streak/store.dart';
import 'journal_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../features/adhkar/data/library.dart';
import '../services/reading_archive.dart';
import 'azkar_screen.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _Backup();
}

class _Backup extends State<BackupScreen> with RecoverableLoad {
  static const channel = MethodChannel('baraka30/backup');
  final password = TextEditingController(), confirm = TextEditingController();
  bool busy = false, restore = false;
  String status = '';
  String? last;
  SharedPreferences? storage;
  bool encrypted = true;
  String t(String en, String am) => words(context, en, am);

  @override
  void initState() {
    super.initState();
    loadPreferences((p) {
      storage = p;
      last = p.getString('backup.last');
    });
  }

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> run({String? snapshot}) async {
    if (snapshot == null &&
        encrypted &&
        (password.text.trim().length < 12 ||
            password.text.length > 256 ||
            (!restore && password.text != confirm.text))) {
      setState(
        () => status = restore
            ? t('Enter the original passphrase.', 'ዋናውን የይለፍ ቃል ያስገቡ።')
            : t(
                'Use 12–256 characters. Both copies must match.',
                'ከ12 እስከ 256 ቁምፊዎች ይጠቀሙ። ሁለቱ መመሳሰል አለባቸው።',
              ),
      );
      return;
    }
    var committed = false;
    setState(() {
      busy = true;
      status = '';
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      if (prefs.getBool('private.journal') == true &&
          !await journalAuth('Unlock reading backup')) {
        if (!mounted) return;
        status = t('Unlock required', 'መክፈት ያስፈልጋል');
        return;
      }
      if (!mounted) return;
      final records = ReadingArchive.snapshot(prefs);
      if (snapshot == null && !restore && records.isEmpty) {
        status = t(
          'No reading data to export yet.',
          'እስካሁን የሚላክ የንባብ መረጃ የለም።',
        );
        return;
      }
      final result = snapshot != null
          ? prefs.getString(snapshot)
          : await channel.invokeMethod<String>(restore ? 'import' : 'export', {
              'password': encrypted ? password.text : '',
              'plain': !encrypted,
              if (!restore) 'data': ReadingArchive.encode(records),
            });
      if (!mounted) return;
      if (result == null) {
        if (snapshot != null) {
          status = t(
            'This copy is no longer available. Choose another backup.',
            'ይህ ቅጂ አይገኝም። ሌላ ቅጂ ይምረጡ።',
          );
        }
        return;
      }
      if (!restore && snapshot == null) {
        committed = true;
        last = DateTime.now().toString().split('.').first;
        await prefs.setString('backup.last', last!);
        if (!mounted) return;
        status = encrypted
            ? t(
                'Encrypted file written. Keep the passphrase separately.',
                'የተመሰጠረው ፋይል ተቀምጧል። የይለፍ ቃሉን ለብቻ ያስቀምጡ።',
              )
            : t(
                'Backup saved. Keep this file private.',
                'መጠባበቂያ ቅጂው ተቀምጧል። ፋይሉን በግል ያስቀምጡ።',
              );
        if (ReadingArchive.unreadable(prefs).isNotEmpty) {
          status =
              '$status ${interfaceText(context, 'Some Islamic Library or streak records could not be read and are not in this backup.')}';
        }
        return;
      }
      final chapters = (await AdhkarRepository.load()).categories;
      final incoming = ReadingArchive.parse(
        result,
        {
          for (final s in Quran.getQuranVerses().entries)
            for (final a in s.value.keys) '${s.key}:$a',
        },
        {
          for (final c in chapters)
            for (final e in c.entries) e.id,
        },
      );
      if (!mounted) return;
      if (incoming.isEmpty) {
        status = t('This backup is empty.', 'ይህ ቅጂ ባዶ ነው።');
        return;
      }
      final replace = jsonDecode(result)['format'] == 'baraka30-reading-2';
      final conflicts = incoming.keys.where(records.containsKey).length;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(t('Restore reading backup?', 'የንባብ መጠባበቂያው ይመለስ?')),
          content: Text(
            [
              '${incoming.length} records · $conflicts matching keys',
              'Journal days · ${incoming.keys.where(ReadingArchive.journal.hasMatch).length}',
              'Reflections · ${incoming.keys.where(ReadingArchive.reflection.hasMatch).length}',
              'Monthly pages · ${(incoming["quran_pages_read_month"] as List?)?.length ?? 0}',
              replace
                  ? t(
                      'Restoring replaces matching entries and the active plan. Other journal entries are kept. Check the date before continuing.',
                      'ተመሳሳይ መዝገቦችና ንቁው ዕቅድ ይተካሉ። ሌሎች ማስታወሻዎች ይቀራሉ። ከመቀጠልዎ በፊት ቀኑን ይፈትሹ።',
                    )
                  : t(
                      'Older backup. New entries are added and existing notes are kept.',
                      'የቆየ ቅጂ። አዳዲስ መዝገቦች ይታከላሉ፣ ነባር ማስታወሻዎች ይቀራሉ።',
                    ),
              if (incoming.containsKey('quran_progress_date'))
                'Reading date · ${incoming["quran_progress_date"]}',
            ].join('\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Cancel', 'ሰርዝ')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Restore backup', 'መጠባበቂያውን መልስ')),
            ),
          ],
        ),
      );
      if (ok == true && mounted) {
        // Capture reminder consent from this device before replacing the plan.
        final store = KhatmahStore(prefs);
        await ReadingArchive.merge(prefs, incoming, replace: replace);
        committed = true;
        if (incoming.containsKey(KhatmahStore.key) ||
            incoming.containsKey(KhatmahStore.historyKey) ||
            incoming.containsKey('plan.start')) {
          await store.reloadAfterRestore();
        }
        LibraryShelf(prefs).reloadAfterRestore();
        await StreakStore(prefs).reloadAfterRestore();
        final history = prefs.getStringList('backup.history') ?? [];
        await prefs.setStringList('backup.history', [
          '${DateTime.now().toString().split(".").first} · ${incoming.length}',
          ...history.take(9),
        ]);
        if (!mounted) return;
        status = t(
          'Restored. Reopen the app to refresh open readers.',
          'ተመልሷል። ለማደስ መተግበሪያውን እንደገና ይክፈቱ።',
        );
      }
    } catch (error) {
      if (!mounted) return;
      final importing = restore || snapshot != null;
      if (committed) {
        status = importing
            ? t(
                'Your data was restored, but the app could not refresh. Reopen the app before continuing.',
                'መረጃዎ ተመልሷል። መተግበሪያውን እንደገና ይክፈቱ።',
              )
            : t(
                'The file was saved, but the backup date could not be recorded.',
                'ፋይሉ ተቀምጧል። ቀኑን መመዝገብ አልተቻለም።',
              );
      } else if (error is FormatException || error is TypeError) {
        status = t(
          'This backup is incomplete or unreadable. Choose a different copy.',
          'ቅጂውን ማንበብ አልተቻለም። ሌላ ቅጂ ይምረጡ።',
        );
      } else if (error is MissingPluginException ||
          (error is PlatformException && error.code == 'unavailable')) {
        status = t(
          'File backup is unavailable on this device.',
          'በዚህ መሣሪያ ላይ ቅጂ ማስቀመጥ አይቻልም።',
        );
      } else if (importing &&
          encrypted &&
          snapshot == null &&
          error is PlatformException) {
        status = t(
          'Could not open the backup. Check the file and original passphrase, then try again.',
          'ፋይሉንና ዋናውን የይለፍ ቃል ያረጋግጡ።',
        );
      } else {
        status = t(
          'Could not finish. Check file access and available storage, then try again.',
          'የፋይሉን ፈቃድና ነፃ ቦታ ያረጋግጡና ደግመው ይሞክሩ።',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          password.clear();
          confirm.clear();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(words(context, 'Reading backup', 'የንባብ መጠባበቂያ')),
    ),
    body:
        loadFailure ??
        SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('${t("Last backup", "የመጨረሻ መጠባበቂያ")} · ${last ?? "—"}'),
              SwitchListTile(
                title: Text(t('Encrypt backup', 'መጠባበቂያውን ያመስጥሩ')),
                subtitle: Text(
                  encrypted
                      ? t(
                          'Android 8+ · Password-protected backup',
                          'Android 8+ · በይለፍ ቃል የተጠበቀ ቅጂ',
                        )
                      : t(
                          'No password. Anyone with this file can read your private records.',
                          'ያልተመሰጠረ ቅጂ። ፋይሉን ያገኘ ሰው የግል መዝገብዎን ማንበብ ይችላል።',
                        ),
                ),
                value: encrypted,
                onChanged: busy
                    ? null
                    : (v) => setState(() {
                        encrypted = v;
                        password.clear();
                        confirm.clear();
                        status = '';
                      }),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Includes Khatmah plans, reading history, streaks, journals, charity and group records, notes, bookmarks and study progress. Location and downloads stay on this device.',
                  'የኸትማ ዕቅድ፣ የንባብ ታሪክና ተከታታይ ቀናት፣ ማስታወሻዎች፣ የምጽዋትና የቡድን መዝገብ፣ ዕልባቶችና የጥናት ሂደት ይካተታሉ። አካባቢና የወረዱ ፋይሎች በመሣሪያው ላይ ይቀራሉ።',
                ),
              ),
              const SizedBox(height: 12),
              if (encrypted)
                Text(
                  t(
                    'Choose a trusted folder in the Android file picker. A lost passphrase cannot be recovered. This protects the exported file only. Use test data during preview.',
                    'የሚያምኑትን አቃፊ ይምረጡ። የጠፋ የይለፍ ቃል አይመለስም። ጥበቃው ለተላከው ፋይል ብቻ ነው። የሙከራ መረጃ ይጠቀሙ።',
                  ),
                ),
              const SizedBox(height: 20),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: false, label: Text(t('Export', 'አውጣ'))),
                  ButtonSegment(value: true, label: Text(t('Restore', 'መልስ'))),
                ],
                selected: {restore},
                onSelectionChanged: busy
                    ? null
                    : (v) => setState(() {
                        restore = v.single;
                        status = '';
                        password.clear();
                        confirm.clear();
                      }),
              ),
              if (encrypted)
                for (final x in [password, if (!restore) confirm])
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: TextField(
                      controller: x,
                      enabled: !busy,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      enableIMEPersonalizedLearning: false,
                      decoration: InputDecoration(
                        labelText: x == password
                            ? t('Passphrase', 'የይለፍ ቃል')
                            : t('Confirm passphrase', 'የይለፍ ቃል ያረጋግጡ'),
                      ),
                    ),
                  ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: busy ? null : run,
                child: Text(
                  restore
                      ? t('Choose file and preview', 'ፋይል መርጠው ይመልከቱ')
                      : t('Choose where to save', 'የማስቀመጫ ቦታ ይምረጡ'),
                ),
              ),
              if (busy) const LinearProgressIndicator(),
              if (status.isNotEmpty)
                Semantics(liveRegion: true, child: Text(status)),
              if (storage case final p?) ...[
                const Divider(height: 32),
                SwitchListTile(
                  title: Text(t('Daily encrypted backups', 'ዕለታዊ የተመሰጠረ ቅጂ')),
                  subtitle: Text(
                    t(
                      'On app open or close, at most once a day. Last three copies on this phone. Uninstalling removes them.',
                      'መተግበሪያውን ሲከፍቱ ወይም ሲዘጉ በቀን አንዴ። ሦስት ቅጂዎች በስልኩ ላይ ይቆያሉ።',
                    ),
                  ),
                  value: p.getBool('backup.auto') ?? false,
                  onChanged: busy
                      ? null
                      : (v) async {
                          await p.setBool('backup.auto', v);
                          if (v) await ReadingSnapshots.save(p);
                          if (mounted) setState(() {});
                        },
                ),
                if (p.getBool('backup.failed') == true)
                  Text(
                    interfaceText(
                      context,
                      "Backup failed. Check available storage.",
                    ),
                  ),
                for (final key in ReadingSnapshots.history(p))
                  ListTile(
                    leading: const Icon(Icons.restore),
                    title: Text(
                      DateTime.fromMillisecondsSinceEpoch(
                        int.parse(key.split('.').last),
                      ).toString().split('.').first,
                    ),
                    subtitle: Text(t('Preview restore', 'ቅጂውን ይመልከቱ')),
                    onTap: busy ? null : () => run(snapshot: key),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: t('Remove', 'አስወግድ'),
                      onPressed: busy
                          ? null
                          : () async {
                              final yes = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(
                                    t('Delete this backup?', 'ይህ ቅጂ ይሰረዝ?'),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: Text(t('Cancel', 'ሰርዝ')),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx, true),
                                      child: Text(t('Remove', 'አስወግድ')),
                                    ),
                                  ],
                                ),
                              );
                              if (yes == true) {
                                await p.remove(key);
                                if (mounted) setState(() {});
                              }
                            },
                    ),
                  ),
                ExpansionTile(
                  title: Text(t('Restore history', 'የመልሶ ማስገባት ታሪክ')),
                  children: [
                    if ((p.getStringList('backup.history') ?? []).isEmpty)
                      Text(t('No restores yet', 'እስካሁን ምንም የለም')),
                    for (final h
                        in p.getStringList('backup.history') ?? <String>[])
                      ListTile(title: Text(h)),
                  ],
                ),
              ],
            ],
          ),
        ),
  );
}
