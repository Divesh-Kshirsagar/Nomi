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

enum SoundKind { click }

class FeedbackPreferences {
  FeedbackPreferences({
    this.motionEnabled = true,
    this.hapticsEnabled = true,
    this.soundsEnabled = false,
  });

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

Future<void> _defaultSound(SoundKind kind) => switch (kind) {
  SoundKind.click => SystemSound.play(SystemSoundType.click),
};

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
       _onSound = onSound ?? _defaultSound,
       _clock = clock ?? DateTime.now;

  final FeedbackPreferences preferences;
  final HapticAdapter _onHaptic;
  final SoundAdapter _onSound;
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
        try {
          _onHaptic(haptic);
        } catch (_) {}
      }
    }

    if (preferences.soundsEnabled) {
      final sound = _soundFor(event);
      if (sound != null) {
        try {
          _onSound(sound);
        } catch (_) {}
      }
    }
  }

  HapticKind? _hapticFor(FeedbackEvent event) => switch (event) {
    FeedbackEvent.dockSelected ||
    FeedbackEvent.dayConfirmed => HapticKind.selection,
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
    FeedbackEvent.currencyCommitted ||
    FeedbackEvent.movementSaved ||
    FeedbackEvent.settlementComplete ||
    FeedbackEvent.dayConfirmed ||
    FeedbackEvent.challengeCompleted ||
    FeedbackEvent.billPaid ||
    FeedbackEvent.backupVerified => SoundKind.click,
    FeedbackEvent.dockSelected ||
    FeedbackEvent.partialRepayment ||
    FeedbackEvent.dayUndone ||
    FeedbackEvent.valueUpdated ||
    FeedbackEvent.validationError => null,
  };
}
