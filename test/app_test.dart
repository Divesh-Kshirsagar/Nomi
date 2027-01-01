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
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(CircleAvatar),
      ),
      findsNothing,
    );
    await tap('Lent');
    await t.enterText(find.byType(TextFormField).first, '34');
    await t.enterText(find.byType(TextFormField).at(1), 'Rohan');
    await tap('Save');
    expect(l.net('rohan'), 3400);
    await tap('lent');
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Person'), findsOneWidget);
    await t.tap(find.byTooltip('Close'));
    await t.pumpAndSettle();
    expect(l.net('rohan'), 3400);
    await tap('Transfer');
    expect(find.text('Add entry'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.grid_view_rounded));
    await t.pumpAndSettle();
    expect(find.byType(BackdropFilter), findsNothing);
    await tap('Mark your first day');
    await tap('Mark saved');
    expect(l.streak, 1);
    expect(find.text('365'), findsNothing);
    await t.scrollUntilVisible(
      find.text('365'),
      500,
      scrollable: find.descendant(
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    await tap('365');
    await tap('Mark saved');
    expect(l.q('select n from marks where n=365'), hasLength(1));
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
        await tap('Add first bill');
        await tap('Fixed');
        await t.enterText(find.byType(TextFormField).first, 'Electricity');
        await t.enterText(find.byType(TextFormField).last, '120');
        await tap('Save');
        expect(l.q('select * from cycles'), hasLength(2));
        expect(find.text('Electricity'), findsOneWidget);
        await tap('Electricity');
        await tap('Mark as paid');
        expect(l.accounts.first['balance'], -15400);
        Future<void> manageElectricity() async {
          final menu = find.byTooltip('Manage Electricity').first;
          await t.ensureVisible(menu);
          await t.pumpAndSettle();
          await t.tap(menu);
          await t.pumpAndSettle();
        }

        await manageElectricity();
        await tap('Discontinue bill');
        await tap('Discontinue');
        expect(l.q('select * from cycles where paid_at is null'), isEmpty);
        expect(l.accounts.first['balance'], -15400);
        await manageElectricity();
        await tap('Delete bill');
        await tap('Go back');
        expect(l.q('select * from bills'), hasLength(1));
        await manageElectricity();
        await tap('Delete bill');
        await tap('Delete');
        expect(l.q('select * from bills'), isEmpty);
        expect(l.accounts.first['balance'], -3400);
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
        await tap('Add valuation');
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

  testWidgets('Compact phone shortcuts return to the originating tab', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final l = fresh()..start('USD', 'UTC');
    await t.pumpWidget(Nomi(l, {'USD': 'US dollar'}));
    await t.pumpAndSettle();
    for (final label in ['Bills', 'People']) {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Back'));
      await t.pumpAndSettle();
      expect(find.text('Add entry'), findsOneWidget);
    }
    await t.tap(find.byTooltip('Menu'));
    await t.pumpAndSettle();
    await t.tap(find.text('History'));
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Accounts'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
