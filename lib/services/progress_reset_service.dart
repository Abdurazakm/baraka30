import 'daily_checklist.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProgressResetResult {
  const ProgressResetResult({
    required this.dailyReset,
    required this.monthlyReset,
    required this.todayKey,
    required this.monthKey,
  });

  final bool dailyReset;
  final bool monthlyReset;
  final String todayKey;
  final String monthKey;
}

class ProgressResetService {
  static String formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String formatMonth(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$year-$month';
  }

  static Future<ProgressResetResult> ensureCalendarProgressCurrent({
    required SharedPreferences prefs,
    required int rounds,
    int totalQuranPages = 604,
  }) async {
    final now = DateTime.now();
    final today = formatDate(now);
    final monthKey = formatMonth(now);

    final storedDate = prefs.getString('quran_progress_date') ?? '';
    final storedMonth = prefs.getString('quran_progress_month') ?? '';

    bool dailyReset = false;
    bool monthlyReset = false;

    final pages = ((rounds * totalQuranPages) / 150).ceil();
    await DailyChecklist.prepare(prefs, today, pages);
    if (storedDate != today) {
      dailyReset = true;
      await prefs.setStringList('quran_pages_read_today', <String>[]);
      await DailyChecklist.mirror(prefs, today, pages);
      await prefs.setString('last_reset_date', today);
      await prefs.setString('quran_progress_date', today);
    }
    if (storedMonth != monthKey) {
      monthlyReset = true;
      await prefs.setStringList('quran_pages_read_month', <String>[]);
      await prefs.setString('quran_progress_month', monthKey);
    }

    return ProgressResetResult(
      dailyReset: dailyReset,
      monthlyReset: monthlyReset,
      todayKey: today,
      monthKey: monthKey,
    );
  }
}
