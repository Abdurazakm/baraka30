import 'package:baraka30/services/daily_checklist.dart';
import 'package:baraka30/services/progress_reset_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = ProgressResetService.formatDate(DateTime.now());
  test(
    'same-day legacy progress survives a new goal, language change and restart',
    () async {
      SharedPreferences.setMockInitialValues({
        'quran_progress_date': today,
        'task_Fajr + Read 5 Pages': true,
        'task_Morning/Evening Dhikr': true,
        'task_Asr + Read 9 Pages': true,
        'note.2:255': 'fixture',
      });
      final p = await SharedPreferences.getInstance();
      await ProgressResetService.ensureCalendarProgressCurrent(
        prefs: p,
        rounds: 1,
      );
      await p.setString('app_language_code', 'am');
      await p.setInt('quran_rounds_goal', 2);
      await p.reload();
      await ProgressResetService.ensureCalendarProgressCurrent(
        prefs: p,
        rounds: 2,
      );
      expect(DailyChecklist.checked(p, today, 'fajr'), isTrue);
      expect(DailyChecklist.checked(p, today, 'dhikr'), isTrue);
      expect(DailyChecklist.checked(p, today, 'asr'), isFalse);
      await DailyChecklist.write(p, today, 'fajr', false, 9);
      await DailyChecklist.prepare(p, today, 5);
      expect(DailyChecklist.checked(p, today, 'fajr'), isFalse);
      expect(p.getString('note.2:255'), 'fixture');
    },
  );
  test(
    'previous day cannot leak into a new checklist, even after undo',
    () async {
      SharedPreferences.setMockInitialValues({
        'last_reset_date': '2020-01-01',
        'task_Isha + Read 5 Pages': true,
      });
      final p = await SharedPreferences.getInstance();
      await DailyChecklist.prepare(p, '2020-01-01', 5);
      await DailyChecklist.prepare(p, today, 5);
      expect(DailyChecklist.checked(p, today, 'isha'), isFalse);
      await DailyChecklist.write(p, today, 'dhikr', true, 5);
      await DailyChecklist.write(p, today, 'dhikr', false, 5);
      expect(DailyChecklist.checked(p, today, 'dhikr'), isFalse);
      expect(DailyChecklist.checked(p, '2020-01-01', 'isha'), isTrue);
      await expectLater(
        DailyChecklist.write(p, today, 'unknown', true, 5),
        throwsArgumentError,
      );
    },
  );
}
