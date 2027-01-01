# Nomi • Agent handoff  /  8addc4c

## Start

Test plan • build 8addc4c • use a separate copy per device

Stage | Instruction | Execution detail
--- | --- | ---
01  Scope | Run the Flows sheet in ID order. Filter P0 first. | P0 covers essential operations and data integrity. P1 covers additional paths. IDs remain stable across reports. Rows are specifications, not completed tests.
02  Protect data | Use isolated emulators, test phones and synthetic ledgers. | Never clear the owner's installation or upload personal records. Do not capture names, balances from real accounts, OAuth tokens or recovery codes. Restart from the named fixture for each row.
03  Baseline | flutter pub get --enforce-lockfile → flutter analyze lib test tool → flutter test → python3 verify.py | Run flutter test tool/preview.dart separately on a disposable checkout. It writes design screenshots. Check README.md for SDK and OAuth setup. Resolve new test packages using Flutter Pub.
04  Automation | Create integration_test flows with flutter_test and SDK integration_test. Use a separate test application ID. | Use semantic labels, scoped form locators and stable ValueKeys added where necessary. For OS prompts use platform automation. Never auto-grant when testing the permission dialog. Wait for state changes with deadlines.
05  Platforms | Android API 32 and 33+, current Android physical phone, supported iOS simulator and physical iPhone. | Include compact and large devices at 60 and 120 Hz. Android and iOS permission behavior differs. Run real alerts and Drive separately from deterministic mocks.
06  Execution | Record OS, device, build SHA, refresh rate, locale, zone, fixture, theme and network in Runs. | Save one workbook per configuration. Use Pass, Fail, Blocked or Skipped. Record actuals and redacted artifact paths. Missing OAuth, signing or hardware is Blocked.
07  Report | Return tests, commands, pass totals, regressions, timings, screenshots and issue links. | For each failure include ID, smallest reproducible sequence, expected and actual, severity, frequency and trace. Re-run failed cases and adjacent flows. Flag every open P0 or untested platform.
08  Boundaries | Validate this build before adding proposed sensory feedback. | Feedback and Implementation are design guidance. Performance targets are provisional. No push server, bank sync, CSV, currency editor, automatic Drive merge or live quotes.
09  Code map | lib/main.dart • boot, onboarding, common forms, settings. lib/features.dart • tab and feature views. | lib/ledger.dart and schema.sql • balances and invariants. lib/services.dart • SQLCipher, OS notifications, Drive. lib/nomi_theme.dart • colors, glass and dock. test/ • existing baselines.

## Fixtures

Independent synthetic seeds • all monetary values in whole units unless specified

Seed | Preparation | Baseline or constraint
--- | --- | ---
Fresh | New disposable installation with no settings or keys. | Do not reuse an initialized database to test setup.
Blank | Complete setup in USD. No opening funds or transactions. | Cash 0. Challenge unlinked, pick any day. Reminders off.
Base | Blank → adjust Cash to 1000. Add Bank named Bank with opening 500. | Total 1500. Select accounts explicitly. Do not trust dropdown order.
Lent | Base → Lent 34 from Cash to Rohan. | Cash 966. Rohan owes 34.
Paid | Base → Rent 300 once paid with logging from Cash. | Cash 700. One expense linked.
Loan | Base → loan of 100 across 3 monthly installments. | No cash movement until repayment.
Holding | Base → Stock cost 100, value 125 today. | Change 25.
Near end | Seed marks 1–364 in order using a test database and real schema. | Saved 66,430. One unmarked tile. Enable reminders.
Clock | Base with notifications granted. Use dedicated emulator clock or injected clock and controlled local dates. | Test 2027 and leap year 2028. Never change the owner's device clock.
Drive | Two isolated installs with configured OAuth and dedicated Google test identity. | Separate mock runs from live. Restore before currency selection. Keep codes outside reports.
Harness | In-memory or temporary encrypted SQLite and mock HTTP endpoint. | See test/ledger_test.dart, storage_test.dart, backup_test.dart, reminders_test.dart and app_test.dart.
Large | Generate 10000 transactions across 20 accounts, 500 people, 1000 cycles, 100 holdings and 364 marks. | Use deterministic seed 365, unique IDs, realistic dates and FK-safe writes. Record totals before running.

