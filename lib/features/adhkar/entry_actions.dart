import 'package:baraka30/services/interface_text.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/library.dart';

class AdhkarFolders {
  const AdhkarFolders(this.prefs);
  final SharedPreferences prefs;
  static const key = 'adhkar.folders.v1';
  Map<String, List<String>>? read() {
    final saved = prefs.get(key);
    if (saved == null) return {};
    if (saved is! String) return null;
    try {
      final data = jsonDecode(saved);
      if (data is! Map<String, dynamic>) return null;
      final result = <String, List<String>>{};
      for (final entry in data.entries) {
        final ids = entry.value;
        if (ids is! List || ids.any((id) => id is! String)) return null;
        result[entry.key] = List<String>.from(ids);
      }
      return result;
    } on FormatException {
      return null;
    }
  }

  Map<String, List<String>> get all => read() ?? {};

  Future<bool> change(String folder, String? id, bool add) {
    final data = read();
    if (data == null) return Future.value(false);
    if (id == null) {
      data.remove(folder);
    } else {
      final entries = data.putIfAbsent(folder, () => []);
      if (add && !entries.contains(id)) entries.add(id);
      if (!add) entries.remove(id);
    }
    return prefs.setString(key, jsonEncode(data));
  }
}

Future<void> chooseFolders(
  BuildContext context,
  ReadingStore store,
  Entry entry,
) async {
  final folders = AdhkarFolders(store.prefs);
  if (folders.read() == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          interfaceText(
            context,
            "Could not read saved folders. Reopen the app to try again. Your folders have not been changed.",
          ),
        ),
      ),
    );
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (context, refresh) {
        Future<void> update(String name, String? id, bool add) async {
          try {
            if (!await folders.change(name, id, add)) {
              throw StateError('Save failed');
            }
            if (context.mounted) refresh(() {});
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    interfaceText(context, 'Could not update folder'),
                  ),
                ),
              );
            }
          }
        }

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            children: [
              Text(
                interfaceText(context, "Save to folder"),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Text(entry.title),
              const SizedBox(height: 12),
              for (final f in folders.all.entries)
                Row(
                  children: [
                    Expanded(
                      child: CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(f.key),
                        subtitle: Text(
                          interfaceText(context, "{v0} saved", [
                            f.value.length,
                          ]),
                        ),
                        value: f.value.contains(entry.id),
                        onChanged: (value) =>
                            update(f.key, entry.id, value == true),
                      ),
                    ),
                    IconButton(
                      tooltip: interfaceText(context, "Delete folder"),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: context,
                          builder: (d) => AlertDialog(
                            title: Text(
                              interfaceText(context, "Delete “{v0}”?", [f.key]),
                            ),
                            content: Text(
                              interfaceText(
                                context,
                                "This removes the folder only. Your bookmarks and reading progress stay saved.",
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(d),
                                child: Text(interfaceText(context, "Cancel")),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(d, true),
                                child: Text(interfaceText(context, "Delete")),
                              ),
                            ],
                          ),
                        );
                        if (confirmed == true && context.mounted) {
                          await update(f.key, null, false);
                        }
                      },
                    ),
                  ],
                ),
              OutlinedButton.icon(
                icon: const Icon(Icons.create_new_folder_outlined),
                label: Text(interfaceText(context, "New folder")),
                onPressed: () async {
                  final form = GlobalKey<FormState>();
                  String name = '';
                  final value = await showDialog<String>(
                    context: context,
                    builder: (d) => AlertDialog(
                      scrollable: true,
                      title: Text(interfaceText(context, "New folder")),
                      content: Form(
                        key: form,
                        child: TextFormField(
                          autofocus: true,
                          maxLength: 40,
                          decoration: InputDecoration(
                            labelText: interfaceText(context, "Folder name"),
                          ),
                          onChanged: (s) => name = s.trim(),
                          validator: (_) => name.isEmpty
                              ? 'Enter a name'
                              : folders.all.keys.any(
                                  (k) => k.toLowerCase() == name.toLowerCase(),
                                )
                              ? 'Already exists'
                              : null,
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(d),
                          child: Text(interfaceText(context, "Cancel")),
                        ),
                        FilledButton(
                          onPressed: () {
                            if (form.currentState!.validate()) {
                              Navigator.pop(d, name);
                            }
                          },
                          child: Text(interfaceText(context, "Create & save")),
                        ),
                      ],
                    ),
                  );
                  if (value != null && context.mounted) {
                    await update(value, entry.id, true);
                  }
                },
              ),
              Text(
                interfaceText(
                  context,
                  "Find folders under Favorites. Folders are stored on this device, separately from bookmarks.",
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(interfaceText(context, "Done")),
              ),
            ],
          ),
        );
      },
    ),
  );
}

