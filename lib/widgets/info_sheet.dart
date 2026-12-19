import 'package:flutter/material.dart';

import '../services/interface_text.dart';
import 'reference_link.dart';

/// Source, attribution and review facts in one place. A fact that is not
/// known is left out or said to be unknown. It is never guessed.
Future<void> showInfoSheet(
  BuildContext context, {
  required String title,
  required List<(String, String?)> facts,
  List<String> links = const [],
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              interfaceText(context, title),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 8),
          for (final (label, value) in facts)
            if (value != null && value.isNotEmpty)
              _Fact(interfaceText(context, label), value),
          for (final link in links) ReferenceLink(link),
        ],
      ),
    ),
  ),
);

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(value, style: Theme.of(context).textTheme.bodyLarge),
        ],
      ),
    ),
  );
}
