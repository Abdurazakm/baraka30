import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/interface_text.dart';

/// Keep the complete source address available without showing file paths.
class ReferenceLink extends StatelessWidget {
  const ReferenceLink(this.url, {super.key});
  final String url;

  @override
  Widget build(BuildContext context) {
    final host = Uri.parse(url).host;
    return TextButton.icon(
      icon: const Icon(Icons.link),
      label: Text(
        '${MaterialLocalizations.of(context).copyButtonLabel} · $host',
      ),
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: url));
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(interfaceText(context, 'Copied'))),
          );
        }
      },
    );
  }
}