## Flows

68 functional scenarios • reset to named fixture before each row

ID | Risk | Area | Start | Actions | Expected result
--- | --- | --- | --- | --- | ---
ON01 | P0 | Setup | Fresh • offline | Launch → Next through all four slides. Back once, then choose currency. | Privacy, saving, bills and people, accounts appear in order. Back returns one slide. No login required.
ON02 | P1 | Setup | Fresh | Skip introduction → search by INR, rupee, ₹ and nonsense. Clear field. | Matching codes, names and formatted samples update. Empty results recover on clear. Permanent warning remains visible.
ON03 | P0 | Setup | Fresh | Select USD → Go back → restart before confirming. | No settings or opening account created. Currency is still selectable.
ON04 | P0 | Setup | Fresh | Choose INR → Lock INR & finish → answer system prompt → Continue to Nomi → restart. | One Cash account at zero. Goal ₹66,795. Home returns directly. Settings shows locked INR without editor.
ON05 | P0 | Setup | Fresh per currency | Repeat setup in JPY, USD, EUR, GBP, KWD. Record respectively 1, 1.23, 1.23, 1.23, 1.234. | Ledger values 1, 123, 123, 123, 1234 minor units. Locale changes preserve code and digits. Try one extra decimal and expect rejection.
ON06 | P1 | Setup | Fresh | Interrupt immediately after lock and before leaving Welcome. Resume offline. | Either selection remains uncommitted or complete ledger opens. No second Cash or changed code.
HM01 | P0 | Home & navigation | Base | Tap wallet → Cash → Back twice. Tap bell → Done. Visit Savings → Menu → Home. | Wallet opens Accounts. Detail returns to Accounts then Menu. Bell opens Settings. Dock marks one active tab.
HM02 | P1 | Home & navigation | Base | Tap eye, navigate away and back, then reveal. | Home total, Cash and recent amounts hidden until reveal within session. Check other screens separately. This control only masks Home.
HM03 | P1 | Home & navigation | Blank | Open Home, History, Bills and People without data. | No fabricated entries. Clear empty history and illustrated paid and settled states.
HM04 | P0 | Home & navigation | Base | Open Add entry, select Expense, type amount, dismiss via Back or swipe. Repeat for each sheet. | No posting, stale form or disabled dock. Back closes keyboard and sheet before leaving page.
HM05 | P1 | Home & navigation | Base | Use Menu to open every feature. Scroll down then switch pages and use system Back. | Accounts, People, Bills, Loans, Investments, History and Settings reachable. New pages start at top.
AC01 | P0 | Accounts | Blank | Wallet → Add account → Bank named Main with 500. Add Wallet named Travel with 0 and Cash named Tips with 10. | Total 510. Two opening movements. Zero balance creates no movement.
AC02 | P1 | Accounts | Base | Add empty name, duplicate Cash and negative opening amount. | No new account or posting. Error leaves form editable.
AC03 | P0 | Accounts | Base | Cash → Adjust balance → 950 with note Counted. Repeat same amount. | Cash 950. Total 1450. Exactly one negative adjustment of 50. Note visible in history.
AC04 | P0 | Accounts | Blank | Add entry → Transfer. | Opens Accounts with guidance. No movement.
AC05 | P0 | Accounts | Base | Accounts → Transfer → Cash to Bank 125. Open both timelines. | Cash 875, Bank 625. Total 1500. One transfer appears in both timelines without double counting.
AC06 | P0 | Accounts | Base | Home → Transfer → same source and destination. Correct destination and retry once. | First attempt rejected. Corrected attempt posts once.
TX01 | P0 | Daily entry | Base | Home → Add entry → Expense → Cash 12.50, category Food, tags tea, work, tea, note Lunch, today. Save and open history row. | Cash 987.50, total 1487.50. One debit, two distinct tags, correct note and date.
TX02 | P0 | Daily entry | Base | Income → Bank 100.25 → Salary → Bank transfer. Relaunch. | Bank 600.25 and total 1600.25. Credit persisted once.
TX03 | P1 | Daily entry | Base | Repeat expense for Cash, Card, Bank transfer and Digital wallet. Choose account explicitly. | Payment mode persists independently of account. Detail shows selected mode and amount.
TX04 | P0 | Daily entry | Base | Try blank, zero, negative, 1.001, letters and oversized input. Try 1,25. | Invalid amounts leave balances intact. Decimal comma records 125 minor units. Check pasted input.
TX05 | P1 | Daily entry | Base | Save six dated entries, including a backdated one. Home → See all → open a row → Close. | Home shows latest five. Full history sorts by date then insertion order. Detail shows direction, tags and notes.
TX06 | P0 | Daily entry | Base | Rapidly double-tap Save. Background immediately. Kill and relaunch disposable instance. | At most one complete movement per confirmed intent. Flag duplicate or partial records.
TX07 | P1 | Daily entry | Blank | Spend 10 from Cash. | Negative balance of 10 allowed. Verify sign, contrast and total.
PE01 | P0 | People | Base | Add entry → Lent 34 to Rohan from Cash. Inspect People → Rohan. | Cash 966. Rohan owes 34. Single dated movement.
PE02 | P0 | People | Lent | People → Lent 6 to ' rohan ' → Borrowed 10 from ROHAN. | One person, net owed to user 30, Cash 970. Verify timeline signs.
PE03 | P0 | People | Lent | Partial repayment → 10 to Cash → Settle in full → confirm 24. | Intermediate due 24 and Cash 976. Final Cash 1000, net zero, All settled. No active repayment controls.
PE04 | P0 | People | Base | People → Borrowed 50 from Ana → return 15 → settle 35 via Cash. | Cash moves 1050 → 1035 → 1000. You owe 50 → 35 → settled.
PE05 | P0 | People | Lent | Try repayment 35, zero, and changing full settlement to 20. | All rejected. No extra movement. Amount remains 34.
PE06 | P1 | People | Blank | Lend to blank name. Add two distinct names with notes, dates and next-day follow-ups. | Blank rejected. Separate contacts and correct details. Test cancellation on settlement in NT04.
SV01 | P0 | Savings | Base | Savings → Pick any day → 240 → cancel then confirm. Mark day 5. | Cancel unchanged. Saved 245, remaining 66,550, 2 of 365, rounded 1%, one-day streak. Total stays 1500.
SV02 | P0 | Savings | Base | Settings row → Sequential → attempt day 2 first → mark 1 then 2. | Only lowest missing day selectable. Saved 3. Repeat completed tile prompts undo.
SV03 | P1 | Savings | Base | Any → mark 240 → switch to Sequential → mark 1 → undo 1. | Day 240 remains. Next available is 1 again. Mode persists after relaunch.
SV04 | P1 | Savings | Base | Pick a random day repeatedly, cancel once and confirm another. | Suggested day always unmarked. Dialog amount equals number. Cancel leaves all metrics unchanged.
SV05 | P0 | Savings | Base | Reserve in Cash → mark 100. Switch to Bank → mark 50. Undo 100. | Initially Cash available 900. Finally Cash available 1000, Bank 450. Total unchanged. Existing marks keep original account links.
SV06 | P1 | Savings | Clock | Mark twice today and once tomorrow. Skip a full day and check again the following day. | Streak 1 then 2. Yesterday counts before today's mark. A missed full day resets streak.
SV07 | P0 | Savings | Near end | Mark 365 → restart → undo 365. | 100%, saved 66,795, remaining zero. Complete state and daily reminder cancellation. Undo restores 365 outstanding and daily schedule.
SV08 | P1 | Savings | Base | Scroll to day 365, rotate, confirm day, return to top. | 365 distinct cells. Last tile reachable above dock. Metrics and selection refresh.
BI01 | P0 | Bills | Base | Bills → Add bill → Fixed Rent 300, Once, today, Log expense on. Pay from Cash. | Cash 700. One linked expense. Paid row and All bills paid. No duplicate on resume.
BI02 | P0 | Bills | Paid | Tap paid Rent → cancel reopening, then Reopen → pay again with logging off. | Cancel no change. Reopen returns Cash to 1000 and deletes linked expense. Subsequent payment leaves Cash 1000.
BI03 | P0 | Bills | Base | Variable Electricity estimate 80 → adjust to 92.40 → pay Bank. | Bulb artwork. Bank 407.60. History uses actual amount. Verify toggle state before confirmation.
BI04 | P0 | Bills | Base | Deliveries by unit → Milk monthly at 2.50. Add quantities 1.5 and 2. Review and pay. | Estimate 8.75 with a single cycle debit. Actual can be overridden before Save.
BI05 | P0 | Bills | Base | Metered usage → rate 0.125. Record readings 100 and 113. Review. Try equal or declining readings. | 1.625 rounds once to 1.63. Invalid readings rejected. Verify no usage leakage to next cycle.
BI06 | P1 | Bills | Clock | Create Daily, Weekly, Monthly and Once bills. Move forward eight days and resume twice. | Missed cycles materialize once. Future pending cycles ordered by due date. Once never repeats. Overdue indicated.
BI07 | P0 | Bills | Clock | Monthly starting Jan 31. Pay early through February. Repeat in leap year. | Feb 28 or 29 then Mar 31. One row per bill per cycle. Early payment reveals next due.
BI08 | P1 | Bills | Base | Try missing bill name, negative rate, zero quantity, zero actual and duplicate payment. | Invalid fields rejected. Zero actual marks paid without movement. Repeated taps cannot double debit.
LN01 | P0 | Loans | Base | Loans → Add loan 100, three installments starting Jan 31. | 33.34, 33.33, 33.33. Month ends clamp. Outstanding 100. Opening a loan leaves cash unchanged.
LN02 | P0 | Loans | Loan | First installment → pay principal 10 plus 2 interest from Cash. | Cash 988, principal left 90, first installment 23.34. History separates principal and interest.
LN03 | P0 | Loans | Loan | Try excess principal then pay every installment with zero interest. | Excess rejected. Final Cash 900. Outstanding zero, paid rows inactive, history survives restart.
LN04 | P1 | Loans | Base | Try missing lender, 0, 601 and fractional installment counts, or more installments than minor units. | Validation without partial debt rows.
IV01 | P0 | Investments | Base | Investments → Add investment. Repeat each type with cost 100 and value 125. | Mutual fund, Stock, Fixed deposit, Bond and Gold / commodity show +25 each. No liquid balance change.
IV02 | P1 | Investments | Holding | Update to 90 today, then 80 on same date, then enter 150 yesterday. | Latest stays 80, change −20. Same date replaces rather than duplicates. Backdating preserves latest value.
IV03 | P1 | Investments | Holding | Set value zero. Reject negative value, zero initial cost or blank name. | Full decline shown. Invalid inputs leave prior records intact.
NT01 | P0 | Notifications | Fresh device | Finish setup → Allow. Repeat on existing ledger without prompt marker and missing permission. | OS prompt where supported, reminders enabled and daily alarm scheduled. Existing data preserved. No repeated prompts after restart.
NT02 | P0 | Notifications | Fresh device | Deny request. Retry Local reminders. Block in OS, resume, reallow in OS and toggle on. | No active reminder while denied. Actionable Settings message. Switch reflects permission. Recovery schedules once.
NT03 | P0 | Notifications | Clock | Run Asia/Calcutta, Asia/Kolkata and GMT+05:30 before and after 19:00. Check pending alarm and observe delivery. | 19:00 local equals 13:30 UTC. After 19:00 next day targeted. No scheduling error. OS delivery may be delayed.
NT04 | P0 | Notifications | Clock | Tomorrow create pending bill, follow-up and installment. Pay, settle and repay respectively before 09:00. | Three 09:00 local alerts initially. Each completion removes its alert. No amounts or names in notifications.
NT05 | P1 | Notifications | Clock | Disable reminders, relaunch, enable, reboot and resume. Repeat across DST and travel. | Off cancels app alarms. On reschedules without duplicates. Check wall-clock time on resume. Record actual delivery separately.
NT06 | P1 | Notifications | Clock | Seed 62 future dues, one past due. Resume. Pay first four and check again. | Up to 58 future one-shots sorted earliest first plus daily if incomplete. Past times excluded. Slots refill.
DR01 | P0 | Drive | No OAuth | Settings → Back up now or intro → Restore. Cancel and test missing configuration with synthetic key. | No upload on cancel. Missing configuration explained. Offline app stays usable.
DR02 | P0 | Drive | Drive | Settings → Back up now → preserve recovery code securely → I saved it → authorize test account. | Only Drive app data scope. New opaque snapshot, authenticated download and last verified time. No key in evidence.
DR03 | P0 | Drive | Drive | Upload twice with a new entry in between. On fresh second device enter code and choose older snapshot. | Distinct versions. Confirm preview before commit. Older balances, history and permanent currency restored. Newer snapshot retained.
DR04 | P0 | Drive | Drive | Wrong code, damaged ciphertext, offline download, revoked consent and cancellation at confirmation. | No partial ledger or data loss. Retry intact backup on fresh target. Distinguish failure from cancel.
DR05 | P1 | Drive | Drive | Exercise more than one list page, over 32,000,000 bytes and unsupported version via test double. | Pages reachable. Oversize and incompatible payloads fail safely. Existing settings never overwritten.
DR06 | P0 | Drive | Drive | Edit independently on two devices and upload both. Compare snapshot choices. | Both immutable snapshots retained. Manual restore only on uninitialized ledger. No automatic merging.
DB01 | P0 | Integrity | Base | Airplane mode → several entries → restart → open each module. | Balances, timeline and currency survive. No bank sign-in. No network needed for local tasks.
DB02 | P0 | Integrity | Harness | Run storage and backup tests with wrong database key, bad foreign key, partial write and damaged backup. | Encrypted database rejects wrong key. Failed transaction rolls back. Valid ledger still readable.
DB03 | P0 | Integrity | Base | Update same signed build in place on test device. Open Home, People, Savings, Settings. | No forced reset or duplicated cycles. Currency, balances, marks and settings preserved.

