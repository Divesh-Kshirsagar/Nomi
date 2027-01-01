# Nomi

Nomi is a free, open-source personal ledger for Android and iOS. Track everyday spending, recurring bills, loans and the 365-day savings challenge offline. Your ledger stays encrypted on your phone.

[Website](https://divesh-kshirsagar.github.io/Nomi/) · [Releases](https://github.com/Divesh-Kshirsagar/Nomi/releases) · [Privacy](PRIVACY.md) · [License](LICENSE) · [SQLite schema](schema.sql)

## Screenshots

<p>
  <img src="design/home.png" width="220" alt="Home with balances and recent activity">
  <img src="design/savings.png" width="220" alt="Savings challenge progress and day grid">
  <img src="design/bill.png" width="220" alt="Electricity bill payment form">
</p>

[Onboarding preview](design/intro.png). The screenshots use fictional ledger entries. Regenerate them with `flutter test tool/preview.dart`.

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
* Bills supports fixed, variable, delivery and meter billing. Choose Monthly for daily deliveries billed monthly. Record usage against that cycle and review the final amount. Log expense posts a single linked payment. Tap an active bill’s paid cycle to reopen it and remove the linked expense. The bill’s menu can discontinue recurring cycles while keeping paid history or delete the bill and its linked expenses.
* Loans tracks existing principal, monthly installments and interest payments. Investments stores manual dated valuations. No bank integration, CSV import, live quotes or external analytics.
* Local notifications are opt-in. Nomi requests permission after currency setup or on the next launch for an existing ledger. If the OS blocks the prompt, allow notifications in device settings and enable Local reminders in Nomi. Savings reminders run at 19:00, due reminders at 09:00 device time. The OS can delay delivery. Opening the app refreshes schedules.

## Storage and recovery

lib/ledger.dart uses sqlite3 directly with SQLCipher and integer minor units. The app checks cipher availability at startup and stores a random key in platform secure storage. The UI uses Flutter widget state.

Settings → Export backup saves a versioned .nomi (XChaCha20-Poly1305) or readable .json file up to 32 MB. Each encrypted export has its own recovery code. Keep it separately. Select Restore from file on a fresh installation before locking currency. Existing Drive-only backups must be recovered in the previous version before upgrading.

## Verification

Run python3 verify.py for standalone schema checks. Flutter tests cover SQLCipher, authenticated snapshots, ledger rules and phone-sized interactions. Before production rollout verify file transfers with two real devices, secure storage after restart, OS notification delivery, accessibility and signing on both platforms.

The app bundles [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) and [Inter](https://github.com/google/fonts/tree/main/ofl/inter). See the accompanying OFL license files in fonts/.

## Build and distribute

Nomi uses `MAJOR.MINOR.PATCH+BUILD` in pubspec.yaml. Increase BUILD for every distribution and tag the verified release in Git.

For a local signed Android build, keep the release keystore and `android/key.properties` outside version control. Set `storeFile` relative to `android/` and provide `storePassword`, `keyAlias` and `keyPassword`. Back up the signing credentials securely. Future updates must use the same signing key. Builds without a signing file produce unsigned release APKs for downstream signing.

    flutter build apk --release --split-per-abi

Use the checksums and signed APKs on GitHub Releases. Obtainium can follow the public GitHub repository once releases are available. Submit the public project to IzzyOnDroid or F-Droid for review. For iOS testing, build Runner with Xcode and use AltStore or SideStore with your own Apple ID and signing setup.

About includes the project repository and Divesh’s public profiles. Forks can override the links with the `NOMI_REPOSITORY`, `NOMI_GITHUB_PROFILE`, `NOMI_PORTFOLIO`, `NOMI_SOCIAL`, and `NOMI_LINKEDIN` Dart defines.


## Landing page

The static landing page lives in [site/](site/). Open [index.html](site/index.html) for a local preview. GitHub Actions publishes this folder to [GitHub Pages](https://divesh-kshirsagar.github.io/Nomi/) when the site changes on `main`. The page uses bundled assets and has no build step or analytics.
