# Nomi · A little every day

Original design proposal for iOS and Android. See [ledger DDL](../schema.sql), [verification](../verify.py) and [artwork](../assets/). See the repository README for implementation status.

## Identity

| Candidate | Association |
|---|---|
| **Nomi** (NOH-mee) | Two short syllables, a personal voice for reminders, room to grow beyond saving |
| Tallyday | Daily recording |
| Pockito | A small pocket |
| Sumora | Balances over time |

Working names require trademark, store availability and local language review. The [glass N](../assets/icon.png) folds a translucent ribbon over midnight indigo. Pair the simplified [adaptive foreground](../assets/foreground.svg) with its [background](../assets/background.svg). Center the monogram on launch. Keep the glow still.

[Dashboard study](dashboard.png) · [Flutter theme](../lib/nomi_theme.dart) · [Illustrations](../assets/illustrations.png)

| Token | Light | Dark |
|---|---|---|
| Canvas | #D3D0EB | #0B0B24 |
| Glass base | #FFFFFF | #222141 |
| Text | #101014 | #FAF9FF |
| Secondary | #514E62 | #DFDCFA |
| Action | #101014 | #C5BBFF |
| Upper left light | #E1DEF6 | #423D86 |
| Lower right light | #D9CDE6 | #653747 |

Default to the light lavender palette. Use studio-lit objects on soft backgrounds for featured cards. Place balance text directly on the canvas. Use the floating NomiDock with a black selected pill and round inactive buttons. Hide it on bill details to prioritize Mark as paid. Apply nomiTheme for both brightness modes. Use one AmbientCanvas and clipped GlassPanel surfaces for the balance and navigation. Keep transaction rows flat and numerals sharp. Use opaque panels for dense forms and reduced transparency. Keep light away from labels. Category icons use 24dp ivory or ink outlines with 2dp rounded strokes on frosted tiles. Use basket, bolt, house, repeat arrows, chart and contract. Illustration sheet reads left to right in three rows, from privacy through bills paid. Previous concepts are archived outside the asset bundle.

Bundle Manrope 700 for titles (24/30) and Inter 400–600 for labels (14/20), body (16/24) and totals (32/40). Enable FontFeature.tabularFigures(), right-align amounts, use localized Noto Sans fallback and ISO code for ambiguous or missing glyphs. Test RTL, text scaling and 0/2/3/4 decimal formats. Use a 4dp spacing scale, 20dp margins and 48dp minimum targets. Pair status color with text and a shape.


## First session

Launch → New ledger or Restore → four swipeable pages with Next, position and Skip. Skip goes directly to currency.

| Art | Headline | Copy |
|---|---|---|
| [Phone](../assets/illustrations.png) | Private from day one | Log money offline without a bank login. Records stay here unless you enable encrypted Google Drive backup. |
| [Calendar](../assets/illustrations.png) | Save at your own pace | Save 1 through 365 in order or pick an amount that fits today. |
| [Exchange](../assets/illustrations.png) | Remember the little things | Check off rent, track milk deliveries and see who still owes you. |
| [Wallet](../assets/illustrations.png) | See all your accounts | Add cash and bank balances by hand. Move money between them in one step. |

Currency picker searches bundled ISO 4217 data by localized name, code and symbol. Suggest by locale without auto-confirming. Show rows such as “₹ INR · Indian rupee · ₹1,23,456.78” and “¥ JPY · Japanese yen · ¥123,457” using the active locale. Pin **Permanent after setup. All balances and challenge amounts use this currency.** above Continue.

Dialog **Lock INR permanently?** “Every entry will use Indian rupees. Your challenge goal is ₹66,795. You cannot change this later in Settings.” Actions **Go back** and **Lock INR & finish**. Atomically insert settings and a zero Cash account. Interrupted setup either resumes selection or opens a locked ledger. Settings shows read-only code. Optional welcome sheet offers daily reminder time and Connect Drive, both off, with Skip. Ask permission only on enable.

## Daily navigation

Bottom bar **Home · Savings · Menu** with People, Bills and Accounts in Menu. Home shows liquid total with hide control, today’s saving, overdue items first, recent activity and a reachable +. Settings via header. Keep entry sheets above the keyboard with sticky Save and a reversible confirmation.

