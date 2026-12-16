import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baraka30/services/download_integrity.dart';
import 'package:baraka30/services/progress_reset_service.dart';

void main() {
  test(
    'a rejected replacement leaves the original chapter and user history intact',
    () async {
      final day = DateTime.now();
      final before = <String, Object>{
        'quran_progress_date': ProgressResetService.formatDate(day),
        'quran_progress_month': ProgressResetService.formatMonth(day),
        'quran_current_page': 16,
        'quran_bookmark': 42,
        'quran_highlighted_verses': <String>['2:255'],
        'quran_pages_read_today': <String>['15', '16'],
        'quran_pages_read_month': <String>['14', '15', '16'],
        'quran_rounds_goal': 2,
        'task_Morning/Evening Dhikr': true,
        'dhikr_vibration_enabled': false,
        'offline_translation_key': 'english_saheeh',
        'note.2:255': 'test only',
      };
      SharedPreferences.setMockInitialValues(before);
      final prefs = await SharedPreferences.getInstance();
      final root = await Directory.systemTemp.createTemp('upgrade-rehearsal');
      addTearDown(() => root.delete(recursive: true));
      final file = File('${root.path}/surah_1.json');
      final original = utf8.encode(
        '{"result":[{"sura":1,"aya":1,"translation":"test fixture"}]}',
      );
      await file.writeAsBytes(original, flush: true);
      int passes = 0;
      await expectLater(
        stageDownload(file, utf8.encode('replacement fixture'), (bytes) {
          if (++passes == 2) {
            throw const FormatException('Interrupted after staging');
          }
        }),
        throwsFormatException,
      );
      expect(passes, 2);
      expect(root.listSync().length, 1);
      expect(await file.readAsBytes(), original);
      await prefs.reload();
      await ProgressResetService.ensureCalendarProgressCurrent(
        prefs: prefs,
        rounds: 2,
      );
      for (final entry in before.entries) {
        expect(prefs.get(entry.key), entry.value, reason: entry.key);
      }
    },
  );
}
