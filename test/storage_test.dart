import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomi/ledger.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  final schema = File('schema.sql').readAsStringSync();
  test('encrypted file survives restart and rejects wrong key', () {
    final folder = Directory.systemTemp.createTempSync('nomi-storage');
    final path = '${folder.path}/ledger.db';
    final key = keyId(32);
    Database unlock(String secret) =>
        sqlite3.open(path)..execute("pragma key='$secret'");
    final l = Ledger(unlock(key), schema)..start('EUR', 'UTC');
    l.movement('income', 12345, 'cash', incoming: true, note: 'private record');
    l.db.close();
    expect(
      latin1.decode(File(path).readAsBytesSync()),
      isNot(contains('private record')),
    );
    final wrong = unlock(keyId(32));
    expect(
      () => wrong.select('select * from settings'),
      throwsA(isA<SqliteException>()),
    );
    wrong.close();
    final after = Ledger(unlock(key), schema)..load();
    expect(after.code, 'EUR');
    expect(after.accounts.first['balance'], 12345);
    after.db.close();
    folder.deleteSync(recursive: true);
  });
  test('rollback on invalid snapshot and partial posting', () {
    final l = Ledger(sqlite3.openInMemory(), schema)..start('USD', 'UTC');
    final other = Ledger(sqlite3.openInMemory(), schema);
    final bad = l.snapshot();
    bad['accounts'].add(['cash', 'Duplicate', 'cash', 0]);
    expect(() => other.restore(bad), throwsA(isA<SqliteException>()));
    expect(other.settings, isNull);
    expect(
      () => l.atomic(() {
        l.movement('income', 50, 'cash', incoming: true);
        l.movement('transfer', 50, 'cash', destination: 'missing');
      }),
      throwsA(isA<SqliteException>()),
    );
    expect(l.accounts.first['balance'], 0);
  });
  test('bill dates remain anchored across February and early payment', () {
    final l = Ledger(sqlite3.openInMemory(), schema)..start('USD', 'UTC');
    final year = DateTime.now().year + 1;
    l.run(
      "insert into bills(id,name,basis,anchor,cadence) values('r','Rent','fixed',?,'Monthly')",
      ['$year-01-31'],
    );
    l.cycles();
    l.pay('r-$year-01-31', 100, null);
    final feb = date(DateTime(year, 3, 0));
    expect(l.q('select * from cycles order by due').last['due'], feb);
    l.pay('r-$feb', 100, null);
    expect(l.q('select * from cycles order by due').last['due'], '$year-03-31');
  });
  test('bill migration and backups preserve discontinuation', () {
    final db = sqlite3.openInMemory();
    db.execute(
      schema
          .replaceFirst('user_version=2', 'user_version=1')
          .replaceFirst(
            'CREATE TABLE stopped_bills(bill TEXT PRIMARY KEY REFERENCES bills) STRICT;',
            '',
          ),
    );
    final l = Ledger(db, schema)..start('USD', 'UTC');
    l.run(
      "insert into bills(id,name,basis,anchor,cadence) values('r','Rent','fixed',?,'Monthly')",
      [today],
    );
    l.cycles();
    l.pay('r-$today', 100, 'cash');
    l.stopBill('r');
    l.cycles();
    l.reopen('r-$today');
    expect(l.q('select * from cycles'), hasLength(1));
    expect(l.accounts.first['balance'], -100);
    final restored = Ledger(sqlite3.openInMemory(), schema)
      ..restore(l.snapshot());
    restored.cycles();
    expect(restored.q('select * from cycles'), hasLength(1));
    restored.deleteBill('r');
    expect(restored.q('select * from cycles'), isEmpty);
    expect(restored.accounts.first['balance'], 0);

    final oldBackup = l.snapshot()..remove('stopped_bills');
    final legacy = Ledger(sqlite3.openInMemory(), schema)..restore(oldBackup);
    expect(legacy.q('select * from stopped_bills'), isEmpty);
    expect(legacy.accounts.first['balance'], -100);
  });
}