## Journeys

Run each chain continuously on one disposable installation

ID | Sequence | Cross-screen checkpoints
--- | --- | ---
J1 | Fresh → ON04 → Cash 1000 → Bank 500 → transfer 125 to Bank → lend 34 Cash → receive 10 → restart → settle. | After partial payment Cash 851 and Bank 625. After settlement Cash 875, total 1500 and net zero.
J2 | Base → reserve day 240 in Cash → pay Rent 300 with logging → reopen → undo day 240. | Cash 700 with available 460 after payment. Reopen restores available 760. Undo restores available 1000.
J3 | Clock → enable → add bill, loan and follow-up tomorrow → background → settle one → reboot → resume → disable. | Check pending counts before and after each change, generic body, no duplicate delivery and empty queue after disable.
J4 | Drive → back up J1 → add day 365 → second backup → restore latest on clean device → offline restart. | Total 1500, day 365 marked and 66,430 remaining. Try older snapshot on another fresh target. No cross-device overwrites.

## Performance

Suggested targets • physical device profile mode • record actual p50, p95 and worst

ID | Path | Method | Proposed budget or investigation trigger
--- | --- | --- | ---
PF01 | Cold and warm start | flutter run --profile on real hardware. Capture 20 launches each on Blank and Large. Time launch to usable Home, including database unlock. | Cold p95 ≤ 2 s. Warm ≤ 750 ms. Report first-install setup separately.
PF02 | Navigation and scroll | Capture Flutter FrameTiming build and raster durations separately with addTimingsCallback. Repeat 10 passes through grid, history and People. Save DevTools trace. | p95 for each stage ≤ 1000 / Hz ms. Under 1% over budget. Record 60 Hz and 120 Hz separately.
PF03 | Daily writes | 30 runs each for TX01, PE01, BI01, SV01. Measure final tap to visible updated value and durable commit separately. | Local p95 ≤ 250 ms to visible change. No double writes. Inspect synchronous SQL and reminder rescheduling.
PF04 | Scaling | Compare Blank, Base and Large. Open History, People, Bills and Loans 20 times. Record query count, build and layout. | Investigate p95 over 500 ms or >2× Base. Check repeated queries per cycle and eagerly constructed children.
PF05 | Memory | Capture heap and RSS after warm-up and after 30 dock, sheet and image loops. Trigger GC before each comparable snapshot. | Investigate retained heap growth >10% or monotonic growth. Inspect decoded images, controllers and listeners.
PF06 | Backup | Time snapshot, encryption, upload, download, authentication and restore separately at 1 and 10 MB. Test constrained network and interruptions. | Record throughput and peak memory. Flag UI stalls >100 ms, uncontrolled retries or partial data. Keep network time distinct.
PF07 | Reminders | Measure 60 queued dues through 20 resumes and repeated quick writes. Compare pending alarms and time to settle. | No duplicates, scheduling races or sustained background work. Separate scheduled time from OS delivery delay.
PF08 | Effects A/B | Repeat PF02–05 on identical builds with effects on and off. Collect 3 paired traces per configuration. | Investigate >10% regression, repeated playback or new missed frames. Do not benchmark debug APKs.

