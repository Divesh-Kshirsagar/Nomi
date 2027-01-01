# Nomi (`savings-365`) — Complete v1.0 Roadmap & Specification

This document consolidates every planned change to make **Nomi** complete, polished, 100% free, open-source (GPLv3), and ready for distribution to beta users and the public via GitHub Releases, Obtainium, IzzyOnDroid, and F-Droid.

---

## 1. Replace Google Drive Backup with File Export / Import

### Goal
Remove all proprietary Google Cloud OAuth dependencies so the app requires **zero paid accounts, zero SHA-1 setup, zero OAuth consent screens**, and is **100% F-Droid compatible**.

### What to Remove
- Dependencies in `pubspec.yaml`: remove `google_sign_in` and `googleapis` (and `http` if unused elsewhere).
- Remove `Backups.connect()` / `GOOGLE_SERVER_CLIENT_ID` / `GOOGLE_IOS_CLIENT_ID` references in [services.dart](file:///home/dsk/Projects/savings-365/lib/services.dart#L185-L281) and [README.md](file:///home/dsk/Projects/savings-365/README.md).
- Remove any `CFBundleURLSchemes` Google Sign-In notes from iOS setup.

### What to Add
Reuse the existing `seal()` and `unseal()` functions in [services.dart](file:///home/dsk/Projects/savings-365/lib/services.dart#L166-L183) (XChaCha20-Poly1305) and pair them with the OS file picker / share sheet (`file_picker` and/or `share_plus`):

| Option | Format | Protection | Use Case |
| :--- | :--- | :--- | :--- |
| **Encrypted Backup (Recommended)** | `nomi-backup-YYYY-MM-DD.nomi` | XChaCha20-Poly1305 + Recovery Code | Safe to store anywhere (Google Drive, iCloud, Nextcloud, Telegram, email, SD card). |
| **Unencrypted Backup** | `nomi-backup-YYYY-MM-DD.json` | Plain readable JSON | Zero risk of lockout if recovery code is lost; users own their raw data. |

- **On-device storage remains unchanged**: SQLCipher stays always encrypted automatically via `FlutterSecureStorage` ([services.dart](file:///home/dsk/Projects/savings-365/lib/services.dart#L20-L41))—users never need to remember a database key.
- **Export flow**:
  1. User taps **Export backup** in Settings.
  2. Choose **Encrypted (`.nomi`)** (recommended) or **Unencrypted (`.json`)**.
  3. Show the appropriate warning:
     - Encrypted: *"Save your recovery code separately—without it, this file cannot be opened."*
     - Unencrypted: *"Anyone with access to this file can read all your financial data. Store it somewhere private."*
  4. Save via OS file manager / share sheet to any location the user chooses.
- **Restore flow**:
  1. On a fresh device (before locking currency), tap **Restore from file**.
  2. Open OS file picker and select a `.nomi` or `.json` file.
  3. If `.nomi`, prompt for the recovery code and decrypt with `unseal()`.
  4. Preview the ledger summary (currency + entry count) and confirm before calling `l.restore(data)` inside a transaction.

---

## 2. Savings Challenge Discoverability & UX

Right now the intro ([main.dart](file:///home/dsk/Projects/savings-365/lib/main.dart#L778-L779)) has only one line and the Savings tab ([features.dart](file:///home/dsk/Projects/savings-365/lib/features.dart#L547-L680)) jumps straight into the 365-day grid.

- **Show the big payoff number**:
  - $\sum_{n=1}^{365} n = 66{,}795$
  - On the **Intro slide**: *"Save 1 on day 1 up to 365 on day 365 → **66,795** in one year"* (formatted in the user's currency).
  - On the **Savings header card**: display **`Saved so far / 66,795`** alongside `X of 365 days · Y% · Z day streak`.
- **Explain "earmarking" clearly**:
  - Add a one-line helper under **Challenge settings**: *"Marking a day reserves that amount from your selected account—no money is moved. Tap a completed day again to undo."*
- **Dismissible "How it works" card** (shown when `marked.isEmpty`):
  - Explain flexible picks (small amount on tight days, bigger amount on payday).
  - Briefly contrast **Any day** vs. **Sequential** mode.
  - Primary CTA button: **`Mark your first day`**.
- **Smart suggestion chip**:
  - Above the grid, suggest a day (e.g., *"Today's pick: Day 1"* or *"Payday pick: Day 365"*).
- **Milestones**:
  - Celebrate checkpoints: **First 7 days**, **Day 30**, **10,000 saved**, **Halfway (50%)**, **Day 365**.
- **Widget discovery tip**:
  - Subtle one-line hint pointing to the existing **Add savings widget** button ([features.dart](file:///home/dsk/Projects/savings-365/lib/features.dart#L606-L607)).

---

## 3. Home Screen Widget Upgrades

Upgrade the widget from showing only a percentage to motivating, actionable numbers:

- **Small (2×2)**:
  - **Total saved** (bold hero number, e.g. `₹8,450`)
  - Compact progress bar + `42 / 365`
  - Streak badge (`🔥 14d`) + status (`Saved today` / `Tap to save`)
- **Medium (4×2)**:
  - Left: Total saved (`₹8,450 of ₹66,795`) + progress bar
  - Right: Streak (`🔥 14-day streak`) + next pick (`Next: Day 43`) or milestone countdown (`₹1,550 away from ₹10,000`)
- **Interaction**: Tapping the widget opens directly to the **Savings** tab.

---

## 4. Feature Discoverability & Standardized Empty States

Replace plain text + disappearing bottom popups with a consistent **3-part empty state card** across every tab:
1. Subtle icon (matching `nomi_theme.dart`)
2. Short headline + 1-line explanation
3. One primary action button

### Feature-Specific Copy
- **Home / Accounts** (when empty):
  - 2-step starter card: (1) *Set your starting Cash balance* → `Cash → Adjust balance`, (2) *Add a bank or digital wallet* → `Accounts`.
  - In the entry sheet, add 1-line hints explaining **Transfer** does not count as spending.
- **Bills** (two distinct empty states):
  - *0 bills created*: *"No bills yet"* — *"Track fixed bills, variable amounts, daily deliveries (like milk), or meter readings."* → **`Add first bill`**.
  - *Bills exist, all paid*: *"All bills settled ✓"* — *"Nothing due right now. Your next cycle will appear here automatically."* → subtle **`View paid bills`** / **`Add a bill`**.
  - Inside bill creation, briefly describe each type: *Fixed*, *Variable*, *Delivery*, *Meter*.
- **People** (`Menu → People`):
  - Add Menu subtitle: *"Track money lent, borrowed & repayments"*.
  - Empty state: *"No one tracked yet"* — *"Log money lent or borrowed, record repayments, and set follow-up reminders. Use unique names for people with the same name."* → **`Add entry`**.
- **Loans**:
  - Add Menu subtitle: *"Principal, monthly EMIs & interest"*.
  - Empty state: *"No active loans"* — *"Track remaining principal, monthly EMIs, and interest payments."* → **`Add loan`**.
- **Investments**:
  - Empty state: *"No valuations yet"* — *"Manual offline tracker—add dated valuations anytime. No live quotes or bank sync."* → **`Add valuation`**.
- **Trust & Reminders**:
  - Add a subtle offline badge on Intro/Settings: *"100% offline · Encrypted on your device · No bank logins or tracking."*
  - Clarify reminders in Settings: *"Daily 7 PM savings nudge · 9 AM bill, loan & follow-up dues."*

---

## 5. Design Tokens & Flutter Code Quality

### Spacing & Typography Tokens
Add consistent constants to [nomi_theme.dart](file:///home/dsk/Projects/savings-365/lib/nomi_theme.dart):

```dart
abstract class NomiSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}
```

- Replace ad-hoc `SizedBox` / `EdgeInsets` numbers with `NomiSpace.*`.
- Define a small, reusable set of `TextStyle`s (`title`, `subtitle`, `body`, `caption`, `amount`).
- Create shared helper widgets for cards, section headers, and empty states.

### Linting & CI
- Add `flutter_lints` (or `very_good_analysis` for stricter checks):
  ```bash
  flutter pub add --dev flutter_lints
  ```
- Create `analysis_options.yaml` at the repo root:
  ```yaml
  include: package:flutter_lints/flutter.yaml
  ```
- Run regularly and in a free **GitHub Actions** workflow:
  ```bash
  dart format --output=none --set-exit-if-changed lib test
  flutter analyze lib test
  flutter test
  ```

---

## 6. Immersive Sound Effects, Haptics & Illustrations

Build on `audioplayers` and [feedback.dart](file:///home/dsk/Projects/savings-365/lib/feedback.dart):

- **Distinct sounds** (short 80–250ms, normalized volume, respect silent mode & mute toggle):
  - *Marking a savings day*: warm, soft chime (slightly higher pitch as streak grows or on milestones).
  - *Logging an entry*: subtle, crisp tap.
  - *Undoing a day*: softer, lower-pitch click.
  - *Completing a bill/loan*: soft 2–3 note resolution chord.
- **Layered haptics**:
  - `HapticFeedback.selectionClick()` for taps
  - `HapticFeedback.lightImpact()` for saving a day
  - `HapticFeedback.mediumImpact()` for milestones
- **Subtle motion & cohesive SVGs**:
  - Unified stroke weight and `nomi_theme.dart` palette across all SVGs.
  - Muted/monochrome empty states vs. warm full-color completed states.
  - Quick scale pop + animated counter roll-up when marking a savings day.
  - Light celebratory burst on milestones (Day 7, 30, 100, 365).
  - Gentle fade + slide on Intro slides.

---

## 7. Open-Source License, Legal Pages & About / Maker Screen

### Repository Files
1. **`LICENSE` — GNU GPLv3 (`GPL-3.0-or-later`)**
   - Ensures all forks and modified versions remain open source under the same license.
   - Add a brief license header / notice in `README.md`.
2. **`PRIVACY.md`**
   - Plain-English statement: 100% offline, no analytics/ads/servers, local SQLCipher encryption, notifications permission for local reminders only, storage access only for user-initiated backup export/import, and user responsibility for recovery codes.
3. **`TERMS.md`**
   - Not financial/tax/legal advice; provided "as is" under GPLv3 without warranty; user is responsible for keeping backups and recovery codes safe.
4. **`CONTRIBUTING.md`**
   - How to set up Flutter & run the app locally (`flutter pub get --enforce-lockfile`, `flutter test`).
   - Code style & checks required before opening a PR (`dart format`, `flutter analyze`, `flutter test`).
   - Bug report & feature request guidelines (include app version, OS version, steps to reproduce).
   - Commit / PR expectations (small, focused PRs; keep dependencies free/open-source to preserve F-Droid compatibility; no proprietary trackers or analytics).
   - License confirmation: all contributions are licensed under GPLv3.
5. **`CHANGELOG.md`**
   - Track notable changes per release using Keep a Changelog format.

### In-App `Menu → About` Screen
- **Built by [Your Name]** + short bio (*"100% free, offline & open source"*).
- **App version** (e.g., `v1.0.0 (1)` — read from `package_info_plus` or build constant).
- Tappable links: **GitHub Repository**, **Portfolio**, **LinkedIn / X / Socials**.
- **Report a bug / Request a feature** → opens GitHub Issues.
- **Share Nomi** → shares the GitHub Releases link.
- **Privacy Policy** (readable offline in-app).
- **Terms & Disclaimer** (readable offline in-app).
- **Open-Source Licenses** (`showLicensePage()`, automatically listing packages + Manrope/Inter OFL fonts).

---

## 8. Versioning & Free Distribution

### Versioning Scheme
Use **Semantic Versioning** (`MAJOR.MINOR.PATCH+BUILD`) in `pubspec.yaml`:
- `MAJOR`: breaking schema/backup format changes (e.g. `2.0.0`)
- `MINOR`: new features (e.g. `1.1.0`)
- `PATCH`: bug fixes & UI polish (e.g. `1.0.1`)
- `+BUILD`: strictly increasing integer (`versionCode`) on every release so Android allows in-place updates.
- Tag every release in Git (`v1.0.0`, `v1.0.1`, …) and update `CHANGELOG.md`.

### Zero-Cost Distribution Channels
1. **Android Release Signing**:
   - Generate a local release keystore with `keytool` and **back it up safely** (never lose it, or users can't update in place).
   - Set final `applicationId` and configure `signingConfigs.release` in [build.gradle.kts](file:///home/dsk/Projects/savings-365/android/app/build.gradle.kts#L18-L39).
   - Build release APK:
     ```bash
     flutter build apk --release --split-per-abi
     ```
2. **GitHub Releases**: Upload the signed APK(s) with release notes and SHA-256 checksums.
3. **Obtainium**: Friends paste your GitHub repo URL to get automatic update notifications.
4. **IzzyOnDroid / F-Droid**: Submit once public and stable (removing Google Play Services dependencies makes Nomi eligible for clean F-Droid inclusion without `NonFreeNet` flags).
5. **iOS (Free)**: Document AltStore / SideStore sideloading in `README.md` if iOS friends want to test without an Apple Developer account.
