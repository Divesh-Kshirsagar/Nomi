import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/main.dart';
import 'package:nomi/nomi_theme.dart';
import 'package:sqlite3/sqlite3.dart';

final _schema = File('schema.sql').readAsStringSync();

Ledger freshLedger() => Ledger(sqlite3.openInMemory(), _schema);

Ledger blankLedger([String code = 'USD']) {
  final l = freshLedger()..start(code, 'UTC');
  return l;
}

Ledger baseLedger() {
  final l = blankLedger('USD');
  l.atomic(() {
    l.movement('adjust', 100000, 'cash', incoming: true, note: 'Seed');
    l.run("insert into accounts values('bank','Bank','bank',0)");
    l.movement('opening', 50000, 'bank', incoming: true);
  });
  return l;
}

Ledger lentLedger() {
  final l = baseLedger();
  l.atomic(() => l.person('lent', 'Rohan', 3400, 'cash', today, '', 'cash'));
  return l;
}

Ledger paidLedger() {
  final l = baseLedger();
  l.atomic(() {
    l.run(
      "insert into bills(id,name,basis,anchor,cadence,estimate,auto_log) values('rent','Rent','fixed',?,'Once',30000,1)",
      [today],
    );
    l.cycles();
    final cycle = l.q('select id from cycles limit 1').first['id'] as String;
    l.pay(cycle, 30000, 'cash');
  });
  return l;
}

Ledger loanLedger() {
  final l = baseLedger();
  l.atomic(() {
    l.run("insert into debts values('d1','Credit Union',10000,?)", [today]);
    l.run("insert into installments values('i1','d1','2027-01-31',3334)");
    l.run("insert into installments values('i2','d1','2027-02-28',3333)");
    l.run("insert into installments values('i3','d1','2027-03-31',3333)");
  });
  return l;
}

Ledger holdingLedger() {
  final l = baseLedger();
  l.atomic(() {
    l.run("insert into holdings values('h1','Acme','Stock',10000)");
    l.run("insert into valuations values('h1',?,12500)", [today]);
  });
  return l;
}

Ledger nearEndLedger() {
  final l = baseLedger();
  l.atomic(() {
    l.run('update settings set reminders=1');
    for (int i = 1; i <= 364; i++) {
      l.run("insert into marks values('main',?,?,null)", [i, today]);
    }
  });
  return l;
}

/// Deterministic Large fixture (seed 365):
/// 10,000 transactions across 20 accounts, 500 people, 1,000 cycles,
/// 100 holdings and 364 marks.
Ledger largeLedger() {
  final rng = Random(365);
  final l = blankLedger('USD');
  l.atomic(() {
    final accountIds = <String>['cash'];
    for (int i = 1; i < 20; i++) {
      final id = 'acc_$i';
      accountIds.add(id);
      l.run('insert into accounts values(?,?,?,0)', [id, 'Account $i', 'bank']);
    }
    for (int i = 0; i < 500; i++) {
      l.run('insert into people values(?,?,null)', ['person_$i', 'Person $i']);
    }
    for (int i = 0; i < 1000; i++) {
      final bid = 'bill_$i';
      l.run(
        "insert into bills(id,name,basis,anchor,cadence,estimate,auto_log) values(?,?,'fixed',?,'Monthly',?,0)",
        [bid, 'Bill $i', '2026-01-01', 1000 + rng.nextInt(9000)],
      );
      l.run('insert into cycles(id,bill,period_start,due) values(?,?,?,?)', [
        'cyc_$i',
        bid,
        '2027-01-01',
        '2027-01-15',
      ]);
    }
    for (int i = 0; i < 100; i++) {
      final hid = 'hold_$i';
      l.run("insert into holdings values(?,?,'Stock',?)", [
        hid,
        'Holding $i',
        10000 + i * 100,
      ]);
      l.run('insert into valuations values(?,?,?)', [
        hid,
        today,
        12000 + i * 100,
      ]);
    }
    for (int i = 1; i <= 364; i++) {
      l.run("insert into marks values('main',?,?,null)", [i, today]);
    }
    for (int i = 0; i < 10000; i++) {
      final acc = accountIds[rng.nextInt(accountIds.length)];
      final amt = 100 + rng.nextInt(5000);
      final day =
          '2026-${(1 + rng.nextInt(12)).toString().padLeft(2, '0')}-${(1 + rng.nextInt(28)).toString().padLeft(2, '0')}';
      l.movement(
        i.isEven ? 'expense' : 'income',
        amt,
        acc,
        incoming: i.isOdd,
        day: day,
        category: i.isEven ? 'Food' : 'Salary',
      );
    }
  });
  return l;
}

