import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomi/services.dart';
import 'package:nomi/ledger.dart';
import 'package:sqlite3/sqlite3.dart';

Ledger fresh() =>
    Ledger(sqlite3.openInMemory(), File('schema.sql').readAsStringSync());
void main() {
  for (final key in [null, keyId(32)]) {
    test(
      'Round trip ${key == null ? "JSON" : "encrypted"} file and protect initialized ledger',
      () async {
        final l = fresh()..start('USD', 'UTC');
        l.movement('opening', 123, 'cash', incoming: true);
        l.run("insert into marks values('main',240,?,null)", [today]);
        l.run("update challenges set mode='sequence'");
        final bytes = await encodeBackup(l.snapshot(), key);
        final data = await decodeBackup(bytes, key);
        final other = fresh()..restore(data);
        expect(other.snapshot(), l.snapshot());
        expect(() => other.restore(data), throwsFormatException);
        if (key != null) {
          await expectLater(
            decodeBackup(bytes, keyId(32)),
            throwsFormatException,
          );
        }
        bytes[0] ^= 1;
        await expectLater(decodeBackup(bytes, key), throwsFormatException);
      },
    );
  }
}
