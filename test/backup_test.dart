import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/services.dart';
import 'package:sqlite3/sqlite3.dart';

// Exercise the actual Google APIs serialization and pagination without OAuth.
class TestDrive extends Backups {
  final blobs = <String, List<int>>{};
  @override
  Future<T> connect<T>(Future<T> Function(drive.DriveApi) work) async {
    final client = MockClient((r) async {
      if (r.method == 'POST') {
        expect(r.body, contains('"parents":["appDataFolder"]'));
        expect(r.body, isNot(contains('private note')));
        final payload = r.body.split('base64\r\n\r\n').last.split('\r\n').first;
        final id = 'snapshot-${blobs.length}';
        blobs[id] = base64Decode(payload);
        return http.Response(
          jsonEncode({'id': id}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (r.url.queryParameters['alt'] == 'media') {
        return http.Response.bytes(
          blobs[r.url.pathSegments.last]!,
          200,
          headers: {'content-type': 'application/octet-stream'},
        );
      }
      expect(r.url.queryParameters['spaces'], 'appDataFolder');
      final second = r.url.queryParameters['pageToken'] == 'next';
      return http.Response(
        jsonEncode({
          'files': [
            {'id': second ? 'snapshot-0' : 'snapshot-1'},
          ],
          if (!second) 'nextPageToken': 'next',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    try {
      return await work(drive.DriveApi(client));
    } finally {
      client.close();
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Drive upload, verified download, pagination and selected restore',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      final schema = File('schema.sql').readAsStringSync();
      final l = Ledger(sqlite3.openInMemory(), schema)..start('GBP', 'UTC');
      final api = TestDrive();
      final key = keyId(32);
      l.movement('income', 5000, 'cash', incoming: true, note: 'private note');
      await api.save(l, key);
      l.movement('expense', 1000, 'cash');
      await api.save(l, key);
      expect(api.blobs.length, 2);
      final target = Ledger(sqlite3.openInMemory(), schema);
      await api.restore(
        target,
        key,
        (files) async => files.last.id,
        (summary) async => summary.contains('GBP'),
      );
      expect(target.accounts.first['balance'], 5000);
      expect(target.code, 'GBP');
    },
  );
}
