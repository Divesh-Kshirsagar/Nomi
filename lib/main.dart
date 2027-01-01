import 'dart:io' show Platform;

import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;

import 'dart:convert';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show NumberFormat, Intl;

import 'ledger.dart';
import 'services.dart';
import 'nomi_theme.dart';
import 'feedback.dart';
part 'features.dart';
part 'about.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Inter', 'Manrope']) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('fonts/$font-OFL.txt'));
    }
  });
  final locale = WidgetsBinding.instance.platformDispatcher.locale;
  Intl.defaultLocale = NumberFormat.localeExists(locale.toString())
      ? locale.toString()
      : NumberFormat.localeExists(locale.languageCode)
      ? locale.languageCode
      : 'en_US';
  try {
    final currencies = Map<String, String>.from(
      jsonDecode(await rootBundle.loadString('assets/currencies.json')),
    );
    final prefs = FeedbackPreferences();
    try {
      final values = jsonDecode(await vault.read(key: 'feedback') ?? '{}');
      prefs.motionEnabled = values['motion'] != false;
      prefs.hapticsEnabled = values['haptics'] != false;
      prefs.soundsEnabled = values['sounds'] == true;
      prefs.widgetAmounts = values['widgetAmounts'] == true;
      prefs.hidden = values['hidden'] == true;
    } catch (_) {}
    runApp(
      Nomi(
        await openLedger(),
        currencies,
        feedback: FeedbackController(preferences: prefs),
      ),
    );
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(NomiSpace.xxl),
              child: Text(
                'Nomi could not unlock your ledger. Unlock the device and reopen the app. Your data has not been reset.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class Nomi extends StatelessWidget {
  final Ledger ledger;
  final Map<String, String> currencies;
  final FeedbackController? feedback;
  const Nomi(this.ledger, this.currencies, {super.key, this.feedback});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Nomi',
    theme: nomiTheme(Brightness.light),
    darkTheme: nomiTheme(Brightness.dark),
    home: _Shell(ledger, currencies, feedback: feedback),
  );
}

class _Shell extends StatefulWidget {
  final Ledger ledger;
  final Map<String, String> currencies;
  final FeedbackController? feedback;
  const _Shell(this.ledger, this.currencies, {this.feedback});
  @override
  State<_Shell> createState() => _State();
}

const gap = SizedBox(height: NomiSpace.lg);
Widget title(String s, [double size = 22]) => Padding(
  padding: const EdgeInsets.symmetric(vertical: NomiSpace.sm),
  child: Text(s, style: NomiType.title.copyWith(fontSize: size)),
);
Widget guide(
  IconData icon,
  String heading,
  String copy,
  Widget action, {
  VoidCallback? dismiss,
}) => Padding(
  padding: const EdgeInsets.only(bottom: NomiSpace.lg),
  child: GlassPanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon),
            const SizedBox(width: NomiSpace.sm),
            Expanded(child: title(heading, 18)),
            if (dismiss != null)
              IconButton(
                tooltip: 'Dismiss',
                onPressed: dismiss,
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        Text(copy, style: NomiType.body),
        gap,
        action,
      ],
    ),
  ),
);
Widget button(String text, VoidCallback action) =>
    FilledButton(onPressed: action, child: Text(text));