* **+** opens amount keypad with Expense, Income, Lent, Borrowed and Transfer. Remember last account and mode. Show category chips, cash/card/bank transfer/digital wallet, expandable tags, note and date. Transfer selects two distinct accounts. Adjust asks for counted balance and previews the signed difference.
* **People** → Lent → 34 → Rohan → Save. Suggest local names, show aliases for duplicates and allow creation inline. Detail shows “Rohan owes you 34”, timeline, note, follow-up and Receive. Receive 10 leaves 24. Settle fills 24 and confirms account. Borrowed reverses direction. Reject excess repayment and offer a separate loan. Zero clears reminders and shows [All settled](../assets/illustrations.png).
* **Bills** groups overdue, today, next seven days and later. Tap Pay → review actual and account → Log expense toggle → Confirm. Pending until paid_at exists. With logging off, explain that account balance stays unchanged. Paid history supports reopening with linked expense reversal. Show [All bills paid](../assets/illustrations.png) when this period is clear. For daily milk accumulate quantities by delivery, for electricity record current minus previous reading, for rent prefill fixed amount. Allow actual override before payment.
* **Save** pins saved, remaining, marks completed, streak and next action above a lazy 1–365 grid. Fit as many 48dp cells as width allows. Offer jump to number, unmarked filter and read out day, amount and state. In sequence only the lowest missing number opens. In any order tap 240 or use Shuffle to suggest an unmarked tile. Confirm exact amount and optional wallet. Check filled tiles. Undo latest sequential mark or any free-choice mark. A wallet link earmarks existing funds without changing cash totals. Show reserved and available separately.
* **Accounts** → balance and timeline, transfers, adjustments, Loans and Investments. Loan detail shows principal left, due installments and repayment history split into principal and interest. Holdings show invested, latest value, valuation date and difference for funds, stocks, deposits, bonds and gold/commodities. All values are entered manually.

## Flutter implementation

Use feature folders with widgets → Riverpod controllers → pure Dart commands → Drift repositories. GoRouter gates main routes on settings. One database isolate owns writes. Streams feed balances and detail screens after commit. Only the opt-in backup adapter needs networking. No bank SDKs, remote analytics, CSV, contact permission or push server.

* Run schema.sql as migration one and enable foreign keys on every connection. Use a SQLCipher-enabled SQLite native build on both targets with a device-generated key in Keychain/Keystore via flutter_secure_storage. Verify cipher_version and failure with an incorrect key before accepting financial data. Plain SQLite dependencies alone do not provide encryption. Exclude databases, journals and credentials from platform backup. Never log financial fields.
* UUID text IDs, local ISO dates for business days, UTC instants for audit timestamps. Parse localized input to integer minor units using the frozen exponent. Reject excess precision and overflow. Multiply decimal quantity by decimal rate exactly and round once at cycle close to the nearest minor unit, ties up. Anchor monthly recurrence to the original day, clamping short months. Materialize missed cycles on open with a unique bill and period start.
* In a single transaction validate domain rules, insert cash movement and related detail and commit or roll back together. Use one command UUID per tap including retries. Cash out for lent/returned, cash in for borrowed/received. Count only income and expense in spending reports, plus interest separately. Paid cycle update must match pending state, expense amount and kind. Repayment must equal principal plus interest. Cap principal at original less prior principal repayments. Reject invalid directions, negative usage, missing setup or mismatched detail types in repositories and restore validation. Archive referenced accounts.
* Each mark reserves n × 10^digits minor units. Goal = 365 × 366 ÷ 2 = 66,795 whole units. Count consecutive distinct saved_on dates backward from today or yesterday in the ledger zone. Several marks today extend a streak once. Preserve past dates on travel. Never infer streak from grid order.
* Use flutter_local_notifications with timezone-aware wall times. Schedule daily challenge and one-shot due, loan and follow-up alerts in a rolling nearest-first window. Reconcile stable reminder IDs after writes, reboot, zone changes, resume and restore. Cancel settled alerts. Default lock-screen text “You have a Nomi reminder”. Denied permissions leave in-app dues intact.

