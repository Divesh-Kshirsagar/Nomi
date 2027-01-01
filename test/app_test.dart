import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/main.dart';
import 'package:nomi/services.dart';
import 'package:sqlite3/sqlite3.dart';

Ledger fresh() =>
    Ledger(sqlite3.openInMemory(), File('schema.sql').readAsStringSync());
void main() {
  test('SQLCipher and authenticated backup', () async {
    final l = fresh()..start('KWD', 'Asia/Kuwait');
    expect(l.q('pragma cipher_version'), isNotEmpty);
    expect(l.amount('1.234'), 1234);
    final key = keyId(32);
    final blob = await seal(l.snapshot(), key);
    final restored = fresh()..restore(await unseal(blob, key));
    expect(restored.code, 'KWD');
    blob[30] ^= 1;
    await expectLater(unseal(blob, key), throwsA(anything));
  });
  testWidgets('setup, savings, people, bills and accounts on phone', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final l = fresh();
    await t.pumpWidget(Nomi(l, {'USD': 'US dollar'}));
    await t.pumpAndSettle();
    Future<void> tap(String s) async {
      final f = find.text(s).last;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    }

    await tap('Skip introduction');
    await tap('USD');
    await tap('Lock USD & finish');
    await tap('Continue to Nomi');
    await tap('Add entry');
    await tap('Lent');
    await t.enterText(find.byType(TextFormField).first, '34');
    await t.enterText(find.byType(TextFormField).at(1), 'Rohan');
    await tap('Save');
    expect(l.net('rohan'), 3400);
    await t.tap(find.byIcon(Icons.grid_view_rounded));
    await t.pumpAndSettle();
    await tap('1');
    await tap('Mark saved');
    expect(l.streak, 1);
    await t.tap(find.byIcon(Icons.menu_rounded));
    await t.pumpAndSettle();
    for (final label in [
      'People',
      'Bills',
      'Accounts',
      'Loans',
      'Investments',
      'Settings',
    ]) {
      await tap(label);
      if (label == 'Bills') {
        await tap('Add bill');
        await tap('Fixed');
        await t.enterText(find.byType(TextFormField).first, 'Electricity');
        await t.enterText(find.byType(TextFormField).last, '120');
        await tap('Save');
        await tap('Electricity');
        await tap('Mark as paid');
        expect(l.accounts.first['balance'], -15400);
      }
      if (label == 'Loans') {
        await tap('Add loan');
        await t.enterText(find.byType(TextFormField).first, 'Credit Union');
        await t.enterText(find.byType(TextFormField).at(1), '100');
        await tap('Save');
        await tap('Record repayment');
        await tap('Save');
        expect(l.q('select * from repayments').length, 1);
      }
      if (label == 'Investments') {
        await tap('Add investment');
        await t.enterText(find.byType(TextFormField).first, 'Index');
        await t.enterText(find.byType(TextFormField).at(1), '500');
        await t.enterText(find.byType(TextFormField).last, '510');
        await tap('Save');
        expect(l.q('select * from valuations').first['value'], 51000);
      }
      await t.tap(find.byIcon(Icons.chevron_left).first);
      await t.pumpAndSettle();
    }
  });
}