## UI UX

Review in both themes • capture paired screenshots and accessibility notes

ID | Context | Exercise | Acceptance checks
--- | --- | --- | ---
UX01 | Visual baseline | Compare design/intro.png, home.png, savings.png and bill.png with tool/preview.dart fixtures at 390 × 844. | Ceramic and leather art has no crop bleed. One solid Add entry pill. Clear focus, aligned balances, readable glass.
UX02 | Responsive | 320 × 568, 390 × 844, tablet, rotation, cutout and keyboard. Inspect all sheets and final tile. | No overflow, clipped actions or obscured Save. Scroll to errors. Dock clears gesture area.
UX03 | Typography | 100%, 150%, 200% text size. Long names, large negative balances, zero, 3 decimals, RTL device locale. | Check currency glyphs, wrapping, tabular alignment and unambiguous signs. Report untranslated strings separately from layout defects.
UX04 | Accessibility | TalkBack and VoiceOver traversal of onboarding, dock, currency dialog, amount inputs, switches and challenge. | Names and selected states announced once. Focus restored after dismiss. Target ≥48 logical pixels. No color-only states.
UX05 | Contrast | Sample text against light, dark and high-contrast backgrounds, including wallet photo and disabled days. | Aim for 4.5 to 1 body contrast and 3 to 1 large text or meaningful controls. Check opaque fallback and text scaling.
UX06 | Recovery | Cancel destructive choices, use system Back, lose focus during input, double tap and recover from errors. | No accidental saves, stale sheets, duplicate routes or leaked values. Errors are actionable and stay visible.
UX07 | Input speed | Time five repeats of lending 34, marking a day and paying a bill. Count taps, keyboard switches and corrections. | Report median task time, abandonments and unnecessary steps. Verify account and amount before confirmation.
UX08 | Privacy | Toggle eye, inspect lock-screen reminders, app switcher, screenshots and logs on synthetic data only. | Home hides the intended fields. Report remaining exposure explicitly. No sensitive notification text, key or token leakage.
UX09 | Feedback modes | After adding effects, repeat flows with reduced motion, silent mode, DND, unsupported haptics, screen reader and rapid taps. | Same outcomes with every effect disabled. No repeated sound on rebuild, resume, scrolling or restore.