## Google Drive snapshot protocol

1. On Connect, request only [Drive application data access](https://developers.google.com/workspace/drive/api/guides/appdata) using google_sign_in and https://www.googleapis.com/auth/drive.appdata. Bind authorization and last uploaded snapshot to this installation. Offer Back up now and optional automatic daily backup after changes. Use Workmanager with network and unlocked-key availability, deferred retries with backoff and foreground catch-up. Display last verified time, queued, reconnect and failure states. Disconnect stops jobs and removes local authorization. Explain that remote snapshots remain.
2. Generate a separate random 256-bit backup key via libsodium. Show as a recovery code with copy and verification before first upload. Save in device secure storage, never in Drive. A second device needs both Google access and this code. Losing all copies prevents recovery. While still unlocked locally, allow creation of a fresh backup set with a new code.
3. Read one consistent Drift snapshot. Export whitelisted tables in deterministic ID order as UTF-8 JSON with schema, random snapshot ID, parent IDs, ledger ID, creation time and counts. Encode money as decimal strings. Exclude tokens, keys and device job IDs. Encrypt in memory with [libsodium XChaCha20-Poly1305](https://doc.libsodium.org/secret-key_cryptography/aead/chacha20-poly1305/xchacha20-poly1305_construction), fresh random 24-byte nonce per file, authenticated header containing format and snapshot ID. Upload opaque version, ID, nonce and authenticated ciphertext. Never stage plaintext on disk.
4. List all pages with spaces=appDataFolder. Create immutable files with parents=[appDataFolder] and random names. On timeout look up the same ID before retry. Download and authenticate before marking successful. Keep a dirty revision if writes occurred during upload. Never silently prune branches. Provide explicit deletion with confirmation and storage usage.
5. Track ancestry via encrypted parent IDs. If two devices diverge, retain both heads and pause automatic writes. Show decrypted timestamps, counts, totals and differing entries. Offer keep local or restore selected after preserving current work as a verified snapshot. Record both heads as parents of the chosen resolution. Re-list after creation to detect races. No timestamp-based overwrite or automatic transaction merge. This supports device handoff through snapshots, without continuous live editing.
6. Restore from welcome or Settings. Bound size, authenticate before parsing, reject unknown formats, validate IDs, amounts, references, currency metadata and counts. Build a fresh encrypted staging DB with whitelisted inserts, migrate supported old versions and run integrity_check and foreign_key_check. Preview currency and totals. Existing ledgers require matching ledger ID, currency and exponent. A fresh setup inherits the restored lock. After confirmation close connections, checkpoint WAL, atomically switch active database pointer, reopen and reconcile notifications. Retain previous encrypted DB until health checks pass. Wrong code, interruption or failed validation leaves original intact.

## Delivery sequence

1. **Offline MVP** — Flutter shell, onboarding, currency guard, encrypted store, accounts, quick entries, challenge, people, fixed bills and local alerts. Gate on airplane-mode restart and migration tests.
2. **Backup beta** — manual Drive snapshots, recovery rehearsal on second device, scheduled jobs, race and corruption tests. Verify revoked access, full quota, wrong key and interrupted swap.
3. **Full tracking** — unit and meter cycles, installments, holdings, accessibility and localized formatting. Test month ends, DST, duplicate taps, partial repayments and JPY, INR, KWD.
4. **Release polish** — platform launcher exports, device testing, screen-reader labels, large type, dark mode, privacy review and store name clearance. Run analysis, widget and integration tests on both platforms.

## Reproducible dependencies

Resolved using stable Flutter 3.50.4 and its Dart 3.14.4 Pub client against pub.dev. Keep pubspec.lock under version control. Run flutter pub get --enforce-lockfile in CI. Add packages with flutter pub add and review flutter pub outdated before upgrades. Avoid dependency overrides. The sqlite3 build hook selects SQLCipher 4. Validate actual mobile binaries during integration. Run python3 verify.py from the root for the SQLite smoke suite.

Use [launch layout](../assets/launch.svg) as the canonical splash reference. Render its wordmark as native text or convert it to outlines when exporting. Font files are not bundled here.