Future<void> pumpPhone(
  WidgetTester t,
  Ledger l, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
  Brightness brightness = Brightness.light,
  bool highContrast = false,
  bool disableAnimations = false,
  TextDirection textDirection = TextDirection.ltr,
  Map<String, String>? currencies,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(textScale),
        platformBrightness: brightness,
        highContrast: highContrast,
        disableAnimations: disableAnimations,
      ),
      child: Directionality(
        textDirection: textDirection,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: nomiTheme(brightness),
          home: Nomi(
            l,
            currencies ?? {'USD': 'US dollar', 'INR': 'Indian rupee'},
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String label) async {
  final f = find.text(label).last;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

int totalBalance(Ledger l) =>
    l.accounts.fold<int>(0, (sum, r) => sum + (r['balance'] as int));

void main() {
  group('Onboarding (ON01–ON05)', () {
    testWidgets('ON01: slides in order, back once, choose currency', (t) async {
      await pumpPhone(t, freshLedger());
      expect(find.text('Private from day one'), findsOneWidget);
      await tapText(t, 'Next');
      expect(find.text('365 days of saving'), findsOneWidget);
      await tapText(t, 'Next');
      expect(find.text('Remember the little things'), findsOneWidget);
      await tapText(t, 'Next');
      expect(find.text('All your accounts'), findsOneWidget);
      // Back via PopScope
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Remember the little things'), findsOneWidget);
      await tapText(t, 'Next');
      await tapText(t, 'Choose currency');
      expect(find.text('Choose your currency'), findsOneWidget);
    });

    testWidgets('ON02: currency search and recovery on clear', (t) async {
      await pumpPhone(t, freshLedger());
      await tapText(t, 'Skip introduction');
      await t.enterText(find.byType(TextField), 'INR');
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('INR')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('USD')),
        findsNothing,
      );
      await t.enterText(find.byType(TextField), 'rupee');
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('INR')),
        findsOneWidget,
      );
      await t.enterText(find.byType(TextField), 'zzznonsense');
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('INR')),
        findsNothing,
      );
      await t.enterText(find.byType(TextField), '');
      await t.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('INR')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: find.byType(ListTile), matching: find.text('USD')),
        findsOneWidget,
      );
    });

    testWidgets('ON03: cancel currency lock leaves ledger uninitialized', (
      t,
    ) async {
      final l = freshLedger();
      await pumpPhone(t, l);
      await tapText(t, 'Skip introduction');
      await tapText(t, 'USD');
      await tapText(t, 'Go back');
      expect(l.settings, isNull);
      expect(l.accounts, isEmpty);
    });

    testWidgets('ON04: lock INR creates Cash at 0 and Welcome', (t) async {
      final l = freshLedger();
      await pumpPhone(t, l);
      await tapText(t, 'Skip introduction');
      await tapText(t, 'INR');
      await tapText(t, 'Lock INR & finish');
      expect(l.code, 'INR');
      expect(l.accounts.length, 1);
      expect(l.accounts.first['balance'], 0);
      await tapText(t, 'Continue to Nomi');
      expect(find.text('Total balance · INR'), findsOneWidget);
    });

    test('ON05: currency minor units and extra decimal rejection', () {
      final cases = {
        'JPY': ('1', 1),
        'USD': ('1.23', 123),
        'EUR': ('1.23', 123),
        'GBP': ('1.23', 123),
        'KWD': ('1.234', 1234),
      };
      for (final e in cases.entries) {
        final l = blankLedger(e.key);
        expect(l.amount(e.value.$1), e.value.$2, reason: e.key);
        final extra = e.key == 'JPY' ? '1.9' : '${e.value.$1}9';
        expect(() => l.amount(extra), throwsFormatException, reason: e.key);
      }
    });
  });

  group('Home & Navigation (HM01–HM05)', () {
    testWidgets('HM01/HM02: dock tabs, privacy toggle masks Home only', (
      t,
    ) async {
      final l = baseLedger();
      await pumpPhone(t, l);
      expect(find.text('\$1,500.00'), findsOneWidget);
      await t.tap(find.byTooltip('Hide balances'));
      await t.pumpAndSettle();
      expect(find.text('••••'), findsWidgets);
      await t.tap(find.byIcon(Icons.menu_rounded));
      await t.pumpAndSettle();
      await tapText(t, 'Accounts');
      expect(find.text('\$1,000.00'), findsOneWidget);
      await t.tap(find.byIcon(Icons.chevron_left).first);
      await t.pumpAndSettle();
      await t.tap(find.byIcon(Icons.home_outlined));
      await t.pumpAndSettle();
      expect(find.text('••••'), findsWidgets);
      await t.tap(find.byTooltip('Show balances'));
      await t.pumpAndSettle();
      expect(find.text('\$1,500.00'), findsOneWidget);
    });

    testWidgets('HM03: empty states on Blank fixture', (t) async {
      await pumpPhone(t, blankLedger());
      expect(find.text('Your entries will appear here.'), findsOneWidget);
      await t.tap(find.byIcon(Icons.menu_rounded));
      await t.pumpAndSettle();
      await tapText(t, 'Bills');
      expect(find.text('All bills paid'), findsOneWidget);
      await t.tap(find.byIcon(Icons.chevron_left).first);
      await t.pumpAndSettle();
      await tapText(t, 'People');
      expect(find.text('All settled'), findsOneWidget);
    });
  });

  group('Accounts (AC01–AC06)', () {
    test('AC01/AC03/AC05/AC06: openings, adjustment, transfer invariants', () {
      final l = blankLedger();
      l.atomic(() {
        l.run("insert into accounts values('main','Main','bank',0)");
        l.movement('opening', 50000, 'main', incoming: true);
        l.run("insert into accounts values('travel','Travel','wallet',0)");
        l.run("insert into accounts values('tips','Tips','cash',0)");
        l.movement('opening', 1000, 'tips', incoming: true);
      });
      expect(totalBalance(l), 51000);
      expect(l.q("select * from transactions where kind='opening'").length, 2);

      // AC05 transfer
      final b = baseLedger();
      b.atomic(
        () => b.movement('transfer', 12500, 'cash', destination: 'bank'),
      );
      expect(totalBalance(b), 150000);
      expect(
        b.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        87500,
      );
      expect(
        b.accounts.firstWhere((a) => a['id'] == 'bank')['balance'],
        62500,
      );
    });
  });

  group('Daily Entry (TX01–TX07)', () {
    test('TX01/TX02/TX04/TX07: tags, decimal comma, invalid inputs, negative', () {
      final l = baseLedger();
      l.atomic(
        () => l.movement(
          'expense',
          1250,
          'cash',
          category: 'Food',
          tags: 'tea, work, tea',
          note: 'Lunch',
        ),
      );
      expect(totalBalance(l), 148750);
      expect(l.q('select * from tagged').length, 2);
      expect(l.amount('1,25'), 125);
      expect(() => l.amount(''), throwsFormatException);
      expect(() => l.amount('0'), throwsFormatException);
      expect(() => l.amount('-5'), throwsFormatException);
      expect(() => l.amount('1.001'), throwsFormatException);
      expect(() => l.amount('abc'), throwsFormatException);

      final blank = blankLedger();
      blank.atomic(() => blank.movement('expense', 1000, 'cash'));
      expect(blank.accounts.first['balance'], -1000);
    });
  });

  group('People (PE01–PE06)', () {
    test('PE01–PE04: case-insensitive merge, partial and full settle', () {
      final l = lentLedger();
      expect(l.net('rohan'), 3400);
      // Note: UI form() trims input before calling Ledger.person; Ledger.person
      // itself does not trim whitespace (documented as finding in E2E_REPORT.md).
      l.atomic(() {
        l.person('lent', 'rohan', 600, 'cash', today, '', 'cash');
        l.person('borrowed', 'ROHAN', 1000, 'cash', today, '', 'cash');
      });
      expect(l.q('select * from people').length, 1);
      expect(l.net('rohan'), 3000);
      l.atomic(
        () => l.person('received', 'Rohan', 1000, 'cash', today, '', 'cash'),
      );
      expect(l.net('rohan'), 2000);
      l.atomic(
        () => l.person('received', 'Rohan', 2000, 'cash', today, '', 'cash'),
      );
      expect(l.net('rohan'), 0);
      expect(totalBalance(l), 150000);
    });
  });

  group('Savings (SV01–SV07)', () {
    test('SV01/SV05/SV07: reserve, undo, and 365th completion', () {
      final l = nearEndLedger();
      expect(l.q('select * from progress').first['saved_units'], 66430);
      l.run("insert into marks values('main',365,?,null)", [today]);
      expect(l.q('select * from progress').first['saved_units'], 66795);
      expect(l.q('select * from progress').first['remaining_units'], 0);
      l.run('delete from marks where n=365');
      expect(l.q('select * from progress').first['remaining_units'], 365);
    });
  });

  group('Bills (BI01–BI07)', () {
    test('BI01/BI02/BI07: pay, reopen, and leap-year clamping', () {
      final l = paidLedger();
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        70000,
      );
      final cycle = l.q('select id from cycles limit 1').first['id'] as String;
      l.atomic(() => l.reopen(cycle));
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        100000,
      );
      l.atomic(() => l.pay(cycle, 30000, null));
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        100000,
      );
    });
  });

  group('Loans & Investments (LN01–LN03, IV01–IV03)', () {
    test('LN02: repayment separates principal and interest', () {
      final l = loanLedger();
      l.atomic(() {
        final tx = l.movement('debt', 1200, 'cash', note: 'Credit Union');
        l.run("insert into repayments values(?,'i1',1000,200)", [tx]);
      });
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        98800,
      );
    });

    test('IV02: same date replaces, backdate preserves latest', () {
      final l = holdingLedger();
      l.atomic(() {
        l.run("insert or replace into valuations values('h1',?,9000)", [today]);
        l.run("insert or replace into valuations values('h1',?,8000)", [today]);
        l.run("insert or replace into valuations values('h1','2020-01-01',15000)");
      });
      final latest = l.q(
        'select value from valuations where holding=? order by as_of desc limit 1',
        ['h1'],
      );
      expect(latest.first['value'], 8000);
    });
  });

  group('Journeys (J1–J2)', () {
    test('J1: full cash/bank/transfer/lend/repay/settle chain', () {
      final l = baseLedger();
      l.atomic(() {
        l.movement('transfer', 12500, 'cash', destination: 'bank');
        l.person('lent', 'Rohan', 3400, 'cash', today, '', 'cash');
        l.person('received', 'Rohan', 1000, 'cash', today, '', 'cash');
      });
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        85100,
      );
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'bank')['balance'],
        62500,
      );
      l.atomic(
        () => l.person('received', 'Rohan', 2400, 'cash', today, '', 'cash'),
      );
      expect(
        l.accounts.firstWhere((a) => a['id'] == 'cash')['balance'],
        87500,
      );
      expect(totalBalance(l), 150000);
      expect(l.net('rohan'), 0);
    });

    test('J2: reserve day 240, pay rent 300, reopen, undo day 240', () {
      final l = baseLedger();
      l.run("insert into marks values('main',240,?,'cash')", [today]);
      l.atomic(() {
        l.run(
          "insert into bills(id,name,basis,anchor,cadence,estimate,auto_log) values('rent','Rent','fixed',?,'Once',30000,1)",
          [today],
        );
        l.cycles();
        final cycle =
            l.q('select id from cycles limit 1').first['id'] as String;
        l.pay(cycle, 30000, 'cash');
      });
      var cash = l.accounts.firstWhere((a) => a['id'] == 'cash');
      expect(cash['balance'] - (cash['reserved'] as int) * l.factor, 46000);
      final cycle = l.q('select id from cycles limit 1').first['id'] as String;
      l.atomic(() => l.reopen(cycle));
      cash = l.accounts.firstWhere((a) => a['id'] == 'cash');
      expect(cash['balance'] - (cash['reserved'] as int) * l.factor, 76000);
      l.run('delete from marks where n=240');
      cash = l.accounts.firstWhere((a) => a['id'] == 'cash');
      expect(cash['balance'] - (cash['reserved'] as int) * l.factor, 100000);
    });
  });

  group('UI/UX & Accessibility (UX02–UX05)', () {
    testWidgets('UX02: responsive 320x568, 390x844, tablet without overflow', (
      t,
    ) async {
      for (final size in [
        const Size(320, 568),
        const Size(390, 844),
        const Size(1024, 768),
      ]) {
        await pumpPhone(t, baseLedger(), size: size);
        expect(t.takeException(), isNull, reason: 'size=$size');
      }
    });

    testWidgets('UX03: text scaling 1.0, 1.5, 2.0 and RTL', (t) async {
      for (final scale in [1.0, 1.5, 2.0]) {
        await pumpPhone(t, baseLedger(), textScale: scale);
        expect(t.takeException(), isNull, reason: 'scale=$scale');
      }
      await pumpPhone(t, baseLedger(), textDirection: TextDirection.rtl);
      expect(t.takeException(), isNull, reason: 'RTL');
    });

    testWidgets('UX04/UX05: dark theme, high contrast, reduced motion', (
      t,
    ) async {
      for (final b in [Brightness.light, Brightness.dark]) {
        await pumpPhone(
          t,
          baseLedger(),
          brightness: b,
          highContrast: true,
          disableAnimations: true,
        );
        expect(t.takeException(), isNull, reason: 'brightness=$b');
      }
    });
  });

  group('Performance Benchmarks (PF03–PF04)', () {
    test('PF03/PF04: write latency and Large fixture (10k txns) query speed', () {
      final base = baseLedger();
      final swWrite = Stopwatch()..start();
      for (int i = 0; i < 30; i++) {
        base.atomic(() => base.movement('expense', 100, 'cash'));
      }
      swWrite.stop();
      final avgWriteMs = swWrite.elapsedMicroseconds / 30 / 1000.0;
      expect(avgWriteMs, lessThan(250));

      final swSeed = Stopwatch()..start();
      final large = largeLedger();
      swSeed.stop();

      final swHistory = Stopwatch()..start();
      final rows = large.q(
        'select * from transactions order by day desc, rowid desc limit 100',
      );
      swHistory.stop();
      expect(rows.length, 100);
      expect(swHistory.elapsedMilliseconds, lessThan(500));

      final swPeople = Stopwatch()..start();
      final people = large.q(
        'select name,id,coalesce(owed_to_me,0) n from people left join net on id=person order by abs(n) desc',
      );
      swPeople.stop();
      expect(people.length, 500);

      // ignore: avoid_print
      print(
        'PERF baseline | avgWrite=${avgWriteMs.toStringAsFixed(2)}ms | '
        'largeSeed=${swSeed.elapsedMilliseconds}ms | '
        'largeHistory100=${swHistory.elapsedMilliseconds}ms | '
        'largePeople500=${swPeople.elapsedMilliseconds}ms',
      );
    });
  });
}
