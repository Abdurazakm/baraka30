import 'package:flutter/material.dart';
import '../services/content_store.dart';
import 'azkar_screen.dart' show words;

class LibrarySetup extends StatelessWidget {
  const LibrarySetup({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(words(context, 'Offline library', 'ከመስመር ውጭ ቤተ መጻሕፍት')),
    ),
    body: const SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(12),
        child: LibraryPanel(),
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: Text(words(context, 'Continue', 'ቀጥል')),
        ),
      ),
    ),
  );
}

class LibraryPanel extends StatefulWidget {
  const LibraryPanel({super.key});
  @override
  State<LibraryPanel> createState() => _LibraryPanelState();
}

class _LibraryPanelState extends State<LibraryPanel> {
  final store = ContentStore.instance;
  final sizes = <String, int>{};
  late final groups = store.items.values.map((e) => e.group).toSet();
  String? busy;
  String? message;
  double progress = 0;
  bool stop = false;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  String mb(int n) => '${(n / 1000000).toStringAsFixed(1)} MB';
  int total(List<ContentItem> files) =>
      files.fold(0, (sum, e) => sum + e.length);
  Future<void> refresh() async {
    for (final name in groups) {
      if (!mounted) return;
      try {
        sizes[name] = await store.saved(store.group(name));
      } on Exception {
        sizes.remove(name);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> run(
    String name,
    List<ContentItem> files, {
    bool remove = false,
  }) async {
    if (busy != null) return;
    if (remove) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Remove $name?'),
          content: const Text('You can download these files again.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove'),
            ),
          ],
        ),
      );
      if (!mounted || ok != true) return;
    }
    final bytes = total(files);
    setState(() {
      busy = name;
      message = null;
      progress = 0;
      stop = false;
    });
    try {
      await store.transfer(
        files,
        remove: remove,
        stopped: () => stop || !mounted,
        progress: (done) {
          if (mounted) setState(() => progress = done / bytes);
        },
      );
      message = stop
          ? 'Paused. Download again to resume.'
          : remove
          ? 'Removed from this device.'
          : 'Ready offline';
    } on Exception {
      message =
          'Check your connection and free space. Retry to continue from saved files.';
    } finally {
      await refresh();
      if (mounted) setState(() => busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = store.items.values.toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              words(context, 'Choose your downloads', 'የሚያወርዱትን ይምረጡ'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Arabic Quran text, English and Amharic translations, and Adhkar text are already on your phone. Other content downloads as you open it. Save whole collections here for offline use.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Downloads use GitHub and may use mobile data. Keep this screen open while saving. You can resume later in Offline downloads.',
            ),
            const SizedBox(height: 14),
            if (busy == null)
              FilledButton.icon(
                icon: const Icon(Icons.download_rounded),
                onPressed: () => run('All', all),
                label: Text('Download all · ${mb(total(all))}'),
              )
            else ...[
              Text('$busy · ${(progress * 100).floor()}%'),
              LinearProgressIndicator(value: progress),
              TextButton(
                onPressed: () => setState(() => stop = true),
                child: Text(stop ? 'Stopping…' : 'Pause'),
              ),
            ],
            if (message != null)
              Semantics(liveRegion: true, child: Text(message!)),
            for (final name in groups) ...[
              const Divider(height: 24),
              Builder(
                builder: (_) {
                  final files = store.group(name);
                  final bytes = total(files);
                  final saved = sizes[name] ?? 0;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        saved == bytes
                            ? 'Ready offline · ${mb(bytes)}'
                            : '${mb(saved)} / ${mb(bytes)}',
                      ),
                      if (name == 'Azan recordings')
                        const Text(
                          'Full calls need a download. The prayer chime works offline.',
                        ),
                      if (name == 'Translations')
                        const Text(
                          'To save one language, select it in the Quran reader.',
                        ),
                      Wrap(
                        children: [
                          TextButton.icon(
                            onPressed: busy == null
                                ? () => run(name, files)
                                : null,
                            icon: Icon(
                              saved == bytes
                                  ? Icons.check_circle_outline
                                  : Icons.download_outlined,
                            ),
                            label: Text(
                              saved == bytes
                                  ? 'Check files'
                                  : saved > 0
                                  ? 'Resume'
                                  : 'Download',
                            ),
                          ),
                          if (saved > 0 && name != 'Azan recordings')
                            TextButton(
                              onPressed: busy == null
                                  ? () => run(name, files, remove: true)
                                  : null,
                              child: const Text('Remove'),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
