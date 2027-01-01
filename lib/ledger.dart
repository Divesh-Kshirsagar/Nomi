import 'dart:math';
import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';
import 'package:intl/intl.dart';

typedef RecordMap = Map<String, dynamic>;
String date(DateTime d) => d.toIso8601String().substring(0, 10);
String get today => date(DateTime.now());
String keyId([int length = 16]) {
  final rng = Random.secure();
  return base64UrlEncode(List.generate(length, (_) => rng.nextInt(256)));
}

void require(bool ok, String message) {
  if (!ok) throw FormatException(message);
}

int scaled(String raw, int digits, {bool zero = false}) {
  final text = raw.trim().replaceAll(',', '.');
  final parts = text.split('.');
  require(
    RegExp(r'^\d+(\.\d+)?$').hasMatch(text) &&
        (parts.length == 1 || parts.last.length <= digits),
    'Enter an amount with up to $digits decimal places.',
  );
  final value = int.tryParse(
    parts.first + (parts.length == 1 ? '' : parts.last).padRight(digits, '0'),
  );
  require(
    value != null && value <= 90000000000000 && (zero || value > 0),
    'Enter a valid amount.',
  );
  return value!;
}

class Ledger {
  final Database db;
  Ledger(this.db, String schema) {
    db.execute('pragma foreign_keys=on');
    final version = q('pragma user_version').first.values.first;
    if (version == 0) {
      atomic(() => db.execute(schema));
    } else if (version == 1) {
      atomic(() {
        run(
          'CREATE TABLE stopped_bills(bill TEXT PRIMARY KEY REFERENCES bills) STRICT',
        );
        run('pragma user_version=2');
      });
    }
  }
  ResultSet q(String sql, [List<Object?> args = const []]) =>
      db.select(sql, args);
  void run(String sql, [List<Object?> args = const []]) =>
      db.execute(sql, args);
  void atomic(void Function() work) {
    run('begin immediate');
    try {
      work();
      run('commit');
    } catch (_) {
      run('rollback');
      rethrow;
    }
  }

  RecordMap? get settings => q('select * from settings').firstOrNull;
  late int digits;
  late String code;
  late NumberFormat format;
  int get factor => pow(10, digits).toInt();
  void load() {
    code = settings!['currency'];
    digits = settings!['digits'];
    format = NumberFormat.simpleCurrency(name: code, decimalDigits: digits);
  }

  String money(int n) => format.format(n / factor);
  String input(int n) =>
      '${n ~/ factor}${digits == 0 ? '' : '.${(n % factor).toString().padLeft(digits, "0")}'}';
  int amount(String s, {bool zero = false}) => scaled(s, digits, zero: zero);
  void start(String currency, String zone) {
    atomic(() {
      run('insert into settings values(1,?,?,?,?,?,0)', [
        keyId(),
        currency,
        NumberFormat.simpleCurrency(name: currency).decimalDigits,
        DateTime.now().toUtc().toIso8601String(),
        zone,
      ]);
      run("insert into accounts values('cash','Cash','cash',0)");
      run("insert into challenges values('main',?,'any',null)", [today]);
    });
    load();
  }

  ResultSet get accounts => q(
    'select a.*, balance,coalesce((select sum(n) from marks where wallet=a.id),0) reserved from accounts a join balances using(id)',
  );
  int net(String person) =>
      q('select owed_to_me from net where person=?', [
        person,
      ]).firstOrNull?['owed_to_me'] ??
      0;
  String movement(
    String kind,
    int value,
    String account, {
    bool incoming = false,
    String? destination,
    String? day,
    String note = '',
    String category = '',
    String mode = 'cash',
    String tags = '',
  }) {
    final tx = keyId();
    if (category.isNotEmpty) {
      run('insert or ignore into categories values(?,?,null)', [
        category,
        category,
      ]);
    }
    run('insert into transactions values(?,?,?,?,?,?,?,?,?)', [
      tx,
      kind,
      incoming ? null : account,
      incoming ? account : destination,
      value,
      day ?? today,
      category.isEmpty ? null : category,
      mode,
      note,
    ]);
    for (final tag
        in tags
            .split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet()) {
      run('insert or ignore into tags values(?,?)', [tag, tag]);
      run('insert into tagged values(?,?)', [tx, tag]);
    }
    return tx;
  }

  void person(
    String action,
    String name,
    int n,
    String account,
    String day,
    String note,
    String mode,
  ) {
    name = name.trim();
    require(name.isNotEmpty, 'Enter a name.');
    final id = name.toLowerCase();
    final due = net(id);
    if (action == 'received') {
      require(n <= due, 'Amount exceeds what they owe.');
    }
    if (action == 'returned') {
      require(n <= -due, 'Amount exceeds what you owe.');
    }
    run('insert or ignore into people values(?,?,null)', [id, name]);
    final tx = movement(
      'person',
      n,
      account,
      incoming: action == 'received' || action == 'borrowed',
      day: day,
      note: note,
      mode: mode,
    );
    run('insert into person_entries values(?,?,?)', [tx, id, action]);
    if (net(id) == 0) run('delete from reminders where person=?', [id]);
  }

