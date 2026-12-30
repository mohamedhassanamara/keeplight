import 'package:flutter/services.dart';

import '../domain/sos.dart';

/// One place for every vibration, so a future "disable haptics" setting is one `if`.
abstract final class Haptics {
  static void _safe(Future<void> Function() fn) {
    // Haptics can be unavailable (emulator, iOS Low Power Mode). Never crash for it.
    fn().catchError((Object _) {});
  }

  static void breathStep(BreathStepKind kind) {
    switch (kind) {
      case BreathStepKind.inhale:
        _safe(HapticFeedback.lightImpact);
      case BreathStepKind.topUp:
        _safe(HapticFeedback.mediumImpact);
      case BreathStepKind.exhale:
        _safe(HapticFeedback.lightImpact);
      case BreathStepKind.hold:
        _safe(HapticFeedback.selectionClick);
    }
  }

  static void phaseChanged() => _safe(HapticFeedback.mediumImpact);

  static void anchorReleased() => _safe(HapticFeedback.heavyImpact);

  static void tap() => _safe(HapticFeedback.selectionClick);

  static void sessionComplete() => _safe(HapticFeedback.mediumImpact);
}