## Feedback

Proposed interaction cues • successful writes only after commit • optional audio

Flow | Trigger | Motion | Haptic | Sound effect | Guard
--- | --- | --- | --- | --- | ---
ON01–03 | Slide or search | 180 ms fade and 8 dp translation | None | None | Keep focus stable during filtering.
ON04 | Currency committed | 220 ms check fade | One light impact | Soft click 70 ms | Never cue on opening confirmation.
HM01 | Dock selection | 180 ms pill width and label fade | Selection click | None | Ignore repeated active tab.
HM04 | Entry sheet | Use native modal transition | None | None | Avoid adding a second slide.
AC05 / TX01–02 | Movement saved | 160 ms row fade and total crossfade | Light impact | Muted tap 90 ms | One cue per transaction, including transfers.
PE02–04 | Repayment or settlement | 180 ms balance update. 240 ms settled art reveal | Light for partial, medium for final | Soft pop on final only | No second cue from the linked transaction.
SV01–04 | Day confirmed | 140 ms fill then 220 ms progress ease-out | Selection click | Single coin tick 80 ms | Undo uses reverse fade without reward sound.
SV07 | 365th mark | 320 ms ring completion and badge reveal | Medium impact once | Single glass ping 180 ms | Replace ordinary day cue. Never replay at launch.
BI01–05 | Bill paid | 180 ms check and 220 ms row move | Light impact | Soft tick 90 ms | Reopen without success sound. Preserve scroll anchor.
LN02 / IV02 | Principal or value updated | 180 ms numerical crossfade | Light impact | None | Avoid counting through misleading amounts.
NT01 / DR01 | System prompt | Use platform motion | None | None | Do not layer audio over OS dialogs.
DR02–04 | Backup verified or restore committed | Indeterminate progress then 180 ms check | Light impact | Optional pop 100 ms | No success before verification. No per-row cues.
All forms | Validation or failed write | 120 ms inline error fade and focus | Optional single light impact | None | Announce error. No shake, flash or success cue.