Widget photo(String name) => ClipRRect(
  borderRadius: BorderRadius.circular(28),
  child: Image.asset(
    'assets/$name.png',
    width: double.infinity,
    fit: BoxFit.cover,
    cacheWidth: 960,
    excludeFromSemantics: true,
  ),
);
Widget illustration(int index) {
  if (index != 2 && index != 3) {
    return Center(
      child: SizedBox.square(
        dimension: 160,
        child: ClipRect(
          child: OverflowBox(
            maxWidth: 320,
            maxHeight: 320,
            alignment: Alignment(index.isEven ? -1 : 1, index < 2 ? -1 : 1),
            child: Image.asset(
              'assets/milestones.png',
              width: 320,
              height: 320,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
  return Center(
    child: SizedBox(
      width: 240,
      height: 160,
      child: ClipRect(
        child: OverflowBox(
          maxHeight: 480,
          maxWidth: 480,
          alignment: Alignment(
            index.isEven ? -1 : 1,
            (index ~/ 2 - 1).toDouble(),
          ),
          child: Image.asset(
            'assets/illustrations.png',
            width: 480,
            height: 480,
          ),
        ),
      ),
    ),
  );
}

Widget badge(IconData icon) {
  final warm = [
    Icons.receipt_long_outlined,
    Icons.account_balance_wallet_outlined,
    Icons.north_east,
    Icons.event,
  ].contains(icon);
  return CircleAvatar(
    radius: 21,
    backgroundColor: warm ? const Color(0xffffdfca) : const Color(0xffdfd9ff),
    foregroundColor: const Color(0xff302844),
    child: Icon(icon, size: 21),
  );
}

Widget summary(IconData icon, String label, String amount, {String? detail}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: GlassPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                badge(icon),
                const SizedBox(width: NomiSpace.md),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            FittedBox(fit: BoxFit.scaleDown, child: title(amount, 30)),
            if (detail != null) Text(detail),
          ],
        ),
      ),
    );

Widget line(
  IconData icon,
  String label,
  String detail,
  VoidCallback? tap, {
  String? value,
  bool plainIcon = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 9),
  child: Builder(
    builder: (ctx) => Material(
      color: Theme.of(ctx).colorScheme.surface
          .withAlpha(MediaQuery.highContrastOf(ctx) ? 255 : 140),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(30),
        side: BorderSide(color: Colors.white.withAlpha(150)),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: plainIcon ? Icon(icon, size: 22) : badge(icon),
        title: Text(label),
        subtitle: detail.isEmpty ? null : Text(detail),
        trailing: value != null
            ? ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 118),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(value, style: NomiType.amount),
                ),
              )
            : tap == null
            ? null
            : const Icon(Icons.chevron_right),
        onTap: tap,
      ),
    ),
  ),
);

class _State extends State<_Shell> with WidgetsBindingObserver {
  Ledger get l => widget.ledger;
  late final FeedbackController fb = widget.feedback ?? FeedbackController();
  final alerts = Alerts();

  final scroll = ScrollController();
  String page = 'Home', search = '', personId = '', accountId = '';
  int slide = 0;
  bool hide = false, busy = false, guidance = true;
  String? celebration;

  @override
  void initState() {
    super.initState();
    hide = fb.preferences.hidden;
    WidgetsBinding.instance.addObserver(this);
    if (Platform.isAndroid) {
      widgetChannel.setMethodCallHandler((call) async {
        if (mounted && call.method == 'openSavings' && l.settings != null) {
          go('Savings');
        }
      });
    }
    if (l.settings != null) {
      syncWidget();
      firstPermissionCheck();
    }
  }

  static const widgetChannel = MethodChannel('nomi/savings');
  Future<void> syncWidget() async {
    if (!Platform.isAndroid) return;
    try {
      final open = await widgetChannel.invokeMethod<bool>(
        'sync',
        l.widgetSummary(hidden: hide || !fb.preferences.widgetAmounts),
      );
      if (mounted && open == true) go('Savings');
    } on PlatformException {
      // A launcher failure must never interrupt the ledger.
    } on MissingPluginException {
      return;
    }
  }

  Future<void> pinWidget() async {
    if (!await ask(
      'Add savings widget?',
      'Your home screen will show the saved amount and streak. Use Hide balances on Home to mask amounts. Resize the widget for a compact layout.',
      'Continue',
    )) {
      return;
    }
    if (!mounted) return;
    preferencesChanged(() => fb.preferences.widgetAmounts = true);
    await syncWidget();
    if (!mounted) return;
    try {
      if (await widgetChannel.invokeMethod<bool>('pin') == true) return;
    } on PlatformException {
      // Some launchers only allow adding widgets manually.
    } on MissingPluginException {
      // The manual launcher instructions also cover builds without the bridge.
    }
    if (mounted) {
      notice(
        'Long-press your home screen, open Widgets and choose Nomi Savings.',
      );
    }
  }

