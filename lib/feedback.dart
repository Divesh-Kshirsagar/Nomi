import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic feedback events emitted strictly after committed writes or
/// verified async actions. Never pass names, amounts, or ledger data.
enum FeedbackEvent {
  currencyCommitted,
  dockSelected,
  movementSaved,
  partialRepayment,
  settlementComplete,
  dayConfirmed,
  dayUndone,
  challengeCompleted,
  billPaid,
  valueUpdated,
  backupVerified,
  validationError,
}

enum HapticKind { selection, light, medium }

enum SoundKind { click, ping, undo, milestone, resolution }

class FeedbackPreferences {
  FeedbackPreferences({
    this.motionEnabled = true,
    this.hapticsEnabled = true,
    this.soundsEnabled = false,
  });

  bool hidden = false, widgetAmounts = false;
  bool motionEnabled;
  bool hapticsEnabled;
  bool soundsEnabled;
}

typedef HapticAdapter = Future<void> Function(HapticKind kind);
typedef SoundAdapter = Future<void> Function(SoundKind kind);

Future<void> _defaultHaptic(HapticKind kind) => switch (kind) {
  HapticKind.selection => HapticFeedback.selectionClick(),
  HapticKind.light => HapticFeedback.lightImpact(),
  HapticKind.medium => HapticFeedback.mediumImpact(),
};

Future<void> _safe(Future<void> Function() task) async {
  try {
    await task();
  } catch (_) {
    /* Optional device effects never affect a save. */
  }
}

class CuePlayer {
  AudioPlayer? _player;
  Future<void> play(SoundKind kind) async {
    if (!Platform.isAndroid && !Platform.isIOS) return;
    final context = AudioContextConfig(
      respectSilence: true,
      focus: Platform.isAndroid
          ? AudioContextConfigFocus.mixWithOthers
          : AudioContextConfigFocus.gain,
    ).build();
    final player = _player ??= AudioPlayer();
    await player.stop();
    if (player == _player)
      await player.play(AssetSource('${kind.name}.wav'), ctx: context);
  }

  void release() {
    final player = _player;
    _player = null;
    if (player != null) unawaited(_safe(player.dispose));
  }
}

/// Coordinates optional motion, haptics, and system sound cues.
/// Errors from platform adapters are swallowed so feedback can never fail a
/// committed ledger write.
class FeedbackController {
  FeedbackController({
    FeedbackPreferences? preferences,
    HapticAdapter? onHaptic,
    SoundAdapter? onSound,
    DateTime Function()? clock,
    this.debounce = const Duration(milliseconds: 150),
  }) : preferences = preferences ?? FeedbackPreferences(),
       _onHaptic = onHaptic ?? _defaultHaptic,
       _onSound = onSound,
       _clock = clock ?? DateTime.now;

  final FeedbackPreferences preferences;
  final HapticAdapter _onHaptic;
  final SoundAdapter? _onSound;
  final _player = CuePlayer();
  void silence() => _player.release();
  void preview() =>
      unawaited(_safe(() => (_onSound ?? _player.play)(SoundKind.ping)));
  final DateTime Function() _clock;
  final Duration debounce;

  final Map<FeedbackEvent, DateTime> _lastEmitted = {};

  Duration duration(BuildContext context, Duration base) {
    if (!preferences.motionEnabled || MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return base;
  }

  void emit(FeedbackEvent event) {
    final now = _clock();
    final prev = _lastEmitted[event];
    if (prev != null && now.difference(prev) < debounce) return;
    _lastEmitted[event] = now;

    if (preferences.hapticsEnabled) {
      final haptic = _hapticFor(event);
      if (haptic != null) {
        unawaited(_safe(() => _onHaptic(haptic)));
      }
    }

    if (preferences.soundsEnabled) {
      final sound = _soundFor(event);
      if (sound != null) {
        unawaited(_safe(() => (_onSound ?? _player.play)(sound)));
      }
    }
  }

  HapticKind? _hapticFor(FeedbackEvent event) => switch (event) {
    FeedbackEvent.dockSelected => HapticKind.selection,
    FeedbackEvent.dayConfirmed ||
    FeedbackEvent.currencyCommitted ||
    FeedbackEvent.movementSaved ||
    FeedbackEvent.partialRepayment ||
    FeedbackEvent.billPaid ||
    FeedbackEvent.valueUpdated ||
    FeedbackEvent.backupVerified ||
    FeedbackEvent.validationError => HapticKind.light,
    FeedbackEvent.settlementComplete ||
    FeedbackEvent.challengeCompleted => HapticKind.medium,
    FeedbackEvent.dayUndone => null,
  };

  SoundKind? _soundFor(FeedbackEvent event) => switch (event) {
    FeedbackEvent.dayUndone => SoundKind.undo,
    FeedbackEvent.challengeCompleted => SoundKind.milestone,
    FeedbackEvent.billPaid ||
    FeedbackEvent.settlementComplete => SoundKind.resolution,
    FeedbackEvent.currencyCommitted ||
    FeedbackEvent.movementSaved ||
    FeedbackEvent.partialRepayment ||
    FeedbackEvent.valueUpdated => SoundKind.click,
    FeedbackEvent.dayConfirmed ||
    FeedbackEvent.backupVerified => SoundKind.ping,
    _ => null,
  };
}