  void cycles() {
    for (final b in q(
      'select * from bills where id not in (select bill from stopped_bills)',
    )) {
      final start = DateTime.parse(b['anchor']);
      for (int i = 0; ; i++) {
        DateTime due = start;
        switch (b['cadence']) {
          case 'Daily':
            due = DateTime(start.year, start.month, start.day + i);
          case 'Weekly':
            due = DateTime(start.year, start.month, start.day + i * 7);
          case 'Monthly':
            due = DateTime(
              start.year,
              start.month + i,
              min(start.day, DateTime(start.year, start.month + i + 1, 0).day),
            );
        }
        final d = date(due);
        run(
          'insert or ignore into cycles(id,bill,period_start,due) values(?,?,?,?)',
          ['${b["id"]}-$d', b['id'], d, d],
        );
        if (b['cadence'] == 'Once') break;
        if (d.compareTo(today) > 0 &&
            q('select paid_at from cycles where bill=? and period_start=?', [
                  b['id'],
                  d,
                ]).first['paid_at'] ==
                null) {
          break;
        }
      }
    }
  }

  void stopBill(String bill) {
    atomic(() {
      run('insert or ignore into stopped_bills values(?)', [bill]);
      _removeBillCycles(bill, pendingOnly: true);
    });
  }

  void deleteBill(String bill) {
    atomic(() {
      final expenses = q(
        "select expense from cycles where bill=? and expense is not null",
        [bill],
      );
      _removeBillCycles(bill, pendingOnly: false);
      for (final row in expenses) {
        run('delete from tagged where tx=?', [row['expense']]);
        run("delete from transactions where id=? and kind='expense'", [
          row['expense'],
        ]);
      }
      run('delete from stopped_bills where bill=?', [bill]);
      run('delete from bills where id=?', [bill]);
    });
  }

  void _removeBillCycles(String bill, {required bool pendingOnly}) {
    final where = pendingOnly ? 'bill=? and paid_at is null' : 'bill=?';
    final cycles = 'select id from cycles where $where';
    run('delete from reminders where cycle in ($cycles)', [bill]);
    run('delete from usage where cycle in ($cycles)', [bill]);
    run('delete from cycles where $where', [bill]);
  }

  void reopen(String cycle) {
    final row = q(
      'select expense from cycles where id=? and paid_at is not null and bill not in (select bill from stopped_bills)',
      [cycle],
    ).firstOrNull;
    if (row == null) return;
    run('update cycles set paid_at=null,expense=null where id=?', [cycle]);
    if (row['expense'] != null) {
      run("delete from transactions where id=? and kind='expense'", [
        row['expense'],
      ]);
    }
  }

  void pay(String cycle, int actual, String? account) {
    final bill = q(
      'select b.name from cycles c join bills b on b.id=c.bill where c.id=? and paid_at is null',
      [cycle],
    );
    require(bill.isNotEmpty, 'Already paid.');
    final tx = account == null || actual == 0
        ? null
        : movement(
            'expense',
            actual,
            account,
            category: bill.first['name'],
            note: 'Bill payment',
          );
    run('update cycles set paid_at=?,actual=?,expense=? where id=?', [
      today,
      actual,
      tx,
      cycle,
    ]);
    cycles();
  }

  int get savedDays => q('select count(*) n from marks').first['n'] as int;

  int get streak {
    final days = q('select distinct saved_on from marks')
        .map((r) => r['saved_on'])
        .toSet();
    final now = DateTime.now();
    final offset = days.contains(today) ? 0 : 1;
    int n = 0;
    while (days.contains(
      date(DateTime(now.year, now.month, now.day - n - offset)),
    )) {
      n++;
    }
    return n;
  }

  // Keep parent rows before children. Never run SQL supplied by a backup.
  static const tables = [
    'settings',
    'accounts',
    'categories',
    'transactions',
    'tags',
    'tagged',
    'people',
    'person_entries',
    'bills',
    'stopped_bills',
    'cycles',
    'usage',
    'debts',
    'installments',
    'repayments',
    'holdings',
    'valuations',
    'challenges',
    'marks',
    'reminders',
  ];
  RecordMap snapshot() => {
    for (final t in tables)
      t: q('select * from $t ${t == "marks" ? "order by n" : ""}')
          .map((r) => r.values.toList())
          .toList(),
  };
  void restore(RecordMap data) {
    require(settings == null, 'Restore requires a fresh installation.');
    atomic(() {
      // Previous picks may be out of order if the user later selected sequence mode.
      var sequential = false;
      for (final t in tables) {
        final length = q('pragma table_info($t)').length;
        final sql =
            'insert into $t values (${List.filled(length, "?").join(",")})';
        // Backups created before bill discontinuation have no such table.
        final rows = t == 'stopped_bills' && !data.containsKey(t)
            ? const []
            : data[t] as List;
        for (final row in rows) {
          final values = List<Object?>.from(row);
          if (t == 'challenges' && values[2] == 'sequence') {
            sequential = true;
            values[2] = 'any';
          }
          run(sql, values);
        }
      }
      if (sequential) run("update challenges set mode='sequence'");
      require(
        settings != null &&
            settings!['digits'] ==
                NumberFormat.simpleCurrency(name: settings!['currency'])
                    .decimalDigits &&
            accounts.any((r) => r['id'] == 'cash') &&
            q("select id from challenges where id='main'").isNotEmpty &&
            q('select * from challenges').length == 1 &&
            q('pragma foreign_key_check').isEmpty &&
            q('pragma integrity_check').first.values.first == 'ok',
        'Invalid backup.',
      );
      load();
    });
  }
}