  @override
  void dispose() {
    if (Platform.isAndroid) widgetChannel.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    fb.silence();
    scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) fb.silence();
    if (state == AppLifecycleState.resumed && l.settings != null) {
      setState(() => l.atomic(l.cycles));
      syncWidget();
      syncAlerts();
    }
  }

  Future<void> syncAlerts() async {
    if (!changingAlerts && l.settings?['reminders'] == 1) {
      try {
        if (!await alerts.allowed()) {
          l.run('update settings set reminders=0');
          if (mounted) setState(() {});
          notice(
            'Allow notifications in device Settings → Nomi → Notifications.',
          );
          return;
        }
        await alerts.schedule(l);
      } catch (_) {
        notice('Scheduling failed. Retry Local reminders in Nomi settings.');
      }
    }
  }

  void dismissGuide() => setState(() => guidance = false);
  void togglePrivacy() {
    preferencesChanged(() => fb.preferences.hidden = hide = !hide);
    syncWidget();
  }

  void refresh() {
    if (mounted) {
      setState(() {});
      syncAlerts();
    }
  }

  void notice(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            showCloseIcon: true,
            content: Row(
              children: [
                const Icon(Icons.info_outline),
                const SizedBox(width: NomiSpace.md),
                Expanded(child: Text(message)),
              ],
            ),
          ),
        );
    }
  }

  String sectionOrigin = 'Menu';
  void go(String s) {
    if (s != "Savings") celebration = null;
    if (page == 'Home' || page == 'Menu') sectionOrigin = page;
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => page = s);
    if (s == 'Welcome') {
      syncWidget();
      firstPermissionCheck();
    }
  }

  void back() => go(switch (page) {
    'Person' => 'People',
    'Account' => 'Accounts',
    'Home' || 'Savings' || 'Menu' || 'Welcome' => 'Home',
    _ => sectionOrigin,
  });
  Future<bool> ask(String heading, String body, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(heading),
          content: SingleChildScrollView(child: SelectableText(body)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Go back'),
            ),
            button(yes, () => Navigator.pop(ctx, true)),
          ],
        ),
      ) ??
      false;
  Future<String?> choose(String heading, Map<String, String> choices) =>
      showModalBottomSheet<String>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (ctx) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(20),
          children: [
            title(heading),
            for (final e in choices.entries)
              line(
                switch (e.value) {
                  'Expense' => Icons.north_east,
                  'Income' => Icons.south_west,
                  'Transfer' => Icons.swap_horiz,
                  'Lent' || 'Borrowed' => Icons.people_outline,
                  _ => Icons.radio_button_unchecked,
                },
                e.value,
                switch ((heading, e.key)) {
                  ('Add entry', 'Transfer') => 'Moves money between your accounts without counting as spending.',
                  ('Bill type', 'fixed') =>
                    'The same amount each cycle, like rent.',
                  ('Bill type', 'variable') =>
                    'Enter the final amount before paying.',
                  ('Bill type', 'unit') =>
                    'Multiply deliveries by a unit price.',
                  ('Bill type', 'meter') =>
                    'Charge for the difference between meter readings.',
                  _ => '',
                },
                () => Navigator.pop(ctx, e.key),
                plainIcon: heading == "Add entry",
              ),
          ],
        ),
      );
  Map<String, String> get wallets => {
    for (final a in l.accounts) a['id']: a['name'],
  };
  // A form field may be a default string, a set of choices or a boolean.
  Future<void> _writes = Future.value();
  void preferencesChanged(VoidCallback change) {
    setState(change);
    final p = fb.preferences;
    final data = jsonEncode({
      'motion': p.motionEnabled,
      'haptics': p.hapticsEnabled,
      'sounds': p.soundsEnabled,
      'widgetAmounts': p.widgetAmounts,
      'hidden': hide,
    });
    _writes = _writes
        .then((_) => vault.write(key: 'feedback', value: data))
        .catchError((Object _) {
          notice('Feedback settings could not be saved.');
        });
  }

  FeedbackEvent? _savedCue;
  Future<void> form(
    String heading,
    RecordMap fields,
    void Function(RecordMap) submit, {
    String action = 'Save',
    String? image,
    String? hint,
  }) async {
    final values = <String, dynamic>{
      for (final e in fields.entries)
        e.key: e.value is Map ? e.value.keys.first : e.value,
    };
    String? error;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          Widget field(String name, dynamic spec) {
            final decoration = InputDecoration(
              labelText: name,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            );
            if (spec is Map) {
              return DropdownButtonFormField<String>(
                initialValue: values[name],
                isExpanded: true,
                decoration: decoration,
                items: [
                  for (final e in spec.entries)
                    DropdownMenuItem(
                      value: e.key as String,
                      child: Text(e.value),
                    ),
                ],
                onChanged: (v) => update(() => values[name] = v),
              );
            }
            if (spec is bool) {
              return SwitchListTile(
                title: Text(name),
                value: values[name],
                onChanged: (v) => update(() => values[name] = v),
              );
            }
            if (['Date', 'Due', 'Follow up', 'First due'].contains(name)) {
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(name),
                trailing: Text(values[name] == '' ? 'Optional' : values[name]),
                onTap: () async {
                  final d = await showDatePicker(
                    context: ctx,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2150),
                    initialDate:
                        DateTime.tryParse(values[name]) ?? DateTime.now(),
                  );
                  if (d != null && ctx.mounted) {
                    update(() => values[name] = date(d));
                  }
                },
              );
            }
            final numeric = RegExp(
              'Amount|Principal|Interest|Cost|Value|Rate|Units|Reading|Balance|Installment|Estimate|Quantity',
            ).hasMatch(name);
            return TextFormField(
              initialValue: spec,
              decoration: decoration,
              keyboardType: numeric
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              textInputAction: TextInputAction.next,
              onChanged: (v) => values[name] = v.trim(),
            );
          }

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              MediaQuery.viewInsetsOf(ctx).bottom + 36,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (image != null) photo(image),
                title(heading, 26),
                if (hint != null) Text(hint),
                gap,
                for (final e in fields.entries) ...[field(e.key, e.value), gap],
                if (error != null)
                  Semantics(
                    liveRegion: true,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(ctx).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Theme.of(ctx).colorScheme.onErrorContainer,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              error!,
                              style: TextStyle(
                                color: Theme.of(ctx)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                button(action, () {
                  try {
                    _savedCue = null;
                    l.atomic(() => submit(values));
                    if (_savedCue != null) fb.emit(_savedCue!);
                    _savedCue = null;
                    Navigator.pop(ctx, true);
                  } catch (e) {
                    fb.emit(FeedbackEvent.validationError);
                    update(
                      () => error = e is FormatException
                          ? e.message
                          : 'Check the details and try again.',
                    );
                  }
                }),
              ],
            ),
          );
        },
      ),
    );
    if (ok == true) refresh();
  }

  bool changingAlerts = false;
  void firstPermissionCheck() {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      try {
        final key = 'prompt-${l.settings!["ledger"]}';
        if (await vault.read(key: key) == null) {
          final allowed = await alerts.allowed();
          if (!allowed || page == 'Welcome' || l.settings!['reminders'] == 1) {
            await toggle(true);
          }
          await vault.write(key: key, value: 'shown');
        } else {
          await syncAlerts();
        }
      } catch (_) {
        notice('Use Settings to enable reminders.');
      }
    });
  }

  Future<void> toggle(bool enabled) async {
    if (changingAlerts) return;
    changingAlerts = true;
    bool permitted = false;
    try {
      final granted =
          enabled &&
          (await alerts.allowed() || await alerts.requestPermission());
      permitted = granted;
      l.run('update settings set reminders=?', [granted ? 1 : 0]);
      if (enabled && !granted) {
        notice(
          'Allow notifications in device Settings → Nomi → Notifications.',
        );
      }
      await alerts.schedule(l);
    } catch (_) {
      l.run('update settings set reminders=0');
      notice(
        permitted
            ? 'Notifications are allowed, but scheduling failed. Retry Local reminders.'
            : enabled
            ? 'Could not request notification access. Check device settings.'
            : 'Could not cancel reminders.',
      );
    } finally {
      changingAlerts = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> backupFile(bool restore) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      String? key;
      if (restore) {
        final file = await FilePicker.pickFile();
        if (file == null || !mounted) return;
        final ext = file.extension?.toLowerCase();
        require(
          ext == 'nomi' || ext == 'json',
          'Select a .nomi or .json backup.',
        );
        require(
          (await file.length() ?? 0) <= fileLimit,
          'Backup exceeds 32 MB.',
        );
        if (!mounted) return;
        if (ext == 'nomi') {
          var input = '';
          key = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Recovery code'),
              content: TextField(
                autocorrect: false,
                enableSuggestions: false,
                obscureText: true,
                onChanged: (v) => input = v.trim(),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                button('Unlock', () => Navigator.pop(ctx, input)),
              ],
            ),
          );
          if (key == null) return;
        }
        final data = await decodeBackup(await file.readAsBytes(), key);
        if (!mounted) return;
        final currency = data['settings'].single[2];
        require(
          widget.currencies.containsKey(currency),
          'Unsupported currency.',
        );
        if (!await ask(
              'Restore this ledger?',
              '$currency · ${data["transactions"].length} entries\nThis currency will be permanently locked.',
              'Restore',
            ) ||
            !mounted) {
          return;
        }
        l.restore(data);
        go('Welcome');
      } else {
        final ext = await choose('Export backup', {
          'nomi': 'Encrypted .nomi (recommended)',
          'json': 'Unencrypted .json',
        });
        if (ext == null || !mounted) return;
        if (ext == 'nomi') {
          key = keyId(32);
          if (!await ask(
            'Save your recovery code',
            'Save this code separately. Without it, this file cannot be opened.\n\n$key',
            'I saved it',
          )) {
            return;
          }
        } else if (!await ask(
          'Unencrypted backup',
          'Anyone with access to this file can read all your financial data. Store it somewhere private.',
          'Export JSON',
        )) {
          return;
        }
        final bytes = await encodeBackup(l.snapshot(), key);
        final saved = await FilePicker.saveFile(
          fileName: 'nomi-backup-$today.$ext',
          bytes: bytes,
        );
        if (saved == null || !mounted) return;
        notice('Backup exported.');
      }
      fb.emit(FeedbackEvent.backupVerified);
    } catch (e) {
      notice(
        e is FormatException
            ? e.message
            : 'Could not ${restore ? "restore" : "export"} the backup. Check the file and try again.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<Widget> settings() => [
    line(
      Icons.shield_outlined,
      '100% offline',
      'Encrypted on this device · No bank logins or tracking',
      null,
    ),
    title('Currency'),
    line(Icons.lock_outline, '${l.code}  ·  Permanently locked', '', null),
    title('Preferences', 19),
    if (Platform.isAndroid)
      SwitchListTile(
        title: const Text('Show savings on widget'),
        subtitle: const Text(
          'Show amounts on your home screen when balances are visible.',
        ),
        value: fb.preferences.widgetAmounts,
        onChanged: (v) {
          preferencesChanged(() => fb.preferences.widgetAmounts = v);
          syncWidget();
        },
      ),
    GlassPanel(
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Local reminders'),
            subtitle: const Text(
              'Daily savings at 7 PM · Bills, loans and follow-ups at 9 AM',
            ),
            value: l.settings!['reminders'] == 1,
            onChanged: toggle,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Animations'),
            subtitle: const Text(
              'Subtle transitions when saving or switching tabs',
            ),
            value: fb.preferences.motionEnabled,
            onChanged: (v) =>
                preferencesChanged(() => fb.preferences.motionEnabled = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Haptic feedback'),
            subtitle: const Text(
              'Light taps on saved entries and completed actions',
            ),
            value: fb.preferences.hapticsEnabled,
            onChanged: (v) =>
                preferencesChanged(() => fb.preferences.hapticsEnabled = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Sound effects'),
            subtitle: const Text(
              'Soft taps for entries and a chime for savings',
            ),
            value: fb.preferences.soundsEnabled,
            onChanged: (v) {
              preferencesChanged(() => fb.preferences.soundsEnabled = v);
              if (v) {
                fb.preview();
              } else {
                fb.silence();
              }
            },
          ),
        ],
      ),
    ),
    gap,
    GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title('File backups'),
          const Text(
            'Keep a copy outside this device. Restore before choosing a currency.',
          ),

          gap,
          button('Export backup', () => backupFile(false)),
        ],
      ),
    ),
    gap,
    if (page != 'Welcome') button('Done', () => go('Home')),
  ];
  List<Widget> intro() {
    const slides = [
      (
        'Private from day one',
        'Record your money offline. No bank logins. Your ledger is encrypted on this device. You choose where to export backups.',
      ),
      (
        '365 days of saving',
        'Save 1 on day 1 up to 365 on day 365. That adds up to 66,795 in your chosen currency in one year.',
      ),
      (
        'Remember the little things',
        'Track bills, money lent and repayments with local reminders.',
      ),
      (
        'All your accounts',
        'Keep cash, bank accounts and wallets together with manual balances.',
      ),
    ];
    if (slide < 4) {
      return [
        Row(
          children: [
            Expanded(child: title('Nomi', 30)),
            Text('${slide + 1} / 4'),
          ],
        ),
        Row(
          children: [
            for (int i = 0; i < 4; i++)
              Expanded(
                child: Container(
                  height: 5,
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: i <= slide
                        ? Theme.of(context).colorScheme.primary
                        : Colors.white54,
                  ),
                ),
              ),
          ],
        ),
        gap,
        GlassPanel(child: illustration(slide)),
        gap,
        title(slides[slide].$1, 30),
        Text(slides[slide].$2, style: const TextStyle(fontSize: 17)),
        gap,
        button(
          slide == 3 ? 'Choose currency' : 'Next',
          () => setState(() => slide++),
        ),
        TextButton(
          onPressed: () => setState(() => slide = 4),
          child: const Text('Skip introduction'),
        ),
        TextButton(
          onPressed: () => backupFile(true),
          child: const Text('Restore from file'),
        ),
      ];
    }
    return [
      title('Choose your currency', 27),
      GlassPanel(
        child: const Text(
          'Permanent after setup. All accounts, balances and savings use this currency. You cannot change it in Settings.',
        ),
      ),
      gap,
      TextField(
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Search code, name or symbol',
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(40)),
          ),
        ),
        onChanged: (s) => setState(() => search = s.toLowerCase()),
      ),
      gap,
      for (final e in widget.currencies.entries)
        if ('${e.key} ${e.value} ${NumberFormat.simpleCurrency(name: e.key).currencySymbol}'
            .toLowerCase()
            .contains(search))
          line(Icons.toll, e.key, e.value, () async {
            if (await ask(
              'Lock ${e.key} permanently?',
              'Every entry will use ${e.value}. Your goal is ${NumberFormat.simpleCurrency(name: e.key).format(66795)}. You cannot change this later.',
              'Lock ${e.key} & finish',
            )) {
              l.start(e.key, DateTime.now().timeZoneName);
              fb.emit(FeedbackEvent.currencyCommitted);
              go('Welcome');
            }
          }, value: NumberFormat.simpleCurrency(name: e.key).format(12345.67)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ready = l.settings != null;
    final dock = ready && ['Home', 'Menu', 'Savings'].contains(page);
    final items = !ready
        ? intro()
        : switch (page) {
            'Home' => home(),
            'Savings' => savings(),
            'Menu' => menu(),
            'People' => people(),
            'Person' => person(),
            'Bills' => bills(),
            'Loans' => loans(),
            'Investments' => investments(),
            'Accounts' => accounts(),
            'Account' => account(),
            'History' => history(),
            'About' => about(),
            _ => settings(),
          };
    return PopScope(
      canPop: page == 'Home' && (ready || slide == 0),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) {
          if (!ready) {
            setState(() => slide--);
          } else {
            back();
          }
        }
      },
      child: Scaffold(
        body: AmbientCanvas(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Column(
                  children: [
                    if (busy) const LinearProgressIndicator(),
                    if (ready && page != 'Home')
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 20, 0),
                        child: Row(
                          children: [
                            IconButton.filledTonal(
                              tooltip: 'Back',
                              onPressed: back,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Expanded(
                              child: Center(
                                child: title(
                                  page == 'Person'
                                      ? personId
                                      : page == 'Account'
                                      ? wallets[accountId]!
                                      : page,
                                ),
                              ),
                            ),
                            const SizedBox(width: 48),
                          ],
                        ),
                      ),
                    Expanded(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(ready ? page : 'intro-$slide'),
                        tween: Tween(begin: 0.0, end: 1.0),
                        duration: fb.duration(
                          context,
                          const Duration(milliseconds: 190),
                        ),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, child) => Opacity(
                          opacity: v,
                          child: Transform.translate(
                            offset: Offset(0, 10 * (1 - v)),
                            child: child,
                          ),
                        ),
                        child: ListView(
                          controller: scroll,
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
                          children: items,
                        ),
                      ),
                    ),
                    if (ready && page == 'Welcome')
                      Padding(
                        padding: const EdgeInsets.all(NomiSpace.lg),
                        child: SizedBox(
                          width: double.infinity,
                          child: button('Continue to Nomi', () => go('Home')),
                        ),
                      ),
                    if (dock)
                      NomiDock(
                        motionEnabled: fb.preferences.motionEnabled,
                        current: NomiTab.values.byName(page.toLowerCase()),
                        onSelect: (t) {
                          final next = ['Home', 'Savings', 'Menu'][t.index];
                          if (next != page) {
                            fb.emit(FeedbackEvent.dockSelected);
                            go(next);
                          }
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
