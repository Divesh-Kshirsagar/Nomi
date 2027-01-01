import 'package:flutter_test/flutter_test.dart';
import 'package:nomi/services.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  test(
    'Android India alias and fixed offset schedule at the same local time',
    () {
      loadReminderZones();
      for (final id in ['Asia/Calcutta', 'Asia/Kolkata', 'GMT+05:30']) {
        final zone = reminderZone(id);
        expect(
          tz.TZDateTime(zone, 2027, 1, 1, 19).millisecondsSinceEpoch,
          DateTime.utc(2027, 1, 1, 13, 30).millisecondsSinceEpoch,
        );
        expect(
          dueReminderTime(zone, '2027-01-01').millisecondsSinceEpoch,
          DateTime.utc(2027, 1, 1, 3, 30).millisecondsSinceEpoch,
        );
      }
    },
  );
  test('Due reminders follow daylight saving in the target zone', () {
    loadReminderZones();
    final zone = reminderZone('America/New_York');
    expect(
      dueReminderTime(zone, '2027-01-01').toUtc(),
      DateTime.utc(2027, 1, 1, 14),
    );
    expect(
      dueReminderTime(zone, '2027-07-01').toUtc(),
      DateTime.utc(2027, 7, 1, 13),
    );
  });
}
