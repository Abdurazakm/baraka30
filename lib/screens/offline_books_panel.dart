import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import '../services/offline_books.dart';
import 'azkar_screen.dart';

class OfflineBooksPanel extends StatefulWidget {
  const OfflineBooksPanel({super.key});
  @override
  State<OfflineBooksPanel> createState() => _BooksPanelState();
}

class _BooksPanelState extends State<OfflineBooksPanel> {
  final sizes = [0, 0, 0];
  bool stop = false;
  int? running;
  double progress = 0;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      for (int i = 0; i < 3; i++) {
        sizes[i] = await OfflineBooks.bytes(i);
      }
    } catch (_) {
      /* The bundled reader is still available. */
    }
    if (mounted) setState(() {});
  }

  Future<void> run(int i, bool remove) async {
    if (running != null) return;
    setState(() {
      stop = false;
      running = i;
      progress = 0;
    });
    try {
      await OfflineBooks.install(i, remove, (v) {
        if (mounted) setState(() => progress = v);
      }, () => stop || !mounted);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(
                context,
                "Could not update local copies. Check storage and retry.",
              ),
            ),
          ),
        );
      }
    } finally {
      await refresh();
      if (mounted) setState(() => running = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String en, String am) => words(context, en, am);
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.storage),
        title: Text(t('Manage offline copies', 'የከመስመር ውጭ ቅጂዎች')),
        subtitle: Text(
          interfaceText(context, "{v0} MB", [
            (sizes.reduce((a, b) => a + b) / 1048576).toStringAsFixed(2),
          ]),
        ),
        childrenPadding: const EdgeInsets.all(12),
        children: [
          Text(
            interfaceText(
              context,
              "Optional local copies are extracted from this app version and checked before use. Removing copies frees their storage. The built-in editions remain readable offline.",
            ),
          ),
          for (int i = 0; i < 3; i++)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                Text(
                  OfflineBooks.groups[i],
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  interfaceText(context, "{v0} MB", [
                    (sizes[i] / 1048576).toStringAsFixed(2),
                  ]),
                ),
                if (running == i) ...[
                  LinearProgressIndicator(value: progress),
                  TextButton(
                    onPressed: () => stop = true,
                    child: Text(t('Stop', 'አቁም')),
                  ),
                ] else
                  Wrap(
                    children: [
                      TextButton.icon(
                        onPressed: running == null ? () => run(i, false) : null,
                        icon: const Icon(Icons.download),
                        label: Text(
                          sizes[i] == 0
                              ? t('Install', 'ጫን')
                              : t('Update', 'አዘምን'),
                        ),
                      ),
                      if (sizes[i] > 0)
                        TextButton.icon(
                          onPressed: running == null
                              ? () => run(i, true)
                              : null,
                          icon: const Icon(Icons.delete_outline),
                          label: Text(t('Remove', 'አጥፋ')),
                        ),
                    ],
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
