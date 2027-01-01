import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nomi/feedback.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/main.dart';
import 'package:nomi/nomi_theme.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  testWidgets('Dock keeps a constant span during interrupted transitions', (
    t,
  ) async {
    final selection = ValueNotifier(NomiTab.home);
    addTearDown(selection.dispose);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: ValueListenableBuilder(
                valueListenable: selection,
                builder: (_, tab, child) => NomiDock(
                  current: tab,
                  onSelect: (next) => selection.value = next,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final tabs = find.descendant(
      of: find.byType(NomiDock),
      matching: find.byType(InkWell),
    );
    final start = t.getTopLeft(tabs.first);
    final end = t.getBottomRight(tabs.last);
    for (final next in [
      NomiTab.menu,
      NomiTab.savings,
      NomiTab.home,
      NomiTab.menu,
    ]) {
      selection.value = next;
      await t.pump();
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 16));
        expect((t.getTopLeft(tabs.first) - start).distance, lessThan(.1));
        expect((t.getBottomRight(tabs.last) - end).distance, lessThan(.1));
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpAndSettle();
    expect(find.text('Menu'), findsOneWidget);
  });

  test('FeedbackController defaults: sounds off, motion and haptics on', () {
    final fb = FeedbackController();
    expect(fb.preferences.motionEnabled, isTrue);
    expect(fb.preferences.hapticsEnabled, isTrue);
    expect(fb.preferences.soundsEnabled, isFalse);
  });

  test('FeedbackController debounces rapid duplicate events', () {
    var now = DateTime(2027, 1, 1, 12, 0, 0);
    final haptics = <HapticKind>[];
    final sounds = <SoundKind>[];
    final fb = FeedbackController(
      preferences: FeedbackPreferences(soundsEnabled: true),
      onHaptic: (k) async => haptics.add(k),
      onSound: (k) async => sounds.add(k),
      clock: () => now,
    );

    fb.emit(FeedbackEvent.movementSaved);
    now = now.add(const Duration(milliseconds: 50));
    fb.emit(FeedbackEvent.movementSaved);
    expect(haptics, [HapticKind.light]);
    expect(sounds, [SoundKind.click]);

    now = now.add(const Duration(milliseconds: 200));
    fb.emit(FeedbackEvent.movementSaved);
    expect(haptics.length, 2);
    expect(sounds.length, 2);
  });

  test('FeedbackController swallows adapter failures', () {
    final fb = FeedbackController(
      preferences: FeedbackPreferences(soundsEnabled: true),
      onHaptic: (_) => throw StateError('unsupported'),
      onSound: (_) => throw StateError('muted'),
    );
    expect(() => fb.emit(FeedbackEvent.billPaid), returnsNormally);
  });

  test('FeedbackController suppresses sound when soundsEnabled is false', () {
    final sounds = <SoundKind>[];
    final haptics = <HapticKind>[];
    final fb = FeedbackController(
      onHaptic: (k) async => haptics.add(k),
      onSound: (k) async => sounds.add(k),
    );
    fb.emit(FeedbackEvent.dayConfirmed);
    expect(haptics, [HapticKind.selection]);
    expect(sounds, isEmpty);
    fb.emit(FeedbackEvent.dayUndone);
    expect(haptics, [HapticKind.selection]);
    expect(sounds, isEmpty);
  });

  test(
    'Successful cues are distinct and async adapter failures are contained',
    () async {
      final sounds = <SoundKind>[];
      final controller = FeedbackController(
        preferences: FeedbackPreferences(soundsEnabled: true),
        onSound: (s) async {
          sounds.add(s);
          throw StateError('unavailable');
        },
        onHaptic: (_) async {
          throw StateError('unsupported');
        },
      );
      controller.emit(FeedbackEvent.movementSaved);
      controller.emit(FeedbackEvent.dayConfirmed);
      controller.emit(FeedbackEvent.validationError);
      await Future<void>.delayed(Duration.zero);
      expect(sounds, [SoundKind.click, SoundKind.ping]);
    },
  );

  testWidgets('Reduced motion overrides app preferences', (t) async {
    final fb = FeedbackController();
    await t.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Builder(
          builder: (context) {
            expect(
              fb.duration(context, const Duration(milliseconds: 180)),
              Duration.zero,
            );
            return const SizedBox();
          },
        ),
      ),
    );
  });

  testWidgets('UX09: dock ignores repeated active tab and respects prefs', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final haptics = <HapticKind>[];
    final fb = FeedbackController(onHaptic: (k) async => haptics.add(k));
    final l = Ledger(
      sqlite3.openInMemory(),
      File('schema.sql').readAsStringSync(),
    )..start('USD', 'UTC');
    await t.pumpWidget(Nomi(l, const {'USD': 'US dollar'}, feedback: fb));
    await t.pumpAndSettle();

    // Tap active Home tab -> no feedback
    await t.tap(find.text('Home'));
    await t.pumpAndSettle();
    expect(haptics, isEmpty);

    // Switch to Savings -> 1 selection click
    await t.tap(find.byIcon(Icons.grid_view_rounded));
    await t.pumpAndSettle();
    expect(haptics, [HapticKind.selection]);
  });
}
