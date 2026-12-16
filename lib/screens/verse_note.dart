import '../widgets/recovery.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';

Future<bool> editVerseNote(
  BuildContext context,
  SharedPreferences p,
  String key,
) async {
  var text = p.getString('note.$key') ?? '';
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      scrollable: true,
      title: Text('${words(ctx, 'Personal note', 'የግል ማስታወሻ')} • $key'),
      content: TextFormField(
        initialValue: text,
        maxLines: 5,
        maxLength: 2000,
        onChanged: (v) => text = v,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(words(ctx, 'Cancel', 'ሰርዝ')),
        ),
        SaveButton(
          label: words(ctx, 'Save', 'አስቀምጥ'),
          save: () {
            final value = text.trim();
            return value.isEmpty
                ? p.remove('note.$key')
                : p.setString('note.$key', value);
          },
        ),
      ],
    ),
  );
  return result == true;
}
