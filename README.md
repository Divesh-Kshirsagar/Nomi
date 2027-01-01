# Nomi

Offline personal ledger for Android and iOS. [Visual reference](design/dashboard.png) · [Design proposal](design/brief.md) · [SQLite schema](schema.sql)

## Run

Developed with Flutter stable 3.50.4. Install Android SDK platform 37, build tools, CMake 3.22.1 and the NDK requested by Flutter. On macOS use Xcode and configure signing for Runner.

    flutter pub get --enforce-lockfile
    flutter analyze lib test
    flutter test
    flutter run

Use flutter pub add for dependency changes. Keep the generated lockfile. To generate a test APK run flutter build apk --debug --target-platform android-arm64. Do not distribute debug builds as production releases. Configure a unique application ID and release signing keys before store submission.

## Everyday use

* First launch offers restore or a new ledger. Search by code, name or symbol. The permanent choice fixes the exponent for all future amounts. Cash starts at zero.
* Home → wallet → Cash → Adjust balance sets opening cash. Create bank and digital wallets under Accounts. Add entry records income, expense, transfers and person-to-person cash movements. Negative balances are allowed.
* Savings → settings row chooses any day or sequential order and the account for future reservations. A mark earmarks funds without transferring them. Tap a completed day to release it. Streaks count distinct consecutive local dates.
* Menu → People groups trimmed names case-insensitively. Use distinct names for people with the same name. Tap a person to log repayments. Set follow-up dates in the entry sheet.
* Bills supports fixed, variable, delivery and meter billing. Choose Monthly for daily deliveries billed monthly. Record usage against that cycle and review the final amount. Log expense posts a single linked payment. Tap a paid cycle to reopen it and remove the linked expense.
* Loans tracks existing principal, monthly installments and interest payments. Investments stores manual dated valuations. No bank integration, CSV import, live quotes or external analytics.
* Local notifications are opt-in. Nomi requests permission after currency setup or on the next launch for an existing ledger. If the OS blocks the prompt, allow notifications in device settings and enable Local reminders in Nomi. Savings reminders run at 19:00, due reminders at 09:00 device time. The OS can delay delivery. Opening the app refreshes schedules.

## Storage and recovery

lib/ledger.dart uses sqlite3 directly with SQLCipher and integer minor units. The app checks cipher availability at startup and stores a random key in platform secure storage. The UI uses Flutter widget state. The original design proposal includes additional architecture ideas.

Drive is optional. Register an OAuth client in your Google Cloud project, enable Drive API and configure consent. The only Drive scope is drive.appdata. No client secret belongs in the app.

* Android needs an Android OAuth client for app.nomi.nomi and the signing certificate fingerprint, plus a web client ID. Supply the web ID with --dart-define=GOOGLE_SERVER_CLIENT_ID=your-client-id when running or building.
* iOS needs an iOS OAuth client for the Runner bundle ID. Add its reversed client ID to CFBundleURLTypes → CFBundleURLSchemes in ios/Runner/Info.plist and pass --dart-define=GOOGLE_IOS_CLIENT_ID=your-ios-client-id. See the installed google_sign_in_ios package README.

Settings → Back up now shows the recovery code. Keep it separately. Nomi writes immutable XChaCha20-Poly1305 encrypted JSON snapshots to Drive application data with a 32 MB limit. It downloads and authenticates each new snapshot. On a fresh device select Restore before locking currency, enter the same code, choose a snapshot and confirm the ledger. Restoration uses a transaction and verifies foreign keys and database integrity. Multiple devices retain independent versions. No automatic upload, background merge or remote overwrite. Without the recovery code a lost device cannot be recovered through Google alone.

## Verification

Run python3 verify.py for standalone schema checks. Flutter tests cover SQLCipher, authenticated snapshots, ledger rules and phone-sized interactions. Before production rollout verify OAuth with two real devices, secure storage after restart, OS notification delivery, accessibility and signing on both platforms.

## Flutter previews

[Intro](design/intro.png) · [Home](design/home.png) · [Savings](design/savings.png) · [Pay a bill](design/bill.png)

Regenerate the previews with `flutter test tool/preview.dart`. These screenshots use a temporary ledger with example data. The app starts empty. The Drive tests use a mock HTTP endpoint and the Google API client's actual upload and download formats.

The app bundles [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) and [Inter](https://github.com/google/fonts/tree/main/ofl/inter). See the accompanying OFL license files in fonts/.
