// lib/features/biomechanics/exercise_config.dart
//
// All tunable numbers for posture validation, repetition counting and form
// scoring live here, so they can be adjusted without touching the algorithms.

/// The AI-tracked exercises. All are bodyweight-only (elbow circles use a
/// chair to sit on; incline push-ups use any raised surface).
enum ExerciseType {
  squat,
  pushup,
  lunge,
  situp,
  mountainClimber,
  jumpingJack,
  gluteBridge,
  pikePushup,
  highKnees,
  legRaise,
  // Simple, demo-friendly additions.
  armRaise,
  lateralRaise,
  sideBend,
  sumoSquat,
  goodMorning,
  // Requested additions.
  elbowCircle,
  squatReach,
  inclinePushup,
  diamondPushup,
}

/// Maps a catalogue exercise name to a tracked exercise. Returns null for
/// anything else: no tracking is claimed for it.
ExerciseType? exerciseTypeFromName(String? name) {
  final n = (name ?? '').toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  // Specific variants first, then the generic movement.
  if (n.contains('diamond') && n.contains('push')) return ExerciseType.diamondPushup;
  if (n.contains('incline') && n.contains('push')) return ExerciseType.inclinePushup;
  if (n.contains('pike') && n.contains('push')) return ExerciseType.pikePushup;
  if (n.contains('pushup')) return ExerciseType.pushup;
  if (n.contains('squat') && (n.contains('reach') || n.contains('overhead'))) return ExerciseType.squatReach;
  if (n.contains('sumo') && n.contains('squat')) return ExerciseType.sumoSquat;
  if (n.contains('squat')) return ExerciseType.squat;
  if (n.contains('elbowcircle')) return ExerciseType.elbowCircle;
  if (n.contains('lateralraise') || n.contains('tpose')) return ExerciseType.lateralRaise;
  if (n.contains('armraise')) return ExerciseType.armRaise;
  if (n.contains('sidebend')) return ExerciseType.sideBend;
  if (n.contains('goodmorning') || n.contains('hiphinge')) return ExerciseType.goodMorning;
  if (n.contains('lunge')) return ExerciseType.lunge;
  if (n.contains('situp')) return ExerciseType.situp;
  if (n.contains('mountainclimber')) return ExerciseType.mountainClimber;
  if (n.contains('jumpingjack')) return ExerciseType.jumpingJack;
  if (n.contains('glutebridge') || n.contains('hipbridge')) return ExerciseType.gluteBridge;
  if (n.contains('highknee')) return ExerciseType.highKnees;
  if (n.contains('legraise')) return ExerciseType.legRaise;
  return null;
}

/// Angle thresholds for one repetition.
///
/// "Top" is the starting position and "bottom" the far end of the movement.
/// Normally the angle is high at the top and low at the bottom (squat knee,
/// push-up elbow). With [inverted] it is low at the start and high at the far
/// end (jumping-jack arm raise, glute-bridge hip extension); the same state
/// machine is used with every comparison flipped.
///
/// Separate enter/exit values give hysteresis so noise around a single
/// threshold can't flip the phase back and forth.
class RepAngleThresholds {
  /// Reaching this (or beyond, toward the start) completes the return.
  final double topEnter;

  /// Passing this (toward the far end) means the user has left the start.
  final double topExit;

  /// Reaching this (or beyond) means the far end / valid depth was reached.
  final double bottomEnter;

  /// Passing this (back toward the start) means the user is returning.
  final double bottomExit;

  /// Range-of-motion score: 100 at [romFull], 0 at [romNone].
  final double romFull;
  final double romNone;

  /// Returning: going back toward the far end by this much after a peak means
  /// the user reversed without finishing the rep.
  final double reversalMargin;

  final bool inverted;

  const RepAngleThresholds({
    required this.topEnter,
    required this.topExit,
    required this.bottomEnter,
    required this.bottomExit,
    required this.romFull,
    required this.romNone,
    this.reversalMargin = 20,
    this.inverted = false,
  });
}

/// Weights for combining technique and range of motion into a rep score.
class FormWeights {
  final double technique;
  final double rangeOfMotion;
  const FormWeights({this.technique = 0.6, this.rangeOfMotion = 0.4});
}

class ExerciseConfig {
  final ExerciseType type;
  final RepAngleThresholds rep;
  final FormWeights weights;

  /// Starting-posture score (0–100) required before counting starts.
  final double postureThreshold;

