import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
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
    if (Platform.isIOS)
      return (await plugin
                  .resolvePlatformSpecificImplementation<
                    IOSFlutterLocalNotificationsPlugin
                  >()
                  ?.checkPermissions())
              ?.isEnabled ??
          false;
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

  Future<void> schedule(Ledger l) async {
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
    if (l.q('select count(*) n from marks').first['n'] < 365) {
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
      final t = tz.TZDateTime.parse(zone, "${row['due']} 09:00:00");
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

class _Client extends http.BaseClient {
  final String token;
  final inner = http.Client();
  _Client(this.token);
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $token';
    return inner.send(request);
  }

  @override
  void close() => inner.close();
}

class Backups {
  Future<void>? ready;
  Future<T> connect<T>(Future<T> Function(drive.DriveApi) work) async {
    final sign = GoogleSignIn.instance;
    const id = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    const iosId = String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
    require(
      Platform.isIOS ? iosId.isNotEmpty : id.isNotEmpty,
      'Google Drive is not configured in this build. Your local ledger remains available.',
    );
    await (ready ??= sign.initialize(
      clientId: Platform.isIOS ? iosId : null,
      serverClientId: id.isEmpty ? null : id,
    ));
    final user = await sign.authenticate();
    final auth = await user.authorizationClient.authorizeScopes([
      drive.DriveApi.driveAppdataScope,
    ]);
    final client = _Client(auth.accessToken);
    try {
      return await work(drive.DriveApi(client));
    } finally {
      client.close();
    }
  }

  Future<List<int>> download(drive.DriveApi api, String id) async {
    final media = await api.files.get(
      id,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final bytes = <int>[];
    await for (final chunk in media.stream) {
      bytes.addAll(chunk);
      require(bytes.length <= 32000000, 'Backup too large.');
    }
    return bytes;
  }

  Future<void> save(Ledger l, String key) => connect((api) async {
    final data = await seal(l.snapshot(), key);
    require(data.length <= 32000000, 'Backup too large.');
    final file = await api.files.create(
      drive.File(name: 'nomi-${keyId()}', parents: ['appDataFolder']),
      uploadMedia: drive.Media(Stream.value(data), data.length),
    );
    await unseal(await download(api, file.id!), key);
    await vault.write(
      key: 'last',
      value: DateTime.now().toString().substring(0, 16),
    );
  });
  Future<void> restore(
    Ledger l,
    String key,
    Future<String?> Function(List<drive.File>) pick,
    Future<bool> Function(String) confirm,
  ) => connect((api) async {
    final files = <drive.File>[];
    String? token;
    do {
      final page = await api.files.list(
        spaces: 'appDataFolder',
        q: "trashed=false and name contains 'nomi-'",
        orderBy: 'createdTime desc',
        pageToken: token,
        $fields: 'nextPageToken,files(id,createdTime,size)',
      );
      files.addAll(page.files ?? []);
      token = page.nextPageToken;
    } while (token != null);
    require(files.isNotEmpty, 'No backups in this Google account.');
    final chosen = await pick(files);
    if (chosen == null) return;
    final data = await unseal(await download(api, chosen), key);
    if (await confirm(
      '${data["settings"][0][2]} · ${data["transactions"].length} entries',
    )) {
      l.restore(data);
      await vault.write(key: 'recovery', value: key);
    }
  });
}
