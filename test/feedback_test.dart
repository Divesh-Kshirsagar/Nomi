import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nomi/feedback.dart';
import 'package:nomi/ledger.dart';
import 'package:nomi/main.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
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
