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
          const SizedBox(width: 12),
          Expanded(child: title('Nomi', 26)),
          IconButton(
            tooltip: hide ? 'Show balances' : 'Hide balances',
            onPressed: togglePrivacy,
            icon: Icon(hide ? Icons.visibility : Icons.visibility_off_outlined),
          ),
          IconButton.filledTonal(
            tooltip: 'Settings',
            onPressed: () => go('Settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      gap,
      GlassPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total balance · ${l.code}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                const Icon(Icons.account_balance_wallet_outlined),
              ],
            ),
            AnimatedSwitcher(
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...previous, ?current],
              ),
              duration: fb.duration(context, const Duration(milliseconds: 160)),
              child: KeyedSubtree(
                key: ValueKey(hide ? 'hidden' : total),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: title(hide ? '••••' : l.money(total), 38),
                ),
              ),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/wallet.png',
                  width: 60,
                  height: 52,
                  fit: BoxFit.cover,
                  cacheWidth: 240,
                ),
              ),
              title: const Text('Cash'),
              subtitle: Text(hide ? '••••' : l.money(cash['balance'])),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => go('Accounts'),
            ),
          ],
        ),
      ),
      gap,
      FilledButton.icon(
        onPressed: () => entry(),
        icon: const Icon(Icons.add),
        label: const Text('Add entry'),
      ),
      gap,
      Row(
        children: [
          for (final item in [
            ('Transfer', Icons.swap_horiz),
            ('People', Icons.people_outline),
            ('Bills', Icons.receipt_long_outlined),
          ])
            Expanded(
              child: TextButton(
                onPressed: () =>
                    item.$1 == 'Transfer' ? entry('Transfer') : go(item.$1),
                child: Column(
                  children: [
                    badge(item.$2),
                    const SizedBox(height: 6),
                    Text(item.$1, textAlign: TextAlign.center),
                  ],
                ),
              ),
            ),
        ],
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

  List<Widget> menu() {
    const destinations = [
      ('Accounts', Icons.account_balance_wallet_outlined, 'Cash & banks'),
      ('History', Icons.history, 'All activity'),
      ('People', Icons.people_outline, 'Lent & borrowed'),
      ('Bills', Icons.receipt_long_outlined, 'Upcoming dues'),
      ('Loans', Icons.account_balance_outlined, 'Repayments'),
      ('Investments', Icons.trending_up, 'Holdings & value'),
    ];
    return [
      LayoutBuilder(
        builder: (ctx, box) {
          final columns =
              box.maxWidth >= MediaQuery.textScalerOf(ctx).scale(320) ? 2 : 1;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final item in destinations)
                SizedBox(
                  width: (box.maxWidth - 12 * (columns - 1)) / columns,
                  child: Material(
                    color: Theme.of(ctx).colorScheme.surface.withAlpha(145),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                      side: const BorderSide(color: Colors.white54),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => go(item.$1),
                      child: Padding(
                        padding: const EdgeInsets.all(15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                badge(item.$2),
                                const Icon(Icons.north_east, size: 17),
                              ],
                            ),
                            const SizedBox(height: 10),
                            title(item.$1, 17),
                            Text(
                              item.$3,
                              style: Theme.of(ctx).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      gap,
      line(
        Icons.settings_outlined,
        'Settings',
        'Reminders, feedback & backup',
        () => go('Settings'),
      ),
    ];
  }

  List<Widget> history({int? limit, String? who, String? wallet}) {
    final rows = l.q(
      """select t.*,p.action,p.person,(select group_concat(tag,', ') from tagged where tx=t.id) labels from transactions t left join person_entries p on t.id=p.tx
 where (? is null or p.person=?) and (? is null or src=? or dst=?) order by t.day desc,t.rowid desc limit ?""",
      [who, who, wallet, wallet, wallet, limit ?? -1],
    );
    final names = wallets;
    return [
      if (rows.isEmpty)
        line(
          Icons.history,
          'Your entries will appear here.',
          '',
          null,
          plainIcon: true,
        ),
      for (final r in rows)
        line(
          r['src'] == null ? Icons.south_west : Icons.north_east,
          r['category'] ?? r['action'] ?? r['kind'],
          '${r["day"]} · ${r["person"] ?? names[r["src"] ?? r["dst"]]}',
          () => activityDetails(r, names),
          plainIcon: true,
          value:
              '${r["src"] == null
                  ? "+"
                  : r["dst"] == null
                  ? "−"
                  : "↔ "}${l.money(r["amount"])}',
        ),
    ];
  }

  Future<void> activityDetails(RecordMap row, Map<String, String> names) async {
    final fields = <String, String?>{
      'Date': row['day'],
      'Type': row['kind'],
      'Person': row['person'],
      'From': names[row['src']],
      'To': names[row['dst']],
      'Payment': row['mode'],
      'Tags': row['labels'],
      'Note': row['note'],
    };
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: title(
                      row['category'] ?? row['action'] ?? row['kind'],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              FittedBox(
                alignment: Alignment.centerLeft,
                fit: BoxFit.scaleDown,
                child: title(l.money(row['amount']), 32),
              ),
              gap,
              GlassPanel(
                child: Column(
                  children: [
                    for (final field in fields.entries)
                      if (field.value?.trim().isNotEmpty == true)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  field.key,
                                  style: TextStyle(
                                    color: Theme.of(ctx)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  field.value!,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
      notice('Add a second account in Menu → Accounts to transfer money.');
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
    summary(
      Icons.account_balance_wallet_outlined,
      'Across all accounts',
      l.money(l.accounts.fold<int>(0, (v, r) => v + (r['balance'] as int))),
    ),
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
      summary(Icons.account_balance_outlined, 'Balance', l.money(balance)),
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
      if (rows.isNotEmpty)
        summary(
          Icons.people_outline,
          'Owed to you',
          l.money(rows.fold<int>(0, (v, r) => v + max(0, r['n'] as int))),
          detail:
              'You owe ${l.money(rows.fold<int>(0, (v, r) => v + max(0, -(r["n"] as int))))}',
        ),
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
      summary(
        Icons.person_outline,
        'Balance',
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
      syncWidget();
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
            AspectRatio(aspectRatio: 1672 / 941, child: photo('save')),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: title('365-day challenge', 19)),
                      if (Platform.isAndroid)
                        IconButton(
                          tooltip: 'Add savings widget',
                          onPressed: pinWidget,
                          icon: const Icon(Icons.widgets_outlined),
                        ),
                    ],
                  ),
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
                  const SizedBox(height: 8),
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(17),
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
      if (rows.any((r) => r['paid_at'] == null))
        summary(
          Icons.receipt_long_outlined,
          'Pending · estimated total',
          l.money(
            rows
                .where((r) => r['paid_at'] == null)
                .fold<int>(
                  0,
                  (v, r) => v + ((r['actual'] as int?) ?? estimate(r)),
                ),
          ),
          detail: 'Next due ${rows.first["due"]}',
        ),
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
      summary(
        Icons.account_balance_outlined,
        'Outstanding principal',
        l.money(rows.fold<int>(0, (v, r) => v + (r['remaining'] as int))),
      ),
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

  List<Widget> investments() {
    final rows = l.q(
      'select h.*,v.value,v.as_of from holdings h join valuations v on h.id=v.holding where v.as_of=(select max(as_of) from valuations where holding=h.id)',
    );
    return [
      summary(
        Icons.trending_up,
        'Portfolio value',
        l.money(rows.fold<int>(0, (v, r) => v + (r['value'] as int))),
        detail:
            'Invested ${l.money(rows.fold<int>(0, (v, r) => v + (r["invested"] as int)))}',
      ),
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
      for (final r in rows)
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
}
