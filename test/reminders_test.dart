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
          tz.TZDateTime.parse(
            zone,
            '2027-01-01 09:00:00',
          ).millisecondsSinceEpoch,
          DateTime.utc(2027, 1, 1, 3, 30).millisecondsSinceEpoch,
        );
      }
    },
  );
}
