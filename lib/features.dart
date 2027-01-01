part of 'main.dart';

Map<String, String> options(String labels) => {
  for (final s in labels.split('|')) s: s,
};

extension _Features on _State {
  Widget starter() => guide(
    Icons.account_balance_wallet_outlined,
    'Set up your accounts',
    'Start with your cash balance, then add a bank account or digital wallet.',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        button('Set starting cash', () {
          accountId = 'cash';
          go('Account');
        }),
        if (page == 'Home')
          TextButton(
            onPressed: () => go('Accounts'),
            child: const Text('Add a bank or wallet'),
          ),
      ],
    ),
  );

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
          const SizedBox(width: NomiSpace.md),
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
      if (!hide &&
          rows.length == 1 &&
          l.q('select 1 from transactions limit 1').isEmpty)
        starter(),
    ];
  }

  List<Widget> menu() {
    const destinations = [
      ('Accounts', Icons.account_balance_wallet_outlined, 'Cash & banks'),
      ('History', Icons.history, 'All activity'),
      ('People', Icons.people_outline, 'Money lent, borrowed & repayments'),
      ('Bills', Icons.receipt_long_outlined, 'Upcoming dues'),
      ('Loans', Icons.account_balance_outlined, 'Principal, EMIs & interest'),
      ('Investments', Icons.trending_up, 'Manual valuations'),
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
      line(
        Icons.info_outline,
        'About',
        'Version, privacy & licenses',
        () => go('About'),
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
        if (due != null) {
          require(
            n == due.abs(),
            'Enter the full amount or choose Partial repayment.',
          );
        }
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
    if (wallets.length == 1 &&
        l.q('select 1 from transactions limit 1').isEmpty)
      starter(),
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
          if (diff != 0) {
            l.movement(
              'adjust',
              diff.abs(),
              accountId,
              incoming: diff > 0,
              note: v['Note'],
            );
          }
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
    if (rows.isEmpty) {
      return [
        guide(
          Icons.people_outline,
          'No one tracked yet',
          'Log money lent or borrowed, repayments and follow-up reminders. Use unique names for people with the same name.',
          button('Add entry', () async {
            final kind = await choose('People', options('Lent|Borrowed'));
            if (kind != null && mounted) await entry(kind);
          }),
        ),
      ];
    }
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

  Widget savings() {
    final c = l.q('select * from challenges').first;
    final p = l.q('select * from progress').first;
    final marked = l.q('select n from marks').map((r) => r['n']).toSet();
    final next = Iterable<int>.generate(
      365,
      (i) => i + 1,
    ).where((day) => !marked.contains(day)).firstOrNull;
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
        animate: false,
      )) {
        return;
      }
      celebration = null;
      if (undo) {
        l.run('delete from marks where n=?', [n]);
        fb.emit(FeedbackEvent.dayUndone);
      } else {
        l.run("insert or ignore into marks values('main',?,?,?)", [
          n,
          today,
          c['wallet'],
        ]);
        final count = marked.length + 1;
        final saved = p['saved_units'] as int;
        final milestones = [
          if ([7, 30, 100, 365].contains(count)) '$count days completed!',
          if (count == 183) 'Halfway through the challenge!',
          if (saved < 10000 && saved + n >= 10000)
            '${l.money(10000 * l.factor)} saved!',
        ];
        if (milestones.isNotEmpty) celebration = milestones.join(' · ');
        fb.emit(
          celebration != null
              ? FeedbackEvent.challengeCompleted
              : FeedbackEvent.dayConfirmed,
        );
      }
      refresh();
      syncWidget();
    }

    final colors = Theme.of(context).colorScheme;
    final streak = l.streak;
    void challengeSettings() => form(
      'Challenge settings',
      {
        'Order': seq ? options('Sequential|Any') : options('Any|Sequential'),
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
      hint:
          'Choose days in order or pick any amount that fits. Linking an '
          'account reserves savings without moving money. Changes apply to future days.',
    );

    final header = <Widget>[
      GlassPanel(
        opaque: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text('Total saved', style: NomiType.subtitle),
                ),
                if (Platform.isAndroid)
                  IconButton(
                    tooltip: 'Add savings widget',
                    onPressed: pinWidget,
                    icon: const Icon(Icons.widgets_outlined),
                  ),
                IconButton(
                  tooltip: 'Challenge settings',
                  onPressed: challengeSettings,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: title(l.money(p['saved_units'] * l.factor), 36),
              ),
            ),
            Text(
              'Goal ${l.money(66795 * l.factor)}',
              style: NomiType.caption.copyWith(color: colors.onSurfaceVariant),
            ),
            gap,
            LinearProgressIndicator(
              value: marked.length / 365,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              semanticsLabel: 'Days saved',
            ),
            const SizedBox(height: NomiSpace.md),
            Wrap(
              spacing: NomiSpace.lg,
              runSpacing: NomiSpace.xs,
              children: [
                Text('${marked.length} of 365 days', style: NomiType.subtitle),
                if (streak > 0)
                  Text('$streak-day streak', style: NomiType.caption),
              ],
            ),
            if (celebration != null) ...[
              gap,
              Semantics(
                liveRegion: true,
                child: Text(celebration!, style: NomiType.subtitle),
              ),
            ],
          ],
        ),
      ),
      gap,
      if (next != null)
        button(
          marked.isEmpty && next == 1
              ? 'Mark your first day'
              : 'Save day $next · ${l.money(next * l.factor)}',
          () => mark(next),
        )
      else
        title('Challenge complete!'),
      gap,
      title('Savings days', 20),
      Text(
        seq
            ? 'Save in order. Tap a saved day to undo.'
            : 'Pick any day. Tap a saved day to undo.',
        style: NomiType.caption.copyWith(color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: NomiSpace.sm),
    ];
    final dayStyle = TextButton.styleFrom(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: const BorderSide(color: Colors.white54),
      ),
      fixedSize: const Size.square(52),
      minimumSize: const Size.square(48),
      padding: EdgeInsets.zero,
      animationDuration: Duration.zero,
      splashFactory: NoSplash.splashFactory,
      backgroundColor: Colors.white24,
      foregroundColor: colors.onSurface,
    );
    final savedStyle = dayStyle.copyWith(
      backgroundColor: WidgetStatePropertyAll(colors.primary),
      foregroundColor: WidgetStatePropertyAll(colors.onPrimary),
    );
    return CustomScrollView(
      controller: scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          sliver: SliverList.list(children: header),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: 61,
            ),
            itemCount: 365,
            addAutomaticKeepAlives: false,
            addRepaintBoundaries: false,
            itemBuilder: (context, index) {
              final day = index + 1;
              final selected = marked.contains(day);
              final enabled = !seq || selected || day == next;
              return Center(
                child: Semantics(
                  selected: selected,
                  label: 'Day $day, $day ${l.code}',
                  child: TextButton(
                    style: selected ? savedStyle : dayStyle,
                    onPressed: enabled ? () => mark(day) : null,
                    child: Text('$day'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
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
    final rows = l.q('''
      select b.*, c.id cycle, c.due, c.actual, c.paid_at,
             s.bill is not null as stopped
      from bills b
      left join cycles c on b.id=c.bill and (
        c.paid_at is not null or c.id = (
          select pending.id from cycles pending
          where pending.bill=b.id and pending.paid_at is null
          order by pending.due, pending.period_start
          limit 1
        )
      )
      left join stopped_bills s on s.bill=b.id
      order by c.id is null or c.paid_at is not null, c.due, c.paid_at desc
    ''');
    final pending = rows
        .where((row) => row['cycle'] != null && row['paid_at'] == null)
        .toList();
    return [
      if (pending.isNotEmpty)
        summary(
          Icons.receipt_long_outlined,
          'Next payments · estimated total',
          l.money(
            pending.fold<int>(
              0,
              (total, row) =>
                  total + ((row['actual'] as int?) ?? estimate(row)),
            ),
          ),
          detail: 'Next due ${pending.first["due"]}',
        ),
      if (rows.isEmpty)
        guide(
          Icons.receipt_long_outlined,
          'No bills yet',
          'Track fixed bills, variable amounts, daily deliveries like milk, or meter readings.',
          button('Add first bill', addBill),
        )
      else if (pending.isNotEmpty)
        button('Add bill', addBill)
      else ...[
        illustration(5),
        guide(
          Icons.done_all,
          'All bills settled ✓',
          'Nothing due right now.',
          button('Add a bill', addBill),
        ),
      ],
      gap,
      for (final r in rows) billRow(r),
    ];
  }

  Widget billRow(RecordMap row) {
    final stopped = row['stopped'] == 1;
    final hasCycle = row['cycle'] != null;
    final paid = row['paid_at'] != null;
    final name = row['name'] as String;
    final billId = row['id'] as String;
    final status = !hasCycle
        ? 'Discontinued'
        : paid
        ? stopped
              ? 'Paid · Discontinued'
              : 'Paid'
        : row['due'].compareTo(today) < 0
        ? 'Overdue'
        : 'Due';

    return line(
      Icons.receipt_long_outlined,
      name,
      [
        status,
        if (hasCycle) row['due'],
        if (hasCycle) l.money(row['actual'] ?? estimate(row)),
      ].join(' · '),
      stopped || !hasCycle
          ? null
          : paid
          ? () => reopenBill(row)
          : () => bill(row),
      trailing: PopupMenuButton<String>(
        tooltip: 'Manage $name',
        onSelected: (action) => manageBill(billId, name, action),
        itemBuilder: (_) => [
          if (!stopped && row['cadence'] != 'Once')
            const PopupMenuItem(value: 'stop', child: Text('Discontinue bill')),
          const PopupMenuItem(value: 'delete', child: Text('Delete bill')),
        ],
      ),
    );
  }

  Future<void> reopenBill(RecordMap row) async {
    if (await ask(
          'Reopen ${row["name"]}?',
          'This returns the cycle to pending and removes any expense created for this payment.',
          'Reopen',
        ) &&
        mounted) {
      l.atomic(() => l.reopen(row['cycle']));
      refresh();
    }
  }

  Future<void> manageBill(String id, String name, String action) async {
    final stop = action == 'stop';
    final confirmed = await ask(
      stop ? 'Discontinue $name?' : 'Delete $name?',
      stop
          ? 'Unpaid cycles and reminders will be removed. Paid cycles and their expenses will stay in your history.'
          : 'This permanently removes the bill, its cycles, and any expenses logged by those payments. Account balances will update.',
      stop ? 'Discontinue' : 'Delete',
    );
    if (!confirmed || !mounted) return;
    if (stop) {
      l.stopBill(id);
    } else {
      l.deleteBill(id);
    }
    refresh();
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
    final add = button(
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
    );
    return [
      if (rows.every((r) => r['remaining'] == 0))
        guide(
          Icons.account_balance_outlined,
          'No active loans',
          'Track outstanding principal, monthly installments and interest payments.',
          add,
        )
      else ...[
        summary(
          Icons.account_balance_outlined,
          'Outstanding principal',
          l.money(rows.fold<int>(0, (v, r) => v + (r['remaining'] as int))),
        ),
        add,
      ],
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
                      _savedCue = p == i['balance']
                          ? FeedbackEvent.billPaid
                          : FeedbackEvent.partialRepayment;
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
    final add = button(
      rows.isEmpty ? 'Add valuation' : 'Add investment',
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
    );
    return [
      if (rows.isEmpty)
        guide(
          Icons.trending_up,
          'No valuations yet',
          'Add dated valuations manually. No live quotes or bank sync.',
          add,
        )
      else ...[
        summary(
          Icons.trending_up,
          'Portfolio value',
          l.money(rows.fold<int>(0, (v, r) => v + (r['value'] as int))),
          detail:
              'Invested ${l.money(rows.fold<int>(0, (v, r) => v + (r["invested"] as int)))}',
        ),
        add,
      ],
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
