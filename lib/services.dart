import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'ledger.dart';

const vault = FlutterSecureStorage();
Future<Ledger> openLedger() async {
  final path = '${(await getApplicationSupportDirectory()).path}/nomi.db';
  var key = await vault.read(key: 'database');
  if (key == null) {
    require(!File(path).existsSync(), 'Secure storage unavailable');
    key = keyId(32);
    await vault.write(key: 'database', value: key);
  }
  final db = sqlite3.open(path);
  db.execute("pragma key='$key'");
  require(
    db.select('pragma cipher_version').isNotEmpty,
    'Encryption unavailable',
  );
  db.execute('pragma temp_store=memory');
  final l = Ledger(db, await rootBundle.loadString('schema.sql'));
  if (l.settings != null) {
    l.load();
    l.atomic(l.cycles);
  }
  return l;
}

// Android can return legacy IANA identifiers such as Asia/Calcutta.
tz.Location reminderZone(String id) {
  final fixed = RegExp(r'^(?:GMT|UTC)([+-])(\d{2}):(\d{2})$').firstMatch(id);
  if (fixed == null) return tz.getLocation(id);
  final hours = int.parse(fixed[2]!);
  final minutes = int.parse(fixed[3]!);
  require(
    minutes < 60 && hours * 60 + minutes <= 1080,
    'Invalid device time zone',
  );
  final offset = Duration(
    minutes: (hours * 60 + minutes) * (fixed[1] == '-' ? -1 : 1),
  );
  return tz.Location(id, [], [], [
    tz.TimeZone(offset, isDst: false, abbreviation: id),
  ]);
}

void loadReminderZones() => zones.initializeTimeZones();

tz.TZDateTime dueReminderTime(tz.Location zone, String day) {
  // Ledger dates are calendar days. Use UTC only to read their components
  // without inheriting the host time zone.
  final date = DateTime.parse('${day}T00:00:00Z');
  return tz.TZDateTime(zone, date.year, date.month, date.day, 9);
}

class Alerts {
  final plugin = FlutterLocalNotificationsPlugin();
  Future<void>? initialized;
  Future<void> init() async {
    loadReminderZones();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('nomi_alert'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<bool> allowed() async {
    await (initialized ??= init());
    if (Platform.isIOS) {
      return (await plugin
                  .resolvePlatformSpecificImplementation<
                    IOSFlutterLocalNotificationsPlugin
                  >()
                  ?.checkPermissions())
              ?.isEnabled ??
          false;
    }
    return await plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.areNotificationsEnabled() ??
        false;
  }

  Future<bool> requestPermission() async {
    await (initialized ??= init());
    final ok = Platform.isIOS
        ? await plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true)
        : await plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission();
    return ok == true;
  }

  Future<void> _scheduled = Future.value();

  Future<void> schedule(Ledger l) {
    // Let the latest ledger change run after any earlier cancel-and-reschedule.
    final run = _scheduled.then((_) => _schedule(l));
    _scheduled = run.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return run;
  }

  Future<void> _schedule(Ledger l) async {
    await (initialized ??= init());
    if (l.settings!['reminders'] == 0) return plugin.cancelAll();
    final zone = reminderZone(
      (await FlutterTimezone.getLocalTimezone()).identifier,
    );
    final now = tz.TZDateTime.now(zone);
    await plugin.cancelAll();
    Future<void> add(
      int id,
      tz.TZDateTime time,
      String body, {
      bool daily = false,
    }) => plugin.zonedSchedule(
      id: id,
      title: 'Nomi',
      body: body,
      scheduledDate: time,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: daily ? DateTimeComponents.time : null,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails('nomi', 'Reminders'),
        iOS: DarwinNotificationDetails(),
      ),
    );
    if (l.savedDays < 365) {
      await add(
        1,
        tz.TZDateTime(
          zone,
          now.year,
          now.month,
          now.day + (now.hour >= 19 ? 1 : 0),
          19,
        ),
        'Time for your savings challenge',
        daily: true,
      );
    }
    int i = 2;
    for (final row in l.q(
      """select due,'Bill due' label from cycles where paid_at is null
 union all select local_time,'Follow up' from reminders where person is not null
 union all select due,'Installment due' from installments where expected>(select coalesce(sum(principal),0) from repayments where installment=installments.id)
 order by 1""",
    )) {
      final t = dueReminderTime(zone, row['due']);
      if (t.isAfter(now) && i < 60) await add(i++, t, row['label']);
    }
  }
}

final cipher = Xchacha20.poly1305Aead();
Future<List<int>> seal(RecordMap data, String key) async {
  final box = await cipher.encrypt(
    utf8.encode(jsonEncode({'version': 1, 'tables': data})),
    secretKey: SecretKey(base64Url.decode(key)),
  );
  return box.concatenation();
}

Future<RecordMap> unseal(List<int> bytes, String key) async {
  final clear = await cipher.decrypt(
    SecretBox.fromConcatenation(bytes, nonceLength: 24, macLength: 16),
    secretKey: SecretKey(base64Url.decode(key)),
  );
  final json = jsonDecode(utf8.decode(clear));
  require(json['version'] == 1, 'Unsupported backup.');
  return json['tables'];
}

const fileLimit = 32 * 1024 * 1024;
Future<Uint8List> encodeBackup(RecordMap data, String? key) async {
  final bytes = key == null
      ? utf8.encode(jsonEncode({'version': 1, 'tables': data}))
      : await seal(data, key);
  require(bytes.length <= fileLimit, 'Backup exceeds 32 MB.');
  return Uint8List.fromList(bytes);
}

Future<RecordMap> decodeBackup(List<int> bytes, String? key) async {
  require(bytes.length <= fileLimit, 'Backup exceeds 32 MB.');
  try {
    if (key != null) return await unseal(bytes, key);
    final data = jsonDecode(utf8.decode(bytes));
    if (data['version'] == 1 && data['tables'] is RecordMap) {
      return data['tables'];
    }
  } catch (_) {}
  throw FormatException(
    key == null
        ? 'Invalid or unsupported JSON backup.'
        : 'Check the recovery code and backup file.',
  );
}
