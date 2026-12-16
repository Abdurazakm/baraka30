import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import '../services/reading_privacy.dart';
import '../services/reading_archive.dart';
import 'hadith_library.dart';

(List<String>, Set<String>) parseCircle(String raw, int Function(int) size) {
  final msg = jsonDecode(raw);
  if (msg is! Map ||
      msg['format'] != 'circle-1' ||
      msg['goal'] is! List ||
      msg['done'] is! List) {
    throw const FormatException();
  }
  final goal = (msg['goal'] as List).cast<String>().toList();
  final ids = (msg['done'] as List).cast<String>().toSet();
  final n = goal.isEmpty ? null : int.tryParse(goal.first);
  if (n == null ||
      n < 0 ||
      n > 114 ||
      goal.first != '$n' ||
      goal.length < 2 ||
      goal.length > 31 ||
      goal.skip(1).toSet().length != goal.length - 1 ||
      goal
          .skip(1)
          .any(
            (x) =>
                x.trim().isEmpty ||
                x.length > 60 ||
                x.contains(RegExp(r'[\x00-\x1f]')),
          )) {
    throw const FormatException();
  }
  final count = size(n);
  if (goal.length - 1 > count ||
      ids.any(
        (id) =>
            !RegExp(r'^[1-9]\d{0,2}$').hasMatch(id) || int.parse(id) > count,
      )) {
    throw const FormatException();
  }
  return (goal, ids);
}

Future<void> exchangeCircle(
  BuildContext context,
  SharedPreferences p,
  int group,
  int Function(int) length,
  String Function(int) title,
  bool send,
) async {
  final key = 'circle.goal.$group', progress = 'circle.done.$group';
  final local = p.getStringList(key);
  final password = TextEditingController(), code = TextEditingController();
  final form = GlobalKey<FormState>();
  String t(String en, String am) => words(context, en, am);
  final result = await showDialog<(String, String)>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text(
        send
            ? t('Share encrypted progress', 'የተመሰጠረ ሂደት አጋራ')
            : t('Receive progress', 'ሂደት ተቀበል'),
      ),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t(
                'Android 8+ · Only aliases, goal and completed portions. Share the passphrase separately.',
                'Android 8+ · ቅጽል ስሞች፣ ግብና የተጠናቀቁ ክፍሎች ብቻ። የይለፍ ቃሉን ለብቻ ያጋሩ።',
              ),
            ),
            if (!send)
              TextFormField(
                controller: code,
                decoration: InputDecoration(
                  labelText: t('Paste code', 'ኮድ ይለጥፉ'),
                ),
                minLines: 2,
                maxLines: 4,
                validator: (s) =>
                    s!.trim().startsWith('B30.') && s.length < 30000
                    ? null
                    : 'B30.…',
              ),
            TextFormField(
              controller: password,
              decoration: InputDecoration(
                labelText: t('Passphrase', 'የይለፍ ቃል'),
              ),
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              validator: (s) =>
                  s!.trim().length < 12 || s.length > 256 ? '12–256' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(t('Cancel', 'ሰርዝ')),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(ctx, (password.text, code.text.trim()));
            }
          },
          child: Text(t('Continue', 'ቀጥል')),
        ),
      ],
    ),
  );
  // Delay controller disposal through the dialog exit animation.
  Future.delayed(const Duration(milliseconds: 500), () {
    password.dispose();
    code.dispose();
  });
  if (result == null || !context.mounted) return;
  try {
    final raw = send
        ? jsonEncode({
            'format': 'circle-1',
            'goal': local,
            'done': p.getStringList(progress) ?? [],
          })
        : result.$2.substring(4);
    final text = (await studyChannel.invokeMethod<String>(
      send ? 'send' : 'receive',
      {'text': raw, 'password': result.$1},
    ))!;
    if (!context.mounted) return;
    if (send) {
      await shareText(context, 'B30.$text');
      return;
    }
    final (goal, done) = parseCircle(text, length);
    if (local != null && jsonEncode(local) != jsonEncode(goal)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(
              'Different goal or members. Choose an empty circle.',
              'ግቡ ወይም አባላቱ ይለያያሉ። ባዶ ቡድን ይምረጡ።',
            ),
          ),
        ),
      );
      return;
    }
    final merged = {...?p.getStringList(progress), ...done};
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(title(int.parse(goal.first))),
        content: Text(
          '${goal.skip(1).join(" · ")}\n${merged.length} / ${length(int.parse(goal.first))}\n${t("Merge completed portions? Existing marks will stay.", "የተጠናቀቁ ክፍሎች ይዋሃዱ?")}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t('Cancel', 'ሰርዝ')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('Save', 'አስቀምጥ')),
          ),
        ],
      ),
    );
    if (yes == true) {
      await ReadingArchive.merge(p, {
        key: goal,
        progress: merged.toList(),
      }, replace: true);
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            words(
              context,
              'Check the code and passphrase.',
              'ኮዱንና የይለፍ ቃሉን ይፈትሹ።',
            ),
          ),
        ),
      );
    }
  }
}