## Implementation

Guide for the next agent • proposed enhancements, separate from baseline E2E

Step | Integration point | Implementation and verification
--- | --- | ---
01 • Baseline | Branch from 8addc4c | Run tests first. Preserve numeric, storage, permission and backup behavior. Capture matching before and after traces. Keep enhancements behind preferences.
02 • Events | lib/main.dart form and direct writes in lib/features.dart | Define a typed event for movement, bill, settlement, mark, completion and backup. Emit exactly once after atomic returns or verified async success. Do not emit inside build, SQL callbacks, retries or resume. Guard rapid double submits.
03 • Controller | Proposed lib/feedback.dart | Inject motion, haptic and effect adapters. Pass event type only. Do not pass names or amounts. Feedback failure cannot fail a committed write. Check mounted after awaits. Dispose resources and cancel pending cues on background.
04 • Animation | lib/nomi_theme.dart and feature widgets | Use AnimatedSwitcher with stable keys, AnimatedContainer and TweenAnimationBuilder. Keep numbers sized to final value. Animate visible tiles only. Prefer opacity and transforms over animated blur. Reuse platform sheet motion.
05 • Accessibility | MediaQuery.disableAnimationsOf(context) | Use zero duration and no decorative motion when requested. Keep final state and semantics visible. Provide motion, vibration and sound controls. Test without audio, vibration or color.
06 • Haptics | Flutter services HapticFeedback | Use selectionClick for choices and lightImpact or mediumImpact on committed actions. Honor device preferences. Debounce repeated events around 150 ms. Test on physical devices. Skip unsupported patterns.
07 • Sound design | Proposed assets/sfx directory | Use original or licensed non-musical one-shots, short attack, softened tail, matched low loudness. Track license and source per file. Bundle locally in pubspec. Avoid speech, loops and financial information.
08 • Playback | Settings and audio adapter | Start with sounds off. Use SystemSound.click where suitable. For custom samples resolve a compatible player via flutter pub add and commit lockfile. Preload on opt-in, limit overlap, respect mute and DND, avoid interrupting other audio. Suppress playback if platform policy is uncertain.
09 • Preferences | Device-local settings separate from ledger | Persist opt-ins per installation. Exclude from Drive restores. OS reminder sounds belong to notification channels and permissions. In-app cues must never prompt for notification or microphone access.
10 • Tests | Unit, widget and device layers | Spy on adapters for exactly one success event. Assert none on cancel, rollback, disabled preferences, rebuild or retry. Pump start, midpoint and final frame plus reduced-motion mode. Confirm cues on physical hardware and run PF08 and UX09.

## Runs

Duplicate a row per configuration • attach a redacted report

Run ID | SHA and mode | Device • OS • Hz | Locale • zone • scale | Theme • network • seed | Results and blockers | Evidence directory
--- | --- | --- | --- | --- | --- | ---
Run 01 |  |  |  |  |  | 
Run 02 |  |  |  |  |  | 
Run 03 |  |  |  |  |  | 
Run 04 |  |  |  |  |  | 
Run 05 |  |  |  |  |  | 
Run 06 |  |  |  |  |  | 
Run 07 |  |  |  |  |  | 
Run 08 |  |  |  |  |  | 
Run 09 |  |  |  |  |  | 
Run 10 |  |  |  |  |  | 
Run 11 |  |  |  |  |  | 
Run 12 |  |  |  |  |  | 
