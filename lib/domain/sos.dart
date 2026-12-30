import 'dart:math' as math;

const sosTotalMs = 180000;

enum SosPhase { breathe, focus, voice }

class SosPhaseInfo {
  const SosPhaseInfo(this.id, this.title, this.startMs, this.endMs);
  final SosPhase id;
  final String title;
  final int startMs;
  final int endMs;
}

const sosPhases = <SosPhaseInfo>[
  SosPhaseInfo(SosPhase.breathe, 'Breathe', 0, 60000),
  SosPhaseInfo(SosPhase.focus, 'Focus', 60000, 135000),
  SosPhaseInfo(SosPhase.voice, 'Listen', 135000, sosTotalMs),
];

SosPhase sosPhaseAt(int elapsedMs) {
  for (final p in sosPhases) {
    if (elapsedMs >= p.startMs && elapsedMs < p.endMs) return p.id;
  }
  return SosPhase.voice;
}

/// 0..1 progress inside one phase, for the segmented bar.
double phaseFraction(SosPhaseInfo phase, int elapsedMs) {
  if (elapsedMs <= phase.startMs) return 0;
  if (elapsedMs >= phase.endMs) return 1;
  return (elapsedMs - phase.startMs) / (phase.endMs - phase.startMs);
}

enum BreathStepKind { inhale, topUp, exhale, hold }

class BreathStep {
  const BreathStep(this.kind, this.label, this.durationMs, this.scale);
  final BreathStepKind kind;
  final String label;
  final int durationMs;
  final double scale; // circle size at the end of the step
}

/// Cyclic sighing: a full inhale, a short second "top-up" inhale, a long exhale.
const physiologicalSigh = <BreathStep>[
  BreathStep(BreathStepKind.inhale, 'Breathe in through your nose', 2000, 0.85),
  BreathStep(BreathStepKind.topUp, 'One more short sip of air', 1000, 1),
  BreathStep(BreathStepKind.exhale, 'Long, slow breath out', 6000, 0.45),
];

const boxBreathing = <BreathStep>[
  BreathStep(BreathStepKind.inhale, 'Breathe in… 4', 4000, 1),
  BreathStep(BreathStepKind.hold, 'Hold… 4', 4000, 1),
  BreathStep(BreathStepKind.exhale, 'Breathe out… 4', 4000, 0.45),
  BreathStep(BreathStepKind.hold, 'Hold… 4', 4000, 0.45),
];

const affirmations = <String>[
  'This wave is already passing. You are still here.',
  'A craving is a feeling, not an order.',
  'You have ridden waves before. This is one more.',
  'Every craving you ride makes the next one weaker.',
];

typedef RandomSource = double Function();

final _rng = math.Random();
double defaultRandom() => _rng.nextDouble();

String pickAffirmation([RandomSource random = defaultRandom]) =>
    affirmations[(random() * affirmations.length).floor().clamp(
      0,
      affirmations.length - 1,
    )];
