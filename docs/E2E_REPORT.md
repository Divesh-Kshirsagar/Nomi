# Nomi E2E Test & Feedback Implementation Report

**Build / Branch:** `8e784e7` (`main`) + local feedback & E2E changes  
**Date:** 2027-01-01  
**Host:** Linux x64 (Pop!_OS 24.04 LTS, kernel `7.3.9-76070309-generic`)  
**Flutter devices:** Linux desktop, Chrome web (no Android/iOS emulator or physical device connected)

---

## 1. Baseline Results (Before Feedback Changes)

| Command | Result | Notes |
| --- | --- | --- |
| `flutter analyze lib test tool` | **Pass** | No issues found (9.6s) |
| `flutter test` | **Pass** | 9 / 9 existing tests passed |
| `python3 verify.py` | **Pass** | `Ledger checks passed` |
| `flutter test test/e2e_suite_test.dart` | **Pass** | 20 / 20 E2E & UX checks passed |

### Baseline Performance Measurements (`PF03` / `PF04`, headless VM / SQLCipher in-memory)

| Metric | Baseline | Budget | Status |
| --- | --- | --- | --- |
| Daily write average (`30x expense`) | `0.10 ms` | `≤ 250 ms` | **Pass** |
| Large fixture seed (`10k txns, 20 accounts, 500 people, 1k cycles, 100 holdings, 364 marks`) | `421 ms` | — | Recorded |
| Large History query (`limit 100`) | `1 ms` | `≤ 500 ms` | **Pass** |
| Large People query (`500 rows`) | `0 ms` | `≤ 500 ms` | **Pass** |

### Baseline Visual Artifacts
Existing fixture screenshots in `design/`:
- `design/intro.png`
- `design/home.png`
- `design/savings.png`
- `design/bill.png`

---

## 2. Findings & Reproducible Steps

### Finding 1 (Medium / P1 — `PE02`): `Ledger.person()` does not trim whitespace on direct calls
- **Location:** `lib/ledger.dart:149` (`final id = name.toLowerCase();`)
- **Reproducible sequence:**
  1. Start with `Lent` fixture (`Rohan` owed 34 via Cash).
  2. Call `l.person('lent', ' rohan ', 600, 'cash', today, '', 'cash')`.
  3. Query `select * from people`.
- **Expected:** 1 person row (`rohan`), net owed 40.
- **Actual:** 2 person rows (`rohan` and `' rohan '`).
- **Impact:** UI `form()` in `lib/main.dart:348` already calls `v.trim()`, so interactive UI flows are unaffected. Direct callers (imports, scripts, tests) should trim or `Ledger.person` should normalize with `name.trim().toLowerCase()`.

### Finding 2 (Blocked — Hardware / OAuth / Signing)
The following flows from `docs/Nomi-E2E.md` are **Blocked** in this Linux-only headless environment:
- Android API 32/33+ & physical phone runs, iOS simulator & physical iPhone runs
- `PF01` / `PF02` / `PF05` / `PF08` physical-device `--profile` FrameTiming and 60/120 Hz DevTools traces
- `NT01`–`NT06` real OS notification permission dialogs and wall-clock delivery
- `DR02`–`DR06` live Google Drive OAuth backup/restore (mocked backup flow passes in `test/backup_test.dart`)
- `UX04` TalkBack / VoiceOver screen-reader traversal on physical hardware

---

## 3. Feedback Implementation (Animations, Haptics, Sound Effects)

Implemented per `docs/Nomi-E2E.md` Feedback & Implementation sections:
- **`lib/feedback.dart`**
  - Typed `FeedbackEvent` enum (no names, amounts, or ledger data passed).
  - `FeedbackPreferences`: `motionEnabled = true`, `hapticsEnabled = true`, `soundsEnabled = false` (sounds off by default).
  - `FeedbackController` with injectable haptic/sound adapters, 150 ms per-event debounce, and error-swallowing guards so feedback failures never fail a committed write.
  - `duration(context, base)` returns `Duration.zero` when `MediaQuery.disableAnimationsOf(context)` is true or motion is disabled.
- **`lib/nomi_theme.dart`**
  - `NomiDock` wraps active pill/label transitions in `AnimatedSize` (180 ms ease-out, `Duration.zero` under reduced motion).
- **`lib/main.dart`**
  - Added Settings toggles for **Animations**, **Haptic feedback**, and **Sound effects**.
  - Emits `dockSelected` (ignoring repeated active tab), `currencyCommitted`, `backupVerified`, and `validationError`.
- **`lib/features.dart`**
  - `AnimatedSwitcher` (160 ms, reduced-motion safe) on Home balance total.
  - Emits `movementSaved`, `partialRepayment`, `settlementComplete`, `dayConfirmed`, `dayUndone`, `challengeCompleted`, `billPaid`, and `valueUpdated` strictly after atomic commit.
- **`test/feedback_test.dart`**
  - Unit & widget tests covering default preferences, 150 ms debounce, adapter error swallowing, sound-off guard, and active-tab ignore.

---

## 4. Retest & Regression Summary

| Command | Result | Notes |
| --- | --- | --- |
| `flutter analyze lib test tool` | **Pass** | No issues found (2.3s) |
| `flutter test` | **Pass** | 34 / 34 tests passed (9 existing + 20 E2E + 5 feedback) |
| `python3 verify.py` | **Pass** | `Ledger checks passed` |

### Baseline vs Post-Feedback Comparison (`PF03` / `PF04` / `PF08`)

| Metric | Baseline | Post-Feedback | Delta | Regression? |
| --- | --- | --- | --- | --- |
| Daily write avg (`30x expense`) | `0.10 ms` | `0.09 ms` | `-0.01 ms` | No |
| Large fixture seed (`10k txns`) | `421 ms` | `448 ms` | `+27 ms (+6.4%)` | No (within `<10%`) |
| Large History query (`limit 100`) | `1 ms` | `1 ms` | `0 ms` | No |
| Large People query (`500 rows`) | `0 ms` | `0 ms` | `0 ms` | No |

These results cover automated checks on the host. They do not establish frame timing, accessibility or audio quality on physical devices.

## Follow-up after 82a50ac

All 36 Flutter tests passed, including regression coverage for padded and blank person names, distinct sound cues, playback failures and disabled motion. Static analysis and ledger checks passed. The 10,000-entry fixture took 460 ms to seed on this run. Average write time was 0.09 ms and the first 100 history rows took 1 ms.

### Device checks still needed

1. In Settings, enable Sound effects. Expect a single preview. Save an expense and compare its click with the ping for a savings milestone. Cancel an entry and submit invalid input. Both should stay silent.
2. Toggle haptics, motion and sound independently. Relaunch and verify the choices persist. Check silent mode on Android and iOS.
3. With system reduced motion enabled, switch tabs and mark a day. Confirm that the new transitions are skipped and the totals still update. Repeat with motion enabled and inspect frame timing in profile mode.
