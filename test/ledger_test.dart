import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nomi/ledger.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  Ledger fresh() =>
      Ledger(sqlite3.openInMemory(), File('schema.sql').readAsStringSync());
  test('Widget formats the correct goal, hides totals and suggests the first open day', () {
    final l = fresh()..start('JPY', 'UTC');
    l.run("insert into marks values('main',240,?,null)", [today]);
    final info = l.widgetSummary();
    expect(info['saved'], l.money(240));
    expect(info['goal'], l.money(66795));
    expect(info['next'], 1);
    expect(info['streak'], 1);
    expect(l.widgetSummary(hidden: true)['saved'], '••••');
  });
  test('currency, transfers, settlement, bills, restore', () {
    final l = fresh()..start('INR', 'Asia/Kolkata');
    expect(l.amount('12.30'), 1230);
    expect(() => l.amount('1.002'), throwsFormatException);
    expect(
      () => l.run("update settings set currency='EUR'"),
      throwsA(isA<SqliteException>()),
    );
    l.run("insert into accounts values('b','Bank','bank',0)");
    l.movement('income', 10000, 'cash', incoming: true);
    l.movement('transfer', 2000, 'cash', destination: 'b');
    l.person('lent', 'Rohan', 3400, 'cash', today, '', 'cash');
    l.person('received', 'rohan', 1000, 'cash', today, '', 'cash');
    expect(l.net('rohan'), 2400);
    expect(l.accounts.firstWhere((r) => r['id'] == 'cash')['balance'], 5600);
    l.run(
      "insert into bills(id,name,basis,anchor,cadence) values('x','Rent','fixed',?,'Monthly')",
      [today],
    );
    l.cycles();
    l.cycles();
    l.pay('x-$today', 500, 'cash');
    expect(() => l.pay('x-$today', 500, 'cash'), throwsFormatException);
    final restored = fresh()..restore(l.snapshot());
    expect(
      restored.accounts.firstWhere((r) => r['id'] == 'cash')['balance'],
      5100,
    );
    expect(restored.net('rohan'), 2400);
    restored.atomic(() => restored.reopen('x-$today'));
    expect(
      restored.accounts.firstWhere((r) => r['id'] == 'cash')['balance'],
      5600,
    );
    expect(
      restored.q('select * from cycles where paid_at is not null'),
      isEmpty,
    );
    expect(() => restored.restore(l.snapshot()), throwsFormatException);
  });
  test('365 days, no double counting', () {
    final l = fresh()..start('JPY', 'Asia/Tokyo');
    expect(l.factor, 1);
    for (int i = 1; i <= 365; i++) {
      l.run("insert into marks values('main',?,?,null)", [i, today]);
    }
    expect(l.streak, 1);
    expect(l.q('select * from progress').first['saved_units'], 66795);
  });
}
