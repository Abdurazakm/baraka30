import 'package:baraka30/services/practice_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'personal review dates sort after due items and reset without removing notes',
    () async {
      SharedPreferences.setMockInitialValues({
        'review.queue': <String>['1:1', '1:2', '1:3', '1:1', 'invalid'],
        'note.1:1': 'fixture',
        'review.date.1:3': '2027-02-31',
      });
      final p = await SharedPreferences.getInstance();
      final schedule = PracticeSchedule(p);
      const valid = {'1:1', '1:2', '1:3'};
      final date = DateTime(2026, 12, 31, 23, 59);
      await schedule.schedule('1:1', date, 7);
      await schedule.schedule('1:2', date, 1);
      await p.reload();
      expect(schedule.due('1:2'), '2027-01-01');
      expect(schedule.due('1:3'), isNull);
      expect(schedule.ordered(valid, date), ['1:3', '1:2', '1:1']);
      expect(schedule.ordered(valid, DateTime(2027, 1, 1)), [
        '1:2',
        '1:3',
        '1:1',
      ]);
      await schedule.schedule('1:1', date, 0);
      expect(schedule.due('1:1'), isNull);
      expect(p.getString('note.1:1'), 'fixture');
      expect(() => schedule.schedule('1:1', date, -1), throwsArgumentError);
    },
  );
}
