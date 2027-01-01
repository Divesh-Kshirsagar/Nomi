part of 'main.dart';

Map<String, String> options(String labels) => {
  for (final s in labels.split('|')) s: s,
};

extension Features on _State {
  List<Widget> home() {
    final rows = l.accounts;
    final total = rows.fold<int>(0, (n, r) => n + (r['balance'] as int));
    final cash = rows.firstWhere((r) => r['id'] == 'cash');
    final due = l
        .q(
          'select name,due from cycles join bills on bill=bills.id where paid_at is null order by due limit 1',
        )
        .firstOrNull;
    return [
      Row(
        children: [
          ClipOval(
            child: Image.asset('assets/icon.png', width: 44, height: 44),
          ),
          const Spacer(),
          IconButton(
            tooltip: hide ? 'Show balances' : 'Hide balances',
            onPressed: togglePrivacy,
            icon: Icon(hide ? Icons.visibility : Icons.visibility_off_outlined),
          ),
          IconButton.filledTonal(
            tooltip: 'Settings',
            onPressed: () => go('Settings'),
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      title('Nomi', 30),
      Text(
        'Total balance · ${l.code}',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      AnimatedSwitcher(
        duration: fb.duration(context, const Duration(milliseconds: 160)),
        child: KeyedSubtree(
          key: ValueKey('${hide ? "hidden" : total}'),
          child: title(hide ? '••••' : l.money(total), 36),
        ),
      ),
      FilledButton.icon(
        onPressed: () => entry(),
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      gap,
      GestureDetector(
        onTap: () => go('Accounts'),
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xffedc6a2),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 34),
                child: photo('wallet'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: GlassPanel(
                radius: 40,
                opaque: Theme.of(context).brightness == Brightness.dark,
                child: Row(
                  children: [
                    const Text('Cash'),
                    Expanded(
                      child: Text(
                        hide ? '••••' : l.money(cash['balance']),
                        textAlign: TextAlign.end,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      gap,
      if (due != null)
        line(
          Icons.event_outlined,
          due['name'],
          'Due ${due["due"]}',
          () => go('Bills'),
        ),
      Row(
        children: [
          Expanded(child: title('Recent activity', 20)),
          TextButton(
            onPressed: () => go('History'),
            child: const Text('See all'),
          ),
        ],
      ),
      if (!hide) ...history(limit: 5),
    ];
  }

  List<Widget> menu() => [
    for (final item in [
      ('Accounts', Icons.account_balance_wallet_outlined),
      ('People', Icons.people_outline),
      ('Bills', Icons.receipt_long_outlined),
      ('Loans', Icons.account_balance_outlined),
      ('Investments', Icons.trending_up),
      ('History', Icons.history),
      ('Settings', Icons.settings_outlined),
    ])
      line(item.$2, item.$1, '', () => go(item.$1)),
  ];
  List<Widget> history({int? limit, String? who, String? wallet}) {
    final rows = l.q(
      """select t.*,p.action,p.person,(select group_concat(tag,', ') from tagged where tx=t.id) labels from transactions t left join person_entries p on t.id=p.tx
 where (? is null or p.person=?) and (? is null or src=? or dst=?) order by t.day desc,t.rowid desc limit ?""",
      [who, who, wallet, wallet, wallet, limit ?? -1],
    );
    final names = wallets;
    return [
      if (rows.isEmpty) const Text('Your entries will appear here.'),
      for (final r in rows)
        line(
          r['src'] == null ? Icons.south_west : Icons.north_east,
          r['category'] ?? r['action'] ?? r['kind'],
          '${r["day"]} · ${r["person"] ?? names[r["src"] ?? r["dst"]]}',
          () async {
            await ask(
              r['kind'],
              [
                r['day'],
                if (r['src'] != null) 'From ${names[r["src"]]}',
                if (r['dst'] != null) 'To ${names[r["dst"]]}',
                l.money(r['amount']),
                r['mode'],
                r['labels'],
                r['note'],
              ].whereType<String>().join('\n'),
              'Close',
            );
          },
          value:
              '${r["src"] == null
                  ? "+"
                  : r["dst"] == null
                  ? "−"
                  : "↔ "}${l.money(r["amount"])}',
        ),
    ];
  }

  Future<void> entry([String? kind, String name = '', int? due]) async {
    final k =
        kind ??
        await choose(
          'Add entry',
          options('Expense|Income|Transfer|Lent|Borrowed'),
        );
    if (k == null) return;
    if (k == 'Transfer' && wallets.length < 2) {
      go('Accounts');
      notice('Add another account first.');
      return;
    }
    final personal = ['Lent', 'Borrowed', 'Received', 'Returned'].contains(k);
    await form(
      k,
      {
        'Amount': due == null ? '' : l.input(due.abs()),
        if (personal && name.isEmpty) 'Name': name,
        'Account': wallets,
        if (k == 'Transfer')
          'Destination': Map.fromEntries(wallets.entries.toList().reversed),
        if (!personal && k != 'Transfer') 'Category': '',
        'Payment mode': {
          'cash': 'Cash',
          'card': 'Card',
          'bank': 'Bank transfer',
          'wallet': 'Digital wallet',
        },
        if (!personal) 'Tags (comma separated)': '',
        'Note': '',
        'Date': today,
        if (personal) 'Follow up': '',
      },
      (v) {
        final n = l.amount(v['Amount']);
        if (due != null)
          require(
            n == due.abs(),
            'Enter the full amount or choose Partial repayment.',
          );
        if (personal) {
          final who = name.isEmpty ? v['Name'] as String : name;
          l.person(
            k.toLowerCase(),
            who,
            n,
            v['Account'],
            v['Date'],
            v['Note'],
            v['Payment mode'],
          );
          if (v['Follow up'] != '' && l.net(who.toLowerCase()) != 0) {
            l.run('delete from reminders where person=?', [who.toLowerCase()]);
            l.run(
              "insert into reminders(person,local_time,zone) values(?,?,'local')",
              [who.toLowerCase(), v['Follow up']],
            );
          }
          if (k == 'Received' || k == 'Returned') {
            _savedCue = l.net(who.toLowerCase()) == 0
                ? FeedbackEvent.settlementComplete
                : FeedbackEvent.partialRepayment;
          } else {
            _savedCue = FeedbackEvent.movementSaved;
          }
        } else {
          require(
            v['Destination'] != v['Account'],
            'Choose different accounts.',
          );
          l.movement(
            k.toLowerCase(),
            n,
            v['Account'],
            incoming: k == 'Income',
            destination: v['Destination'],
            day: v['Date'],
            note: v['Note'],
            mode: v['Payment mode'],
            category: v['Category'] ?? '',
            tags: v['Tags (comma separated)'],
          );
          _savedCue = FeedbackEvent.movementSaved;
        }
      },
    );
  }

  List<Widget> accounts() => [
    button(
      'Add account',
      () => form(
        'New account',
        {
          'Name': '',
          'Type': {'bank': 'Bank', 'cash': 'Cash', 'wallet': 'Wallet'},
          'Balance': '0',
        },
        (v) {
          require(
            v['Name'] != '' && !wallets.values.contains(v['Name']),
            'Use a unique account name.',
          );
          final id = keyId();
          l.run('insert into accounts values(?,?,?,0)', [
            id,
            v['Name'],
            v['Type'],
          ]);
          final balance = l.amount(v['Balance'], zero: true);
          if (balance > 0) l.movement('opening', balance, id, incoming: true);
        },
      ),
    ),
    gap,
    for (final a in l.accounts)
      line(Icons.account_balance_outlined, a['name'], a['kind'], () {
        accountId = a['id'];
        go('Account');
      }, value: l.money(a['balance'])),
    button('Transfer', () => entry('Transfer')),
  ];
  List<Widget> account() {
    final a = l.accounts.firstWhere((r) => r['id'] == accountId);
    final balance = a['balance'] as int;
    final reserved = (a['reserved'] as int) * l.factor;
    return [
      title(l.money(balance), 32),
      Text(
        'Reserved ${l.money(reserved)} · Available ${l.money(balance - reserved)}',
      ),
      gap,
      button(
        'Adjust balance',
        () => form('Counted balance', {'Balance': '', 'Note': ''}, (v) {
          final diff = l.amount(v['Balance'], zero: true) - balance;
          if (diff != 0)
            l.movement(
              'adjust',
              diff.abs(),
              accountId,
              incoming: diff > 0,
              note: v['Note'],
            );
        }),
      ),
      gap,
      ...history(wallet: accountId),
    ];
  }

  List<Widget> people() {
    final rows = l.q(
      'select name,id,owed_to_me n from people join net on id=person order by abs(n) desc',
    );
    return [
      Row(
        children: [
          Expanded(child: button('Lent', () => entry('Lent'))),
          const SizedBox(width: 10),
          Expanded(child: button('Borrowed', () => entry('Borrowed'))),
        ],
      ),
      gap,
      if (rows.every((r) => r['n'] == 0)) ...[
        illustration(4),
        title('All settled'),
      ],
      for (final r in rows)
        line(
          Icons.person_outline,
          r['name'],
          r['n'] == 0
              ? 'Settled'
              : r['n'] > 0
              ? 'Owes you'
              : 'You owe',
          () {
            personId = r['name'];
            go('Person');
          },
          value: l.money(r['n'].abs()),
        ),
    ];
  }

  List<Widget> person() {
    final id = personId.toLowerCase();
    final n = l.net(id);
    final action = n > 0 ? 'Received' : 'Returned';
    return [
      title(
        n == 0
            ? 'Settled'
            : '${n > 0 ? "Owes you" : "You owe"} ${l.money(n.abs())}',
      ),
      if (n != 0) ...[
        button('Partial repayment', () => entry(action, personId)),
        gap,
        button('Settle in full', () => entry(action, personId, n)),
        gap,
      ],
      ...history(who: id),
    ];
  }

  List<Widget> savings() {
    final c = l.q('select * from challenges').first;
    final p = l.q('select * from progress').first;
    final marked = l.q('select n from marks').map((r) => r['n']).toSet();
    final free = [
      for (int i = 1; i <= 365; i++)
        if (!marked.contains(i)) i,
    ];
    final seq = c['mode'] == 'sequence';
    final columns = ((min(620.0, MediaQuery.sizeOf(context).width) - 40) / 64)
        .floor()
        .clamp(1, 8);
    Future<void> mark(int n) async {
      final undo = marked.contains(n);
      if (!await ask(
        'Day $n',
        '${undo ? "Release" : "Reserve"} ${l.money(n * l.factor)}? Account totals stay unchanged.',
        undo ? 'Undo' : 'Mark saved',
      ))
        return;
      if (undo) {
        l.run('delete from marks where n=?', [n]);
        fb.emit(FeedbackEvent.dayUndone);
      } else {
        l.run("insert or ignore into marks values('main',?,?,?)", [
          n,
          today,
          c['wallet'],
        ]);
        fb.emit(
          marked.length + 1 >= 365
              ? FeedbackEvent.challengeCompleted
              : FeedbackEvent.dayConfirmed,
        );
      }
      refresh();
    }

    return [
      DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          color: Colors.white24,
          border: Border.all(color: Colors.white70),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            photo('save'),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  title('365-day challenge', 19),
                  title('${l.money(p["saved_units"] * l.factor)} saved', 26),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: marked.length / 365),
                    duration: fb.duration(
                      context,
                      const Duration(milliseconds: 280),
                    ),
                    curve: Curves.easeOutCubic,
                    builder: (_, progress, child) => LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  gap,
                  Text(
                    '${marked.length} of 365 days   ·   ${(marked.length * 100 / 365).round()}%   ·   ${l.streak} day streak',
                  ),
                  Text('${l.money(p["remaining_units"] * l.factor)} remaining'),
                ],
              ),
            ),
          ],
        ),
      ),
      gap,
      line(
        Icons.tune,
        seq ? 'Sequential' : 'Pick any day',
        wallets[c['wallet']] ?? 'No linked account',
        () => form(
          'Challenge settings',
          {
            'Order': seq
                ? options('Sequential|Any')
                : options('Any|Sequential'),
            'Reserve in': {
              c['wallet'] ?? '': wallets[c['wallet']] ?? 'Unlinked',
              '': 'Unlinked',
              ...wallets,
            },
          },
          (v) => l.run("update challenges set mode=?,wallet=?", [
            v['Order'] == 'Any' ? 'any' : 'sequence',
            v['Reserve in'] == '' ? null : v['Reserve in'],
          ]),
          hint: 'Changes apply to future marks.',
        ),
      ),
      if (free.isEmpty)
        title('Challenge complete!')
      else
        button(
          seq ? 'Save day ${free.first}' : 'Pick a random day',
          () => mark(seq ? free.first : free[Random().nextInt(free.length)]),
        ),
      gap,
      for (int start = 1; start <= 365; start += columns)
        Padding(
          padding: const EdgeInsets.only(bottom: 9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (int n = start; n < start + columns; n++)
                if (n > 365)
                  const SizedBox.square(dimension: 52)
                else
                  Semantics(
                    selected: marked.contains(n),
                    label: 'Day $n, ${l.money(n * l.factor)}',
                    child: TextButton(
                      style: TextButton.styleFrom(
                        shape: CircleBorder(
                          side: BorderSide(color: Colors.white54),
                        ),
                        fixedSize: const Size.square(52),
                        minimumSize: const Size.square(48),
                        padding: EdgeInsets.zero,
                        backgroundColor: marked.contains(n)
                            ? Theme.of(context).colorScheme.primary
                            : Colors.white24,
                        foregroundColor: marked.contains(n)
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                      onPressed:
                          seq && !marked.contains(n) && n != free.firstOrNull
                          ? null
                          : () => mark(n),
                      child: AnimatedSwitcher(
                        duration: fb.duration(
                          context,
                          const Duration(milliseconds: 180),
                        ),
                        transitionBuilder: (child, a) => ScaleTransition(
                          scale: Tween(begin: 0.72, end: 1.0).animate(a),
                          child: FadeTransition(opacity: a, child: child),
                        ),
                        child: Text('$n', key: ValueKey(marked.contains(n))),
                      ),
                    ),
                  ),
            ],
          ),
        ),
    ];
  }

  Future<void> addBill() async {
    final basis = await choose('Bill type', {
      'fixed': 'Fixed',
      'variable': 'Variable',
      'unit': 'Deliveries by unit',
      'meter': 'Metered usage',
    });
    if (basis == null) return;
    final usage = ['meter', 'unit'].contains(basis);
    await form(
      'New bill',
      {
        'Name': '',
        'First due': today,
        'Repeat': options('Monthly|Once|Weekly|Daily'),
        if (usage) 'Rate per unit': '' else 'Estimate': '0',
        'Log expense': true,
      },
      (v) {
        require(v['Name'] != '', 'Enter a name.');
        final rate = v['Rate per unit'];
        if (usage) scaled(rate, 6);
        l.run(
          'insert into bills(id,name,basis,anchor,cadence,estimate,rate_decimal,auto_log) values(?,?,?,?,?,?,?,?)',
          [
            keyId(),
            v['Name'],
            basis,
            v['First due'],
            v['Repeat'],
            usage ? 0 : l.amount(v['Estimate'], zero: true),
            rate,
            v['Log expense'] ? 1 : 0,
          ],
        );
        l.cycles();
      },
    );
  }

  List<Widget> bills() {
    final rows = l.q(
      'select b.*,c.id cycle,c.due,c.actual,c.paid_at from bills b join cycles c on b.id=c.bill order by paid_at is not null,case when paid_at is null then due end,paid_at desc',
    );
    return [
      button('Add bill', addBill),
      gap,
      if (rows.every((r) => r['paid_at'] != null)) ...[
        illustration(5),
        title('All bills paid'),
      ],
      for (final r in rows)
        line(
          Icons.receipt_long_outlined,
          r['name'],
          '${r["paid_at"] == null ? (r["due"].compareTo(today) < 0 ? "Overdue" : "Due") : "Paid"} · ${r["due"]}',
          r['paid_at'] == null
              ? () => bill(r)
              : () async {
                  if (await ask(
                    'Reopen ${r["name"]}?',
                    'This returns the cycle to pending and removes any expense created for this payment.',
                    'Reopen',
                  )) {
                    l.atomic(() => l.reopen(r['cycle']));
                    refresh();
                  }
                },
          value: l.money(r['actual'] ?? estimate(r)),
        ),
    ];
  }

  int estimate(RecordMap r) {
    if (r['rate_decimal'] == null) return r['estimate'];
    final units = l
        .q('select quantity_decimal from usage where cycle=?', [r['cycle']])
        .fold(
          BigInt.zero,
          (a, u) => a + BigInt.from(scaled(u['quantity_decimal'], 6)),
        );
    final raw =
        units *
        BigInt.from(scaled(r['rate_decimal'], 6)) *
        BigInt.from(l.factor);
    return ((raw + BigInt.from(500000000000)) ~/ BigInt.from(1000000000000))
        .toInt();
  }

  Future<void> bill(RecordMap r) async {
    final id = r['cycle'];
    if (r['rate_decimal'] != null) {
      final meter = r['basis'] == 'meter';
      final key = await choose(r['name'], {
        'add': meter ? 'Record meter change' : 'Add delivery',
        'pay': 'Review and pay ${l.money(estimate(r))}',
      });
      if (key == null) return;
      if (key == 'add') {
        await form(
          'Record usage',
          {
            'Date': today,
            if (meter) ...{
              'Reading before': '',
              'Reading now': '',
            } else
              'Quantity': '',
          },
          (v) {
            var qty = v['Quantity'];
            if (meter) {
              final diff =
                  scaled(v['Reading now'], 6) -
                  scaled(v['Reading before'], 6, zero: true);
              require(diff > 0, 'Reading must increase.');
              qty =
                  '${diff ~/ 1000000}.${(diff % 1000000).toString().padLeft(6, "0")}';
            }
            scaled(qty, 6);
            l.run('insert into usage values(?,?,?,?,?,?)', [
              keyId(),
              id,
              v['Date'],
              qty,
              r['rate_decimal'],
              v['Reading now'],
            ]);
          },
        );
        return;
      }
    }
    await form(
      r['name'],
      {
        'Amount': l.input(estimate(r)),
        'Pay from': wallets,
        'Log expense': r['auto_log'] == 1,
      },
      (v) {
        l.pay(
          id,
          l.amount(v['Amount'], zero: true),
          v['Log expense'] ? v['Pay from'] : null,
        );
        _savedCue = FeedbackEvent.billPaid;
      },
      action: 'Mark as paid',
      image:
          RegExp(
            'power|electric|light',
            caseSensitive: false,
          ).hasMatch(r['name'])
          ? 'power'
          : null,
      hint:
          'Due ${r["due"]}. Turn off expense logging to leave your balance unchanged.',
    );
  }

  List<Widget> loans() {
    final rows = l.q(
      'select d.*,d.principal-coalesce(sum(r.principal),0) remaining from debts d left join installments i on d.id=i.debt left join repayments r on r.installment=i.id group by d.id',
    );
    return [
      button(
        'Add loan',
        () => form(
          'Outstanding loan',
          {
            'Lender': '',
            'Principal': '',
            'Installments': '1',
            'First due': today,
          },
          (v) {
            final n = int.tryParse(v['Installments']) ?? 0;
            final total = l.amount(v['Principal']);
            require(
              n > 0 && n <= 600 && n <= total && v['Lender'] != '',
              'Enter a lender and 1–600 installments.',
            );
            final id = keyId();
            final d = DateTime.parse(v['First due']);
            l.run('insert into debts values(?,?,?,?)', [
              id,
              v['Lender'],
              total,
              today,
            ]);
            for (int i = 0; i < n; i++) {
              final due = DateTime(
                d.year,
                d.month + i,
                min(d.day, DateTime(d.year, d.month + i + 1, 0).day),
              );
              l.run('insert into installments values(?,?,?,?)', [
                keyId(),
                id,
                date(due),
                total ~/ n + (i < total % n ? 1 : 0),
              ]);
            }
          },
          hint: 'Split current principal into monthly installments. This does not change account balances.',
        ),
      ),
      gap,
      for (final r in rows) ...[
        title(r['lender']),
        Text('${l.money(r["remaining"])} outstanding'),
        gap,
        for (final i in l.q(
          'select i.*,expected-coalesce(sum(principal),0) balance from installments i left join repayments on i.id=installment where debt=? group by i.id order by due',
          [r['id']],
        ))
          line(
            Icons.event,
            i['due'],
            i['balance'] == 0 ? 'Paid' : 'Record repayment',
            i['balance'] == 0
                ? null
                : () => form(
                    'Repayment',
                    {
                      'Principal': l.input(i['balance']),
                      'Interest': '0',
                      'Account': wallets,
                      'Date': today,
                    },
                    (v) {
                      final p = l.amount(v['Principal']),
                          interest = l.amount(v['Interest'], zero: true);
                      require(
                        p <= i['balance'],
                        'Exceeds installment balance.',
                      );
                      final tx = l.movement(
                        'debt',
                        p + interest,
                        v['Account'],
                        day: v['Date'],
                        note: r['lender'],
                      );
                      l.run('insert into repayments values(?,?,?,?)', [
                        tx,
                        i['id'],
                        p,
                        interest,
                      ]);
                      _savedCue = FeedbackEvent.valueUpdated;
                    },
                  ),
            value: l.money(i['balance']),
          ),
        for (final p in l.q(
          'select day,principal,interest from installments i join repayments on i.id=installment join transactions t on t.id=tx where debt=? order by day desc',
          [r['id']],
        ))
          Text(
            '${p["day"]}  ·  ${l.money(p["principal"])} + ${l.money(p["interest"])} interest',
          ),
      ],
    ];
  }

  List<Widget> investments() => [
    button(
      'Add investment',
      () => form(
        'Manual holding',
        {
          'Name': '',
          'Type': options(
            'Mutual fund|Stock|Fixed deposit|Bond|Gold / commodity',
          ),
          'Cost': '',
          'Value': '',
        },
        (v) {
          require(v['Name'] != '', 'Enter a name.');
          final id = keyId();
          l.run('insert into holdings values(?,?,?,?)', [
            id,
            v['Name'],
            v['Type'],
            l.amount(v['Cost']),
          ]);
          l.run('insert into valuations values(?,?,?)', [
            id,
            today,
            l.amount(v['Value'], zero: true),
          ]);
        },
      ),
    ),
    gap,
    for (final r in l.q(
      'select h.*,v.value,v.as_of from holdings h join valuations v on h.id=v.holding where v.as_of=(select max(as_of) from valuations where holding=h.id)',
    ))
      line(
        Icons.trending_up,
        r['name'],
        '${r["kind"]} · ${r["as_of"]}\nCost ${l.money(r["invested"])}\nChange ${l.money(r["value"] - r["invested"])}',
        () => form(
          'Update valuation',
          {'Value': l.input(r['value']), 'Date': today},
          (v) {
            l.run('insert or replace into valuations values(?,?,?)', [
              r['id'],
              v['Date'],
              l.amount(v['Value'], zero: true),
            ]);
            _savedCue = FeedbackEvent.valueUpdated;
          },
        ),
        value: l.money(r['value']),
      ),
  ];
}