String entrySource(AdhkarCategory c, Entry entry) {
  final files = entry.items.map((i) => i.audio).whereType<String>().toSet();
  return [
    c.title,
    entry.title,
    entry.reference,
    if (c.id <= 135) ...[
      'Hisn al-Muslim · Sa’id ibn Ali ibn Wahf al-Qahtani',
      'OpenDua v0.0.5 · Ihsan Labs at the Human Development Fund',
      'https://opendua.hdfund.org/v0.0.5/catalogue.json',
    ] else ...[
      'Fitrahive · ${c.id == 138 ? "Daily dua" : "Selected dua"} · MIT',
      'Record ${entry.id}',
    ],
    if (files.isNotEmpty)
      'Muhammad Jumah · OpenDua audio v0.0.3\n${files.join(", ")}',
    'No separate grading record is available in this edition.',
    'Independent religious and language review pending.',
  ].join('\n\n');
}

Future<void> showEntrySource(
  BuildContext context,
  AdhkarCategory c,
  Entry entry,
  VoidCallback credits,
) async {
  final source = entrySource(c, entry);
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              interfaceText(context, "Entry source"),
              style: Theme.of(ctx).textTheme.headlineSmall,
            ),
            const SizedBox(height: 14),
            SelectableText(source, style: Theme.of(ctx).textTheme.bodyLarge),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => reportEntry(ctx, c, entry),
              icon: const Icon(Icons.flag_outlined),
              label: Text(interfaceText(context, "Report an issue")),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                credits();
              },
              child: Text(interfaceText(context, "Sources & credits")),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> reportEntry(
  BuildContext context,
  AdhkarCategory c,
  Entry entry,
) async {
  String issue = 'Arabic text', note = '';
  final form = GlobalKey<FormState>();
  final draft = await showDialog<(String, bool)>(
    context: context,
    builder: (d) {
      void finish(bool share) {
        if (!form.currentState!.validate()) return;
        Navigator.pop(d, (
          'Baraka · Adhkar review\n$issue\n$note\n\n${entrySource(c, entry)}\n\n${entry.id} · view ${c.id}',
          share,
        ));
      }

      return AlertDialog(
        scrollable: true,
        title: Text(interfaceText(context, "Report an issue")),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(entry.reference),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: issue,
                isExpanded: true,
                items: [
                  for (final label in [
                    'Arabic text',
                    'Translation',
                    'Transliteration',
                    'Audio',
                    'Repetition count',
                    'Source',
                    'Other',
                  ])
                    DropdownMenuItem(value: label, child: Text(label)),
                ],
                onChanged: (v) => issue = v ?? issue,
              ),
              const SizedBox(height: 12),
              TextFormField(
                minLines: 2,
                maxLines: 5,
                maxLength: 1000,
                decoration: InputDecoration(
                  labelText: interfaceText(context, "What needs review?"),
                ),
                onChanged: (v) => note = v.trim(),
                validator: (_) => note.isEmpty ? 'Describe the issue' : null,
              ),
              Text(
                interfaceText(
                  context,
                  "The source and entry ID are included. Choose a reviewer in the share menu or copy the report. Nothing is sent automatically.",
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(interfaceText(context, "Cancel")),
          ),
          TextButton(
            onPressed: () => finish(false),
            child: Text(interfaceText(context, "Copy report")),
          ),
          FilledButton(
            onPressed: () => finish(true),
            child: Text(interfaceText(context, "Share report")),
          ),
        ],
      );
    },
  );
  if (draft == null || !context.mounted) return;
  String? message;
  try {
    if (draft.$2) {
      await const MethodChannel(
        'baraka30/reader',
      ).invokeMethod<void>('shareAdhkar', {'text': draft.$1});
    } else {
      await Clipboard.setData(ClipboardData(text: draft.$1));
      message = 'Report copied';
    }
  } catch (_) {
    message = draft.$2
        ? 'Sharing is unavailable. Try copying the report.'
        : 'Could not copy the report. Check clipboard access and try again.';
  }
  if (context.mounted && message != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}
