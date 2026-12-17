import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'local_recordings.dart';
import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../services/offline_quran_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'package:quran_flutter/quran_flutter.dart';
import '../services/recitation_downloads.dart';
import 'azkar_screen.dart';

class RecitationDownloadsScreen extends StatefulWidget {
  const RecitationDownloadsScreen({
    super.key,
    this.downloads,
    this.edition,
    this.page,
  });
  final String? edition;
  final int? page;
  final RecitationDownloads? downloads;
  @override
  State<RecitationDownloadsScreen> createState() => _DownloadsState();
}

class _DownloadsState extends State<RecitationDownloadsScreen>
    with RecoverableLoad {
  late final queue = widget.downloads ?? RecitationDownloads.shared;
  AudioScope scope = AudioScope.surah;
  bool savedOnly = false;
  @override
  void initState() {
    super.initState();
    if (widget.downloads != null) {
      queue.refresh();
    } else {
      loadSafely(_setup);
    }
  }

  int page = 1;
  Future<void> _setup() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(
      () => page =
          widget.page ?? prefs.getInt('quran_current_page')?.clamp(1, 604) ?? 1,
    );
    final choice = widget.edition ?? prefs.getString('offline_reciter_key');
    await queue.restore(prefs);
    if (mounted && !queue.busy && queue.failed == null) {
      await queue.select(
        OfflineQuranService.reciterOptions.any((r) => r.key == choice)
            ? choice!
            : queue.reciter,
      );
    }
  }

  String t(String en, String am) => words(context, en, am);
  String size(int bytes) => bytes >= 1000000000
      ? '${(bytes / 1000000000).toStringAsFixed(2)} GB'
      : '${(bytes / 1000000).toStringAsFixed(1)} MB';
  String title(RecitationGroup group) => switch (group.scope) {
    AudioScope.surah => surahTitle(context, Quran.getSurah(group.number)),
    AudioScope.juz => '${t("Juz", "ጁዝ")} ${group.number}',
    AudioScope.page => t(
      interfaceText(context, "Page {v0}", [group.number]),
      'ገጽ ${group.number}',
    ),
    AudioScope.all => t('Entire Quran', 'ሙሉ ቁርአን'),
  };

  Future<void> confirm(RecitationGroup group, {bool remove = false}) async {
    if (queue.busy || (!remove && !queue.canSave(group))) return;
    final amount = size(group.remainingBytes(queue.saved, queue.reciter));
    final action = remove ? t('Remove', 'አስወግድ') : t('Download', 'አውርድ');
    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title(group)),
        content: Text(
          remove
              ? t(
                  'Remove saved audio for these verses? This also affects overlapping Surahs and Juz.',
                  'የተቀመጠው ድምፅ ይወገድ? ተመሳሳይ አንቀጾች ከሱራና ከጁዝ ይወገዳሉ።',
                )
              : t(
                  interfaceText(
                    context,
                    "Up to {v0} of new audio. Use Wi-Fi for large downloads. You can keep reading while the app is open.",
                    [amount],
                  ),
                  'እስከ $amount ድምፅ ይወርዳል። ለትልቅ ፋይሎች Wi-Fi ይጠቀሙ። ማንበብ መቀጠል ይችላሉ።',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) await queue.run(group, remove: remove);
  }

  Widget row(RecitationGroup group) {
    final verses = group.verses;
    final count = verses.where(queue.saved.containsKey).length;
    final complete = count == verses.length;
    final label = title(group);
    final action = count == 0 ? t('Download', 'አውርድ') : t('Resume', 'ቀጥል');
    final remaining = size(group.remainingBytes(queue.saved, queue.reciter));
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: complete
          ? Icon(
              Icons.offline_pin,
              color: Theme.of(context).colorScheme.primary,
            )
          : group.scope == AudioScope.all
          ? const Icon(Icons.library_music_outlined)
          : SizedBox(width: 32, child: Center(child: Text('${group.number}'))),
      title: Text(label),
      subtitle: Text(
        complete
            ? t('Available offline', 'ያለ በይነመረብ ይገኛል')
            : '$count / ${verses.length} · $remaining',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (complete)
            IconButton(
              tooltip: t('Check and repair', 'ፈትሽ'),
              icon: const Icon(Icons.build_outlined),
              onPressed: queue.busy || !queue.canSave(group)
                  ? null
                  : () => confirm(group),
            ),
          if (!complete)
            IconButton(
              tooltip: '$action · $label',
              icon: Icon(
                count == 0 ? Icons.download_outlined : Icons.downloading,
              ),
              onPressed: queue.busy || !queue.canSave(group)
                  ? null
                  : () => confirm(group),
            ),
          if (count > 0)
            IconButton(
              tooltip: '${t("Remove", "አስወግድ")} · $label',
              onPressed: queue.busy ? null : () => confirm(group, remove: true),
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: queue,
    builder: (context, _) {
      if (loadFailure != null) {
        return Scaffold(appBar: AppBar(), body: loadFailure);
      }
      const all = RecitationGroup(AudioScope.all, 0);
      final groups = [
        if (scope == AudioScope.all)
          all
        else if (scope == AudioScope.page)
          RecitationGroup(scope, page)
        else
          for (int i = 1; i <= (scope == AudioScope.juz ? 30 : 114); i++)
            RecitationGroup(scope, i),
      ];
      if (savedOnly) {
        groups.removeWhere((g) => !g.verses.any(queue.saved.containsKey));
      }
      final active = queue.active;
      final colors = Theme.of(context).colorScheme;
      return Scaffold(
        appBar: AppBar(
          title: Text(t('Recitation', 'የቁርአን ንባብ')),
          actions: [
            PopupMenuButton<String>(
              enabled: !queue.busy,
              onSelected: (item) {
                if (item == 'private') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LocalRecordings()),
                  );
                } else {
                  confirm(all, remove: item == 'clear');
                }
              },
              itemBuilder: (_) => [
                if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                  PopupMenuItem(
                    value: 'private',
                    child: Text(t('My recordings', 'የእኔ ቅጂዎች')),
                  ),
                if (queue.saved.length < 6236 && queue.canSave(all))
                  PopupMenuItem(
                    value: 'all',
                    child: Text(
                      '${t("Download all", "ሁሉንም አውርድ")} · ${size(all.remainingBytes(queue.saved, queue.reciter))}',
                    ),
                  ),
                if (queue.saved.isNotEmpty)
                  PopupMenuItem(
                    value: 'clear',
                    child: Text(t('Remove all audio', 'ድምፁን በሙሉ አስወግድ')),
                  ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                sliver: SliverList.list(
                  children: [
                    DropdownButton<String>(
                      isExpanded: true,
                      value: queue.reciter,
                      items: [
                        for (final r in OfflineQuranService.reciterOptions)
                          DropdownMenuItem(
                            value: r.key,
                            child: Text(
                              r.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: queue.busy
                          ? null
                          : (v) => queue.select(v!, remember: true),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            OfflineQuranService.previewAudio
                                ? interfaceText(context, "EveryAyah · {v0}", [
                                    t("Preview", "ሙከራ"),
                                  ])
                                : 'EveryAyah',
                          ),
                        ),
                        Text(t('Wi-Fi only', 'Wi-Fi ብቻ')),
                        Switch(value: queue.wifiOnly, onChanged: queue.setWifi),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (!OfflineQuranService.hasEdition(queue.reciter))
                      Text(
                        t(
                          'This edition is awaiting review. Choose another reciter.',
                          'ይህ ቅጂ ማረጋገጫ ይጠብቃል።',
                        ),
                      )
                    else
                      Text(
                        t(
                          'Played verses save automatically. Saved audio plays offline.',
                          'ያዳመጧቸው አንቀጾች በራስ ሰር ይቀመጣሉ። ያለ በይነመረብ ያዳምጡ።',
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(
                      '${queue.saved.length} / 6236 · ${size(queue.bytes)}',
                      style: Theme.of(
                        context,
                      ).textTheme.labelLarge?.copyWith(color: colors.primary),
                    ),
                    if (!queue.busy && queue.paused != null)
                      OutlinedButton.icon(
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          '${t("Resume", "ቀጥል")} · ${title(queue.paused!)}',
                        ),
                        onPressed: () => queue.run(queue.paused!),
                      ),
                    if (queue.scanning)
                      const LinearProgressIndicator()
                    else if (active != null) ...[
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: queue.done / queue.total),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${title(active)} · ${queue.done}/${queue.total}',
                          ),
                          if (!queue.removing)
                            TextButton(
                              onPressed: queue.stopping ? null : queue.pause,
                              child: Text(t('Pause', 'አቁም')),
                            ),
                        ],
                      ),
                    ] else if (queue.problem != null) ...[
                      Text(switch (queue.problem!) {
                        DownloadProblem.wifi => t(
                          'Connect to Wi-Fi and retry.',
                          'Wi-Fi ያገናኙ።',
                        ),
                        DownloadProblem.connection => t(
                          'Connection interrupted. Saved verses are ready.',
                          'ግንኙነት ተቋርጧል። የወረዱት ዝግጁ ናቸው።',
                        ),
                        DownloadProblem.storage => t(
                          'Check available storage.',
                          'የማከማቻ ቦታውን ያረጋግጡ።',
                        ),
                        DownloadProblem.integrity => t(
                          'An audio file could not be verified.',
                          'የድምፅ ፋይሉ አልተረጋገጠም።',
                        ),
                      }),
                      TextButton(
                        onPressed: () => queue.failed == null
                            ? queue.refresh()
                            : queue.run(queue.failed!, remove: queue.removing),
                        child: Text(t('Retry', 'ደግመው ይሞክሩ')),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final option in [
                          AudioScope.surah,
                          AudioScope.juz,
                          AudioScope.page,
                          AudioScope.all,
                        ])
                          ChoiceChip(
                            showCheckmark: false,
                            label: Text(
                              option == AudioScope.all
                                  ? title(all)
                                  : option == AudioScope.page
                                  ? t(
                                      interfaceText(context, "Page {v0}", [
                                        page,
                                      ]),
                                      "ገጽ $page",
                                    )
                                  : option == AudioScope.juz
                                  ? t('Juz', 'ጁዝ')
                                  : t('Surah', 'ሱራ'),
                            ),
                            selected: scope == option,
                            onSelected: (_) => setState(() => scope = option),
                          ),
                        FilterChip(
                          label: Text(t('Saved', 'የተቀመጠ')),
                          selected: savedOnly,
                          onSelected: (v) => setState(() => savedOnly = v),
                        ),
                      ],
                    ),
                    if (groups.isEmpty && !queue.scanning)
                      Text(t('No saved audio yet.', 'የተቀመጠ ድምፅ የለም።')),
                  ],
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.builder(
                  itemCount: groups.length,
                  itemBuilder: (_, i) => row(groups[i]),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