  /// How long the posture score must stay above the threshold.
  final int postureHoldMs;

  /// A phase change must be observed on this many consecutive reliable frames.
  final int confirmFrames;

  /// Reps faster than this are rejected as noise.
  final int minRepDurationMs;

  /// A rep not finished within this time is abandoned.
  final int maxRepDurationMs;

  /// Rep score at/above which a rep counts as "correct".
  final double correctRepThreshold;

  /// A technique check scoring below this produces a feedback message.
  final double issueThreshold;

  /// EMA factor for angle smoothing (higher = more responsive, less smooth).
  final double smoothingAlpha;

  /// Exercises with one state machine per limb: if two limbs finish within
  /// this window it is one rep. 0 = every limb repetition counts (alternating
  /// exercises such as mountain climbers and high knees).
  final int bilateralMergeMs;

  const ExerciseConfig({
    required this.type,
    required this.rep,
    this.weights = const FormWeights(),
    this.postureThreshold = 75,
    this.postureHoldMs = 1000,
    this.confirmFrames = 2,
    this.minRepDurationMs = 500,
    this.maxRepDurationMs = 12000,
    this.correctRepThreshold = 70,
    this.issueThreshold = 60,
    this.smoothingAlpha = 0.5,
    this.bilateralMergeMs = 0,
  });

  factory ExerciseConfig.forType(ExerciseType type) {
    switch (type) {
      case ExerciseType.squat:
        // Mean knee angle (hip–knee–ankle).
        return const ExerciseConfig(
          type: ExerciseType.squat,
          rep: RepAngleThresholds(topEnter: 160, topExit: 150, bottomEnter: 100, bottomExit: 110, romFull: 95, romNone: 140),
        );
      case ExerciseType.pushup:
        // Elbow angle. MediaPipe typically reports 100–115° at the bottom of a
        // real push-up, so the bottom threshold is 110°.
        return const ExerciseConfig(
          type: ExerciseType.pushup,
          rep: RepAngleThresholds(topEnter: 150, topExit: 140, bottomEnter: 110, bottomExit: 120, romFull: 90, romNone: 140),
        );
      case ExerciseType.lunge:
        // Front (more bent) knee angle.
        return const ExerciseConfig(
          type: ExerciseType.lunge,
          rep: RepAngleThresholds(topEnter: 155, topExit: 145, bottomEnter: 105, bottomExit: 115, romFull: 95, romNone: 135),
        );
      case ExerciseType.situp:
        // Hip angle (shoulder–hip–knee): ~135° lying with knees bent, ~60° sitting up.
        return const ExerciseConfig(
          type: ExerciseType.situp,
          rep: RepAngleThresholds(topEnter: 110, topExit: 100, bottomEnter: 75, bottomExit: 85, romFull: 60, romNone: 100),
          minRepDurationMs: 600,
        );
      case ExerciseType.mountainClimber:
        // Hip angle per leg: ~175° leg extended, ~90° knee driven in. One rep per knee drive.
        return const ExerciseConfig(
          type: ExerciseType.mountainClimber,
          rep: RepAngleThresholds(topEnter: 140, topExit: 130, bottomEnter: 105, bottomExit: 115, romFull: 85, romNone: 125),
          minRepDurationMs: 250,
        );
      case ExerciseType.jumpingJack:
        // Arm abduction (elbow–shoulder–hip), inverted: ~15° arms down, ~165° overhead.
        return const ExerciseConfig(
          type: ExerciseType.jumpingJack,
          rep: RepAngleThresholds(
              topEnter: 40, topExit: 50, bottomEnter: 140, bottomExit: 130, romFull: 160, romNone: 110, inverted: true),
          minRepDurationMs: 300,
        );
      case ExerciseType.gluteBridge:
        // Hip angle, inverted: ~135° lying, ~175° bridged (shoulder–hip–knee straight).
        return const ExerciseConfig(
          type: ExerciseType.gluteBridge,
          rep: RepAngleThresholds(
              topEnter: 145, topExit: 152, bottomEnter: 165, bottomExit: 160, romFull: 175, romNone: 150,
              reversalMargin: 12, inverted: true),
        );
      case ExerciseType.pikePushup:
        // Elbow angle in the inverted-V position.
        return const ExerciseConfig(
          type: ExerciseType.pikePushup,
          rep: RepAngleThresholds(topEnter: 150, topExit: 140, bottomEnter: 110, bottomExit: 120, romFull: 90, romNone: 140),
        );
      case ExerciseType.highKnees:
        // Hip angle per leg: ~175° standing, ~95° knee at hip height. One rep per knee.
        return const ExerciseConfig(
          type: ExerciseType.highKnees,
          rep: RepAngleThresholds(topEnter: 155, topExit: 145, bottomEnter: 115, bottomExit: 125, romFull: 95, romNone: 135),
          minRepDurationMs: 250,
        );
      case ExerciseType.armRaise:
        // Arm elevation (elbow–shoulder–hip), inverted: ~15° down → ~165° overhead.
        return const ExerciseConfig(
          type: ExerciseType.armRaise,
          rep: RepAngleThresholds(
              topEnter: 40, topExit: 50, bottomEnter: 145, bottomExit: 135, romFull: 160, romNone: 115, inverted: true),
        );
      case ExerciseType.lateralRaise:
        // Arm elevation, inverted: arms down → shoulder height (~90°).
        return const ExerciseConfig(
          type: ExerciseType.lateralRaise,
          rep: RepAngleThresholds(
              topEnter: 35, topExit: 45, bottomEnter: 78, bottomExit: 70, romFull: 88, romNone: 60,
              reversalMargin: 12, inverted: true),
        );
      case ExerciseType.sideBend:
        // Sideways torso tilt from vertical, inverted: upright → ~25° to either side.
        return const ExerciseConfig(
          type: ExerciseType.sideBend,
          rep: RepAngleThresholds(
              topEnter: 8, topExit: 12, bottomEnter: 20, bottomExit: 16, romFull: 28, romNone: 14,
              reversalMargin: 6, inverted: true),
          minRepDurationMs: 600,
        );
      case ExerciseType.sumoSquat:
        // Mean knee angle with a wide stance.
        return const ExerciseConfig(
          type: ExerciseType.sumoSquat,
          rep: RepAngleThresholds(topEnter: 160, topExit: 150, bottomEnter: 105, bottomExit: 115, romFull: 95, romNone: 140),
        );
      case ExerciseType.goodMorning:
        // Hip hinge: hip angle ~175° standing → ~100° hinged.
        return const ExerciseConfig(
          type: ExerciseType.goodMorning,
          rep: RepAngleThresholds(topEnter: 160, topExit: 150, bottomEnter: 120, bottomExit: 130, romFull: 100, romNone: 145),
          minRepDurationMs: 700,
        );
      case ExerciseType.elbowCircle:
        // Seated, fingertips on shoulders. Upper-arm elevation (image space),
        // inverted: each circle lifts the elbows from ~20° to ~90° and back.
        return const ExerciseConfig(
          type: ExerciseType.elbowCircle,
          rep: RepAngleThresholds(
              topEnter: 45, topExit: 55, bottomEnter: 80, bottomExit: 72, romFull: 95, romNone: 65,
              reversalMargin: 12, inverted: true),
          minRepDurationMs: 600,
        );
      case ExerciseType.squatReach:
        // Knee angle; the rep finishes only with the arms reaching overhead
        // (see SquatReachRules.finishRequirement).
        return const ExerciseConfig(
          type: ExerciseType.squatReach,
          rep: RepAngleThresholds(topEnter: 160, topExit: 150, bottomEnter: 105, bottomExit: 115, romFull: 95, romNone: 140),
        );
      case ExerciseType.inclinePushup:
        // Elbow angle; hands on a raised surface.
        return const ExerciseConfig(
          type: ExerciseType.inclinePushup,
          rep: RepAngleThresholds(topEnter: 150, topExit: 140, bottomEnter: 110, bottomExit: 120, romFull: 90, romNone: 140),
        );
      case ExerciseType.diamondPushup:
        // Elbow angle; hands together under the chest limits depth a little.
        return const ExerciseConfig(
          type: ExerciseType.diamondPushup,
          rep: RepAngleThresholds(topEnter: 150, topExit: 140, bottomEnter: 115, bottomExit: 125, romFull: 95, romNone: 140),
        );
      case ExerciseType.legRaise:
        // Hip angle: ~175° lying flat, ~90° legs vertical.
        return const ExerciseConfig(
          type: ExerciseType.legRaise,
          rep: RepAngleThresholds(topEnter: 155, topExit: 145, bottomEnter: 110, bottomExit: 120, romFull: 95, romNone: 135),
          minRepDurationMs: 600,
        );
    }
  }
}
