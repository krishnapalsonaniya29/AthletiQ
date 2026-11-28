// lib/features/biomechanics/exercise_rules.dart
//
// Exercise-specific biomechanical rules for the ten supported (bodyweight)
// exercises.
//
// Each rule set answers four questions for a frame:
//   1. visibilityIssue  – can this exercise be assessed from this view at all?
//   2. signals          – which joint angles drive the repetition FSM?
//   3. startPosture     – how closely does the body match the starting position?
//   4. technique        – how well is technique maintained during the movement?
//
// Scores are 0–100 per check, built with BiomechanicsEngine.ramp(): 100 at the
// "good" value, 0 at the "bad" value, linear in between. Checks whose
// landmarks are not reliably visible return a null score and are left out of
// the weighted mean, so the user is never penalised for what the camera
// cannot see.

import '../pose_detection/models/pose_landmark.dart';
import 'biomechanics_engine.dart';
import 'exercise_config.dart';
import 'rep_state_machine.dart';
import 'target_pose.dart';

typedef B = BiomechanicsEngine;

/// One scored aspect of posture or technique.
class Check {
  final String label;
  final double? score; // null = could not be assessed this frame
  final double weight;
  final String message; // shown when the score is below the issue threshold
  final List<int> joints; // highlighted red when failing

  const Check(this.label, this.score, this.weight, this.message, [this.joints = const []]);
}

/// A finishing movement checked right after the rep FSM completes.
class FinishRequirement {
  final String key;
  final double threshold;
  final bool atLeast;
  final int windowMs;
  final String prompt; // shown while waiting for the movement
  final String missedMessage; // recorded when it does not happen in time

  const FinishRequirement({
    required this.key,
    required this.threshold,
    this.atLeast = true,
    this.windowMs = 1500,
    required this.prompt,
    required this.missedMessage,
  });

  bool isMet(Map<String, double> a) {
    final v = a[key];
    if (v == null) return false;
    return atLeast ? v >= threshold : v <= threshold;
  }
}

class PostureAssessment {
  final double score;
  final List<Check> checks;
  const PostureAssessment(this.score, this.checks);

  Check? get weakest {
    Check? w;
    for (final c in checks) {
      if (c.score == null) continue;
      if (w == null || c.score! < w.score!) w = c;
    }
    return w;
  }
}

abstract class ExerciseRules {
  const ExerciseRules(this.type);

  final ExerciseType type;

  factory ExerciseRules.forType(ExerciseType t) => switch (t) {
        ExerciseType.squat => const SquatRules(),
        ExerciseType.pushup => const PushupRules(),
        ExerciseType.lunge => const LungeRules(),
        ExerciseType.situp => const SitupRules(),
        ExerciseType.mountainClimber => const MountainClimberRules(),
        ExerciseType.jumpingJack => const JumpingJackRules(),
        ExerciseType.gluteBridge => const GluteBridgeRules(),
        ExerciseType.pikePushup => const PikePushupRules(),
        ExerciseType.highKnees => const HighKneesRules(),
        ExerciseType.legRaise => const LegRaiseRules(),
        ExerciseType.armRaise => const ArmRaiseRules(),
        ExerciseType.lateralRaise => const LateralRaiseRules(),
        ExerciseType.sideBend => const SideBendRules(),
        ExerciseType.sumoSquat => const SumoSquatRules(),
        ExerciseType.goodMorning => const GoodMorningRules(),
        ExerciseType.elbowCircle => const ElbowCircleRules(),
        ExerciseType.squatReach => const SquatReachRules(),
        ExerciseType.inclinePushup => const InclinePushupRules(),
        ExerciseType.diamondPushup => const DiamondPushupRules(),
      };

  /// Optional movement that must follow the rep's return to the start before
  /// the rep is finalised (e.g. reaching overhead after a squat).
  FinishRequirement? get finishRequirement => null;

  /// Reference stick-figure poses (ghost overlay + animated demo).
  ExercisePoses get poses => posesFor(type);

  /// Labels for RepPhase.top / descending / bottom / ascending.
  List<String> get phaseLabels;

  /// Shown while the starting posture is being validated.
  String get startInstruction;

  /// Where to put the phone for this exercise.
  String get setupTip;

  /// Name of the angle that drives rep counting (shown live in the HUD).
  String get signalLabel;

  /// Null when everything needed is visible; otherwise a user instruction.
  String? visibilityIssue(PoseFrame f);

  /// Raw (unsmoothed) joint angles/metrics for this frame. Null = unreliable.
  Map<String, double?> measure(PoseFrame f);

  /// Signals that drive repetition FSMs, keyed by FSM id. Most exercises have
  /// one ('main'); alternating exercises track each limb separately.
  Map<String, double?> repSignals(Map<String, double> a);

  PostureAssessment startPosture(PoseFrame f, Map<String, double> a);

  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase);

  String phaseHint(RepPhase p);

  String eventMessage(RepEventType e);

  // ─── shared helpers ──────────────────────────────────────────────────────

  static const leftLeg = [L.LEFT_HIP, L.LEFT_KNEE, L.LEFT_ANKLE];
  static const rightLeg = [L.RIGHT_HIP, L.RIGHT_KNEE, L.RIGHT_ANKLE];

  /// Common "is the body in frame" logic producing user-facing guidance.
  static String? bodyInFrameIssue(PoseFrame f, List<int> required, {String fallback = 'Full body not visible'}) {
    final miss = B.missing(f, required);
    if (miss.isEmpty) return null;
    const lower = {
      L.LEFT_KNEE, L.RIGHT_KNEE, L.LEFT_ANKLE, L.RIGHT_ANKLE,
      L.LEFT_HEEL, L.RIGHT_HEEL, L.LEFT_FOOT_INDEX, L.RIGHT_FOOT_INDEX,
    };
    final lm = f.landmarks;
    if (miss.any((i) => lower.contains(i)) ||
        miss.any((i) => lm[i].y > 0.98 || lm[i].y < 0.02)) {
      return 'Move backward to show your full body';
    }
    if (miss.any((i) => lm[i].x < 0.02 || lm[i].x > 0.98)) {
      return 'Move to the centre of the frame';
    }
    return fallback;
  }

  static double? mean(Iterable<double?> v) {
    final xs = v.whereType<double>().toList();
    if (xs.isEmpty) return null;
    return xs.reduce((a, b) => a + b) / xs.length;
  }

  static double? minOf(Iterable<double?> v) {
    final xs = v.whereType<double>().toList();
    if (xs.isEmpty) return null;
    return xs.reduce((a, b) => a < b ? a : b);
  }

  static double? maxOf(Iterable<double?> v) {
    final xs = v.whereType<double>().toList();
    if (xs.isEmpty) return null;
    return xs.reduce((a, b) => a > b ? a : b);
  }

  static double? r(double? v, double good, double bad) => v == null ? null : B.ramp(v, good: good, bad: bad);

  static double? band(double? v, double lo, double hi, double tol) => v == null ? null : B.band(v, lo, hi, tol);

  /// True if the left side is better observed than the right for [left]/[right].
  static bool pickLeft(PoseFrame f, List<int> left, List<int> right) =>
      B.meanVisibility(f, left) >= B.meanVisibility(f, right);

  /// Visibility check for exercises filmed side-on (lying / plank positions):
  /// the better-visible side must be fully observed and the camera must not be
  /// in front of the person.
  static String? sideViewIssue(PoseFrame f, List<int> left, List<int> right) {
    final side = pickLeft(f, left, right) ? left : right;
    if (!B.reliable(f, side)) return bodyInFrameIssue(f, side);
    if (isFrontalView(f)) return 'Adjust your camera position — place it to your side';
    return null;
  }

  /// Ankle width / shoulder width (front view only).
  static double? stanceRatio(PoseFrame f) {
    final ankles = B.horizontalDistance(f, L.LEFT_ANKLE, L.RIGHT_ANKLE);
    final shoulders = B.horizontalDistance(f, L.LEFT_SHOULDER, L.RIGHT_SHOULDER);
    if (ankles == null || shoulders == null || shoulders < 0.1 || !isFrontalView(f)) return null;
    return ankles / shoulders;
  }

  static const sideLandscapeTip = 'Phone in LANDSCAPE on the floor, 1.5–2 m to your side, head to feet in view';
  static const frontPortraitTip = 'Phone upright at waist height, 2–3 m in front of you, whole body in view';
  static const sidePortraitTip = 'Phone upright at waist height, 2–3 m to your side, whole body in view';
  static const seatedTip = 'Sit on a chair facing the camera, phone at chest height ~1.5 m away, head to hips in view';

  /// True when the camera sees the person roughly from the front: the
  /// shoulders are clearly separated horizontally relative to torso length.
  static bool isFrontalView(PoseFrame f) {
    if (!B.reliable(f, const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP])) return false;
    final shW = (B.image(f, L.LEFT_SHOULDER).x - B.image(f, L.RIGHT_SHOULDER).x).abs();
    final torso = (B.midpoint(B.image(f, L.LEFT_SHOULDER), B.image(f, L.RIGHT_SHOULDER)) -
            B.midpoint(B.image(f, L.LEFT_HIP), B.image(f, L.RIGHT_HIP)))
        .length;
    return torso > 1e-6 && shW / torso > 0.45;
  }
}

// ═══════════════════════════════════════════════════════════════════════════
// SQUAT – driven by the mean knee angle.
// ═══════════════════════════════════════════════════════════════════════════
class SquatRules extends ExerciseRules {
  const SquatRules() : super(ExerciseType.squat);

  @override
  List<String> get phaseLabels => const ['Standing', 'Descending', 'Bottom Position', 'Ascending'];

  @override
  String get startInstruction => 'Stand straight, feet shoulder-width apart';

  @override
  String get setupTip => ExerciseRules.frontPortraitTip;

  @override
  String get signalLabel => 'Knee';

  @override
  String? visibilityIssue(PoseFrame f) {
    final left = [L.LEFT_SHOULDER, ...ExerciseRules.leftLeg];
    final right = [L.RIGHT_SHOULDER, ...ExerciseRules.rightLeg];
    if (B.reliable(f, left) || B.reliable(f, right)) return null;
    return ExerciseRules.bodyInFrameIssue(f, [...left, ...right]);
  }

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftKnee': B.kneeAngle(f, left: true),
        'rightKnee': B.kneeAngle(f, left: false),
        'leftHip': B.hipAngle(f, left: true),
        'rightHip': B.hipAngle(f, left: false),
        'torsoLean': B.torsoLean(f),
        // Knee width relative to ankle width (front view): < 1 means knees cave in.
        'kneeAnkleRatio': _kneeAnkleRatio(f),
        'stanceRatio': ExerciseRules.stanceRatio(f),
      };

  static double? _kneeAnkleRatio(PoseFrame f) {
    final knees = B.horizontalDistance(f, L.LEFT_KNEE, L.RIGHT_KNEE);
    final ankles = B.horizontalDistance(f, L.LEFT_ANKLE, L.RIGHT_ANKLE);
    if (knees == null || ankles == null || ankles < 0.08 || !ExerciseRules.isFrontalView(f)) return null;
    return knees / ankles;
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftKnee'], a['rightKnee']])};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final stance = a['stanceRatio'];
    final checks = [
      Check('Knees extended', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 165, 130), 0.35,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Hips extended', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 160, 130), 0.25,
          'Stand tall — hips forward', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 40), 0.2, 'Keep your chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check(
          'Stance width',
          stance == null ? null : (stance < 0.8 ? B.ramp(stance, good: 0.8, bad: 0.4) : B.ramp(stance, good: 1.8, bad: 2.6)),
          0.2,
          'Place your feet shoulder-width apart',
          const [L.LEFT_ANKLE, L.RIGHT_ANKLE]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final knee = ExerciseRules.mean([a['leftKnee'], a['rightKnee']]);
    final moving = knee != null && knee < 150;
    final kl = a['leftKnee'], kr = a['rightKnee'];
    return [
      // Valgus is only meaningful once the knees bend.
      Check('Knee alignment', moving ? ExerciseRules.r(a['kneeAnkleRatio'], 0.9, 0.65) : null, 0.4,
          'Your knees are moving inward', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Back alignment', ExerciseRules.r(a['torsoLean'], 35, 60), 0.35, 'Maintain your back alignment — chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Symmetry', (kl != null && kr != null) ? B.ramp((kl - kr).abs(), good: 10, bad: 30) : null, 0.25,
          'Distribute weight evenly on both legs', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Squat down',
        RepPhase.descending => 'Lower your hips',
        RepPhase.bottom => 'Good depth — drive up',
        RepPhase.ascending => 'Return to the standing position',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Improve squat depth',
        RepEventType.incompleteReturn => 'Stand up fully between reps',
        RepEventType.timedOut => 'Return to the standing position',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// PUSH-UP – side view, driven by the elbow angle of the better-visible side.
// ═══════════════════════════════════════════════════════════════════════════
class PushupRules extends ExerciseRules {
  const PushupRules() : super(ExerciseType.pushup);

  // Needed to validate the plank (body line): shoulder, elbow, wrist, hip, ankle.
  static const _left = [L.LEFT_SHOULDER, L.LEFT_ELBOW, L.LEFT_WRIST, L.LEFT_HIP, L.LEFT_ANKLE];
  static const _right = [L.RIGHT_SHOULDER, L.RIGHT_ELBOW, L.RIGHT_WRIST, L.RIGHT_HIP, L.RIGHT_ANKLE];
  static const _leftArm = [L.LEFT_SHOULDER, L.LEFT_ELBOW, L.LEFT_WRIST];
  static const _rightArm = [L.RIGHT_SHOULDER, L.RIGHT_ELBOW, L.RIGHT_WRIST];

  static bool _useLeft(PoseFrame f) => B.meanVisibility(f, _left) >= B.meanVisibility(f, _right);

  @override
  List<String> get phaseLabels => const ['Plank Position', 'Descending', 'Bottom Position', 'Ascending'];

  @override
  String get startInstruction => 'Side-on to the camera, hold a high plank';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Elbow';

  @override
  String? visibilityIssue(PoseFrame f) {
    final side = _useLeft(f) ? _left : _right;
    if (!B.reliable(f, side)) return ExerciseRules.bodyInFrameIssue(f, side);
    if (ExerciseRules.isFrontalView(f) &&
        (B.segmentTiltFromHorizontal(f, side[0], side[4]) ?? 90) > 50) {
      return 'Adjust your camera position — place it to your side';
    }
    return null;
  }

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = _useLeft(f);
    final s = left ? _left : _right;
    // Rep signal: elbow of the better-visible arm that is reliable this frame.
    // Only the arm is required, so counting continues even when the knees or
    // feet drop out of view near the floor.
    final leftArmVis = B.meanVisibility(f, _leftArm);
    final rightArmVis = B.meanVisibility(f, _rightArm);
    final le = B.elbowAngle(f, left: true);
    final re = B.elbowAngle(f, left: false);
    final elbow = (leftArmVis >= rightArmVis ? (le ?? re) : (re ?? le));
    return {
      'leftElbow': le,
      'rightElbow': re,
      'elbow': elbow,
      'bodyLine': B.bodyLineAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
      // Positive = hips below the shoulder–ankle line (sagging).
      'hipOffset': B.offsetFromLine(f, s[0], s[3], s[4]),
      'bodyTilt': B.segmentTiltFromHorizontal(f, s[0], s[4]),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['elbow']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms extended', ExerciseRules.r(a['elbow'], 150, 115), 0.35, 'Straighten your arms',
          const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Straight body', ExerciseRules.r(a['bodyLine'], 160, 130), 0.4, 'Keep your body in a straight line',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
      // A normal high plank is ~20–30° from horizontal (hands under shoulders,
      // feet on the floor), so 35° still scores 100.
      Check('Plank position', ExerciseRules.r(a['bodyTilt'], 35, 65), 0.25, 'Get down into a plank position',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final sag = (a['hipOffset'] ?? 0) > 0;
    return [
      Check('Body alignment', ExerciseRules.r(a['bodyLine'], 160, 140), 0.6,
          sag ? 'Avoid dropping your hips' : 'Lower your hips — keep your body straight',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Legs straight', ExerciseRules.r(a['knee'], 160, 135), 0.4, 'Keep your knees straight',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Lower your chest',
        RepPhase.descending => 'Keep lowering',
        RepPhase.bottom => 'Push up!',
        RepPhase.ascending => 'Extend your arms fully',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Complete the movement — bend your elbows more',
        RepEventType.incompleteReturn => 'Extend your arms fully at the top',
        RepEventType.timedOut => 'Return to the plank position',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// LUNGE – driven by the front (more bent) knee.
// ═══════════════════════════════════════════════════════════════════════════
class LungeRules extends ExerciseRules {
  const LungeRules() : super(ExerciseType.lunge);

  static const _legs = [...ExerciseRules.leftLeg, ...ExerciseRules.rightLeg];

  @override
  List<String> get phaseLabels => const ['Standing', 'Descending', 'Bottom Position', 'Returning'];

  @override
  String get startInstruction => 'Stand tall with feet hip-width apart';

  @override
  String get setupTip => ExerciseRules.frontPortraitTip;

  @override
  String get signalLabel => 'Front knee';

  @override
  String? visibilityIssue(PoseFrame f) {
    if (B.reliable(f, _legs) && (B.reliable(f, const [L.LEFT_SHOULDER]) || B.reliable(f, const [L.RIGHT_SHOULDER]))) {
      return null;
    }
    return ExerciseRules.bodyInFrameIssue(f, [..._legs, L.LEFT_SHOULDER]);
  }

  @override
  Map<String, double?> measure(PoseFrame f) {
    final kl = B.kneeAngle(f, left: true);
    final kr = B.kneeAngle(f, left: false);
    final frontLeft = kl != null && kr != null ? kl <= kr : kl != null;
    return {
      'leftKnee': kl,
      'rightKnee': kr,
      'leftHip': B.hipAngle(f, left: true),
      'rightHip': B.hipAngle(f, left: false),
      'torsoLean': B.torsoLean(f),
      'frontKneeOverAnkle': _kneeOverAnkle(f, frontLeft),
      'shoulderTilt': ExerciseRules.isFrontalView(f)
          ? B.segmentTiltFromHorizontal(f, L.LEFT_SHOULDER, L.RIGHT_SHOULDER)
          : null,
    };
  }

  /// Horizontal knee–ankle offset as a fraction of shin length (image space).
  static double? _kneeOverAnkle(PoseFrame f, bool left) {
    final k = left ? L.LEFT_KNEE : L.RIGHT_KNEE;
    final an = left ? L.LEFT_ANKLE : L.RIGHT_ANKLE;
    if (!B.reliable(f, [k, an])) return null;
    final vk = B.image(f, k), va = B.image(f, an);
    final shin = (vk - va).length;
    if (shin < 1e-6) return null;
    return (vk.x - va.x).abs() / shin;
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.minOf([a['leftKnee'], a['rightKnee']])};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Legs extended', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 165, 135), 0.5,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Hips extended', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 160, 135), 0.25,
          'Stand tall — hips forward', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 35), 0.25, 'Keep your torso upright',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final front = ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]);
    final moving = front != null && front < 145;
    return [
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 35), 0.35, 'Keep your torso upright',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Knee alignment', moving ? ExerciseRules.r(a['frontKneeOverAnkle'], 0.35, 0.6) : null, 0.4,
          'Maintain knee alignment — knee over ankle', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Balance', ExerciseRules.r(a['shoulderTilt'], 6, 18), 0.25, 'Keep your shoulders level for balance',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Step forward and lower into a lunge',
        RepPhase.descending => 'Lower your back knee',
        RepPhase.bottom => 'Good — push back up',
        RepPhase.ascending => 'Return to standing',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Improve lunge depth',
        RepEventType.incompleteReturn => 'Return to standing between reps',
        RepEventType.timedOut => 'Return to standing',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// Side-lists used by the lying / plank exercises.
const _leftTrunkLeg = [L.LEFT_SHOULDER, L.LEFT_HIP, L.LEFT_KNEE, L.LEFT_ANKLE];
const _rightTrunkLeg = [L.RIGHT_SHOULDER, L.RIGHT_HIP, L.RIGHT_KNEE, L.RIGHT_ANKLE];
const _leftPlank = [L.LEFT_SHOULDER, L.LEFT_ELBOW, L.LEFT_WRIST, L.LEFT_HIP, L.LEFT_ANKLE];
const _rightPlank = [L.RIGHT_SHOULDER, L.RIGHT_ELBOW, L.RIGHT_WRIST, L.RIGHT_HIP, L.RIGHT_ANKLE];

/// Elbow angle of whichever arm is better observed (and reliable).
double? _bestElbow(PoseFrame f) {
  const la = [L.LEFT_SHOULDER, L.LEFT_ELBOW, L.LEFT_WRIST];
  const ra = [L.RIGHT_SHOULDER, L.RIGHT_ELBOW, L.RIGHT_WRIST];
  final le = B.elbowAngle(f, left: true);
  final re = B.elbowAngle(f, left: false);
  return B.meanVisibility(f, la) >= B.meanVisibility(f, ra) ? (le ?? re) : (re ?? le);
}

// ═══════════════════════════════════════════════════════════════════════════
// CROSS-ARMED SIT-UP – side view, driven by the hip angle (shoulder–hip–knee).
// ═══════════════════════════════════════════════════════════════════════════
class SitupRules extends ExerciseRules {
  const SitupRules() : super(ExerciseType.situp);

  @override
  List<String> get phaseLabels => const ['Lying Down', 'Sitting Up', 'Top Position', 'Lowering'];

  @override
  String get startInstruction => 'Lie on your back, knees bent, arms crossed on your chest';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftTrunkLeg, _rightTrunkLeg);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftTrunkLeg, _rightTrunkLeg);
    return {
      'hip': B.hipAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
      'torsoLean': B.torsoLean(f),
      'armsCrossed': _armsCrossed(f),
    };
  }

  /// Mean wrist-to-opposite-shoulder distance / torso length. ~0.3 when the
  /// arms are crossed on the chest, > 1 when they are by the sides.
  static double? _armsCrossed(PoseFrame f) {
    final torso = B.distance(f, L.LEFT_SHOULDER, L.LEFT_HIP) ?? B.distance(f, L.RIGHT_SHOULDER, L.RIGHT_HIP);
    if (torso == null || torso < 1e-3) return null;
    final d = ExerciseRules.mean([
      B.distance(f, L.LEFT_WRIST, L.RIGHT_SHOULDER),
      B.distance(f, L.RIGHT_WRIST, L.LEFT_SHOULDER),
    ]);
    return d == null ? null : d / torso;
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['hip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Lying on your back', ExerciseRules.r(a['torsoLean'], 65, 40), 0.4, 'Lie back flat on the floor',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Knees bent', ExerciseRules.band(a['knee'], 55, 115, 30), 0.35, 'Bend your knees, feet flat on the floor',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Arms crossed', ExerciseRules.r(a['armsCrossed'], 0.6, 1.1), 0.25, 'Cross your arms on your chest',
          const [L.LEFT_WRIST, L.RIGHT_WRIST]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Arms crossed', ExerciseRules.r(a['armsCrossed'], 0.6, 1.1), 0.5,
            "Keep your arms crossed — don't pull with your arms", const [L.LEFT_WRIST, L.RIGHT_WRIST]),
        Check('Knees bent', ExerciseRules.band(a['knee'], 50, 120, 30), 0.5, 'Keep your knees bent and feet down',
            const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Curl your torso up',
        RepPhase.descending => 'Keep rising toward your knees',
        RepPhase.bottom => 'Good — now lower with control',
        RepPhase.ascending => 'Lower your back down slowly',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Sit up higher — chest toward your knees',
        RepEventType.incompleteReturn => 'Lower your back fully to the floor',
        RepEventType.timedOut => 'Return to the lying position',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// MOUNTAIN CLIMBER – side view plank; each knee drive (hip angle per leg) = 1 rep.
// ═══════════════════════════════════════════════════════════════════════════
class MountainClimberRules extends ExerciseRules {
  const MountainClimberRules() : super(ExerciseType.mountainClimber);

  @override
  List<String> get phaseLabels => const ['Plank Position', 'Driving Knee', 'Knee In', 'Extending Leg'];

  @override
  String get startInstruction => 'Side-on to the camera, hold a high plank';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftPlank, _rightPlank);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftPlank, _rightPlank);
    final s = left ? _leftPlank : _rightPlank;
    return {
      'leftHip': B.hipAngle(f, left: true),
      'rightHip': B.hipAngle(f, left: false),
      'elbow': _bestElbow(f),
      'bodyTilt': B.segmentTiltFromHorizontal(f, s[0], s[4]),
      'trunkTilt': B.segmentTiltFromHorizontal(f, s[0], s[3]),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'left': a['leftHip'], 'right': a['rightHip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms extended', ExerciseRules.r(a['elbow'], 150, 115), 0.35, 'Straighten your arms',
          const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Legs back', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 155, 125), 0.35,
          'Extend both legs back into a plank', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Plank position', ExerciseRules.r(a['bodyTilt'], 35, 65), 0.3, 'Get down into a plank position',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Hips level', ExerciseRules.r(a['trunkTilt'], 25, 45), 0.6, "Keep your hips down — don't pike",
            const [L.LEFT_HIP, L.RIGHT_HIP]),
        Check('Arms straight', ExerciseRules.r(a['elbow'], 150, 120), 0.4, 'Keep your arms straight',
            const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Drive a knee toward your chest',
        RepPhase.descending => 'Bring the knee in',
        RepPhase.bottom => 'Now switch legs',
        RepPhase.ascending => 'Extend the leg back',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Drive your knee closer to your chest',
        RepEventType.incompleteReturn => 'Extend each leg fully back',
        RepEventType.timedOut => 'Return to the plank position',
        RepEventType.tooFast => 'Keep a controlled rhythm',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// JUMPING JACK – front view; arm abduction (inverted: low → high → low).
// ═══════════════════════════════════════════════════════════════════════════
class JumpingJackRules extends ExerciseRules {
  const JumpingJackRules() : super(ExerciseType.jumpingJack);

  static const _required = [
    L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_ELBOW, L.RIGHT_ELBOW,
    L.LEFT_HIP, L.RIGHT_HIP, L.LEFT_ANKLE, L.RIGHT_ANKLE,
  ];

  @override
  List<String> get phaseLabels => const ['Arms Down', 'Arms Rising', 'Arms Overhead', 'Arms Lowering'];

  @override
  String get startInstruction => 'Stand tall, feet together, arms by your sides';

  @override
  String get setupTip => ExerciseRules.frontPortraitTip;

  @override
  String get signalLabel => 'Arm';

  @override
  String? visibilityIssue(PoseFrame f) {
    if (!B.reliable(f, _required)) return ExerciseRules.bodyInFrameIssue(f, _required);
    if (!ExerciseRules.isFrontalView(f)) return 'Adjust your camera position — face the camera';
    return null;
  }

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftShoulder': B.shoulderAngle(f, left: true),
        'rightShoulder': B.shoulderAngle(f, left: false),
        'leftElbow': B.elbowAngle(f, left: true),
        'rightElbow': B.elbowAngle(f, left: false),
        'leftKnee': B.kneeAngle(f, left: true),
        'rightKnee': B.kneeAngle(f, left: false),
        'stanceRatio': ExerciseRules.stanceRatio(f),
      };

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftShoulder'], a['rightShoulder']])};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms by your sides', ExerciseRules.r(ExerciseRules.maxOf([a['leftShoulder'], a['rightShoulder']]), 30, 60),
          0.4, 'Lower your arms to your sides', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Standing straight', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 165, 135), 0.3,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Feet together', ExerciseRules.r(a['stanceRatio'], 1.3, 2.2), 0.3, 'Bring your feet together',
          const [L.LEFT_ANKLE, L.RIGHT_ANKLE]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final arms = ExerciseRules.mean([a['leftShoulder'], a['rightShoulder']]);
    final overhead = arms != null && arms > 110;
    return [
      Check('Arms straight', ExerciseRules.r(ExerciseRules.minOf([a['leftElbow'], a['rightElbow']]), 150, 110), 0.4,
          'Keep your arms straight', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      // Only meaningful at the top of the jack.
      Check('Feet apart', overhead ? ExerciseRules.r(a['stanceRatio'], 1.5, 0.9) : null, 0.6,
          'Jump your feet wider', const [L.LEFT_ANKLE, L.RIGHT_ANKLE]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Jump out and raise your arms',
        RepPhase.descending => 'Arms all the way up',
        RepPhase.bottom => 'Now jump back in',
        RepPhase.ascending => 'Bring your arms down to your sides',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Raise your arms fully overhead',
        RepEventType.incompleteReturn => 'Bring your arms all the way down',
        RepEventType.timedOut => 'Return to the starting position',
        RepEventType.tooFast => 'Keep a steady rhythm',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// GLUTE BRIDGE – side view; hip extension (inverted: ~135° → ~175° → ~135°).
// ═══════════════════════════════════════════════════════════════════════════
class GluteBridgeRules extends ExerciseRules {
  const GluteBridgeRules() : super(ExerciseType.gluteBridge);

  @override
  List<String> get phaseLabels => const ['Hips Down', 'Lifting', 'Bridge Position', 'Lowering'];

  @override
  String get startInstruction => 'Lie on your back, knees bent, feet flat';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftTrunkLeg, _rightTrunkLeg);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftTrunkLeg, _rightTrunkLeg);
    return {
      'hip': B.hipAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
      'torsoLean': B.torsoLean(f),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['hip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Lying on your back', ExerciseRules.r(a['torsoLean'], 60, 35), 0.4, 'Lie back on the floor',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Knees bent', ExerciseRules.band(a['knee'], 60, 110, 30), 0.35, 'Bend your knees, feet flat on the floor',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Hips down', ExerciseRules.r(a['hip'], 140, 165), 0.25, 'Lower your hips to the floor',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Knees at ~90°', ExerciseRules.band(a['knee'], 65, 115, 25), 1.0,
            'Keep your feet flat and knees bent about 90°', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Drive your hips up',
        RepPhase.descending => 'Squeeze your glutes — keep lifting',
        RepPhase.bottom => 'Hold — then lower slowly',
        RepPhase.ascending => 'Lower your hips to the floor',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Lift your hips higher — straight line knees to shoulders',
        RepEventType.incompleteReturn => 'Lower your hips fully between reps',
        RepEventType.timedOut => 'Lower your hips to the floor',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// PIKE PUSH-UP – side view, inverted V; elbow angle.
// ═══════════════════════════════════════════════════════════════════════════
class PikePushupRules extends ExerciseRules {
  const PikePushupRules() : super(ExerciseType.pikePushup);

  @override
  List<String> get phaseLabels => const ['Pike Position', 'Lowering', 'Bottom Position', 'Pressing Up'];

  @override
  String get startInstruction => 'Side-on to the camera, hips high in an inverted V';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Elbow';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftPlank, _rightPlank);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftPlank, _rightPlank);
    return {
      'elbow': _bestElbow(f),
      'hip': B.hipAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['elbow']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms extended', ExerciseRules.r(a['elbow'], 150, 115), 0.35, 'Straighten your arms',
          const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Hips high', ExerciseRules.r(a['hip'], 105, 140), 0.4, 'Lift your hips into an inverted V',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Legs straight', ExerciseRules.r(a['knee'], 155, 125), 0.25, 'Straighten your legs',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Hips high', ExerciseRules.r(a['hip'], 110, 145), 0.6, 'Keep your hips high',
            const [L.LEFT_HIP, L.RIGHT_HIP]),
        Check('Legs straight', ExerciseRules.r(a['knee'], 155, 125), 0.4, 'Keep your legs straight',
            const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Lower your head toward the floor',
        RepPhase.descending => 'Keep lowering',
        RepPhase.bottom => 'Press back up!',
        RepPhase.ascending => 'Straighten your arms',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Lower your head closer to the floor',
        RepEventType.incompleteReturn => 'Press until your arms are straight',
        RepEventType.timedOut => 'Return to the pike position',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// HIGH KNEES – front view; each knee raise (hip angle per leg) = 1 rep.
// ═══════════════════════════════════════════════════════════════════════════
class HighKneesRules extends ExerciseRules {
  const HighKneesRules() : super(ExerciseType.highKnees);

  static const _legs = [...ExerciseRules.leftLeg, ...ExerciseRules.rightLeg, L.LEFT_SHOULDER, L.RIGHT_SHOULDER];

  @override
  List<String> get phaseLabels => const ['Standing', 'Knee Rising', 'Knee Up', 'Lowering'];

  @override
  String get startInstruction => 'Stand tall facing the camera';

  @override
  String get setupTip => ExerciseRules.frontPortraitTip;

  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => B.reliable(f, _legs) ? null : ExerciseRules.bodyInFrameIssue(f, _legs);

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftHip': B.hipAngle(f, left: true),
        'rightHip': B.hipAngle(f, left: false),
        'leftKnee': B.kneeAngle(f, left: true),
        'rightKnee': B.kneeAngle(f, left: false),
        'torsoLean': B.torsoLean(f),
      };

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'left': a['leftHip'], 'right': a['rightHip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Legs straight', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 165, 135), 0.4,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Hips extended', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 160, 135), 0.3,
          'Stand tall — both feet down', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 35), 0.3, 'Stand upright',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 35), 1.0, "Stay tall — don't lean back",
            const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Drive a knee up to hip height',
        RepPhase.descending => 'Higher!',
        RepPhase.bottom => 'Switch legs',
        RepPhase.ascending => 'Switch legs',
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Lift your knees to hip height',
        RepEventType.incompleteReturn => 'Put the foot down before the next knee',
        RepEventType.timedOut => 'Return to standing',
        RepEventType.tooFast => 'Keep a steady rhythm',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// LEG RAISE – side view lying; hip angle ~175° (legs down) → ~90° (legs up).
// ═══════════════════════════════════════════════════════════════════════════
class LegRaiseRules extends ExerciseRules {
  const LegRaiseRules() : super(ExerciseType.legRaise);

  @override
  List<String> get phaseLabels => const ['Legs Down', 'Raising', 'Legs Up', 'Lowering'];

  @override
  String get startInstruction => 'Lie flat on your back, legs straight';

  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;

  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftTrunkLeg, _rightTrunkLeg);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftTrunkLeg, _rightTrunkLeg);
    return {
      'hip': B.hipAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
      'torsoLean': B.torsoLean(f),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['hip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Lying on your back', ExerciseRules.r(a['torsoLean'], 65, 40), 0.35, 'Lie back flat on the floor',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Legs straight', ExerciseRules.r(a['knee'], 160, 130), 0.35, 'Straighten your legs',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Legs down', ExerciseRules.r(a['hip'], 160, 135), 0.3, 'Lower your legs to the floor',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Legs straight', ExerciseRules.r(a['knee'], 155, 125), 1.0, 'Keep your legs straight',
            const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Raise your legs together',
        RepPhase.descending => 'Keep lifting',
        RepPhase.bottom => 'Now lower slowly',
        RepPhase.ascending => "Lower with control — don't drop",
      };

  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Raise your legs higher — toward vertical',
        RepEventType.incompleteReturn => 'Lower your legs fully between reps',
        RepEventType.timedOut => 'Lower your legs to the floor',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// Shared helpers for push-up variants and standing front-view arm exercises.
// ═══════════════════════════════════════════════════════════════════════════

/// Plank metrics (side view): elbow, body line, knee, hip sag, body tilt.
Map<String, double?> _plankMetrics(PoseFrame f) {
  final left = ExerciseRules.pickLeft(f, _leftPlank, _rightPlank);
  final s = left ? _leftPlank : _rightPlank;
  return {
    'elbow': _bestElbow(f),
    'bodyLine': B.bodyLineAngle(f, left: left),
    'knee': B.kneeAngle(f, left: left),
    // Positive = hips below the shoulder–ankle line (sagging).
    'hipOffset': B.offsetFromLine(f, s[0], s[3], s[4]),
    'bodyTilt': B.segmentTiltFromHorizontal(f, s[0], s[4]),
  };
}

Check _bodyAlignmentCheck(Map<String, double> a, double weight) => Check(
      'Body alignment',
      ExerciseRules.r(a['bodyLine'], 160, 140),
      weight,
      (a['hipOffset'] ?? 0) > 0 ? 'Avoid dropping your hips' : 'Lower your hips — keep your body straight',
      const [L.LEFT_HIP, L.RIGHT_HIP],
    );

const _armsAndHips = [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_ELBOW, L.RIGHT_ELBOW, L.LEFT_HIP, L.RIGHT_HIP];

String? _frontUpperBodyIssue(PoseFrame f) {
  if (!B.reliable(f, _armsAndHips)) {
    return ExerciseRules.bodyInFrameIssue(f, _armsAndHips, fallback: 'Keep your arms and hips in view');
  }
  if (!ExerciseRules.isFrontalView(f)) return 'Adjust your camera position — face the camera';
  return null;
}

Map<String, double?> _armMetrics(PoseFrame f) => {
      'leftShoulder': B.shoulderAngle(f, left: true),
      'rightShoulder': B.shoulderAngle(f, left: false),
      'leftElbow': B.elbowAngle(f, left: true),
      'rightElbow': B.elbowAngle(f, left: false),
      'torsoLean': B.torsoLean(f),
    };

PostureAssessment _armsDownStart(Map<String, double> a) {
  final checks = [
    Check('Arms by your sides', ExerciseRules.r(ExerciseRules.maxOf([a['leftShoulder'], a['rightShoulder']]), 30, 60),
        0.5, 'Lower your arms to your sides', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
    Check('Standing tall', ExerciseRules.r(a['torsoLean'], 10, 25), 0.25, 'Stand up tall',
        const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    Check('Arms straight', ExerciseRules.r(ExerciseRules.minOf([a['leftElbow'], a['rightElbow']]), 150, 115), 0.25,
        'Straighten your arms', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
  ];
  return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
}

double? _armDiff(Map<String, double> a) {
  final l = a['leftShoulder'], r = a['rightShoulder'];
  return (l == null || r == null) ? null : (l - r).abs();
}

// ═══════════════════════════════════════════════════════════════════════════
// ARM RAISES – front view; both arms from the sides to overhead (inverted).
// ═══════════════════════════════════════════════════════════════════════════
class ArmRaiseRules extends ExerciseRules {
  const ArmRaiseRules() : super(ExerciseType.armRaise);

  @override
  List<String> get phaseLabels => const ['Arms Down', 'Raising', 'Arms Overhead', 'Lowering'];
  @override
  String get startInstruction => 'Stand (or sit) tall facing the camera, arms by your sides';
  @override
  String get setupTip => ExerciseRules.frontPortraitTip;
  @override
  String get signalLabel => 'Arm';

  @override
  String? visibilityIssue(PoseFrame f) => _frontUpperBodyIssue(f);
  @override
  Map<String, double?> measure(PoseFrame f) => _armMetrics(f);
  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftShoulder'], a['rightShoulder']])};
  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) => _armsDownStart(a);

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Arms straight', ExerciseRules.r(ExerciseRules.minOf([a['leftElbow'], a['rightElbow']]), 150, 115), 0.4,
            'Keep your arms straight', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
        Check('Torso still', ExerciseRules.r(a['torsoLean'], 10, 25), 0.3, "Don't lean back",
            const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
        Check('Arms together', ExerciseRules.r(_armDiff(a), 15, 35), 0.3, 'Raise both arms together',
            const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Raise both arms overhead',
        RepPhase.descending => 'All the way up',
        RepPhase.bottom => 'Now lower slowly',
        RepPhase.ascending => 'Arms back to your sides',
      };
  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Raise your arms fully overhead',
        RepEventType.incompleteReturn => 'Bring your arms all the way down',
        RepEventType.timedOut => 'Lower your arms to your sides',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// LATERAL RAISES – front view; arms out to the sides up to shoulder height.
// ═══════════════════════════════════════════════════════════════════════════
class LateralRaiseRules extends ExerciseRules {
  const LateralRaiseRules() : super(ExerciseType.lateralRaise);

  @override
  List<String> get phaseLabels => const ['Arms Down', 'Raising', 'Shoulder Height', 'Lowering'];
  @override
  String get startInstruction => 'Stand tall facing the camera, arms by your sides';
  @override
  String get setupTip => ExerciseRules.frontPortraitTip;
  @override
  String get signalLabel => 'Arm';

  @override
  String? visibilityIssue(PoseFrame f) => _frontUpperBodyIssue(f);
  @override
  Map<String, double?> measure(PoseFrame f) => _armMetrics(f);
  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftShoulder'], a['rightShoulder']])};
  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) => _armsDownStart(a);

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Arms straight', ExerciseRules.r(ExerciseRules.minOf([a['leftElbow'], a['rightElbow']]), 145, 110), 0.35,
            'Keep your arms long and straight', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
        Check('Stop at shoulder height',
            ExerciseRules.r(ExerciseRules.maxOf([a['leftShoulder'], a['rightShoulder']]), 105, 130), 0.3,
            'Stop at shoulder height', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
        Check('Arms together', ExerciseRules.r(_armDiff(a), 15, 35), 0.35, 'Raise both arms together',
            const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Raise your arms out to the sides',
        RepPhase.descending => 'Up to shoulder height',
        RepPhase.bottom => 'Hold — then lower slowly',
        RepPhase.ascending => 'Arms back to your sides',
      };
  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Raise your arms to shoulder height',
        RepEventType.incompleteReturn => 'Bring your arms all the way down',
        RepEventType.timedOut => 'Lower your arms to your sides',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// SIDE BENDS – front view; sideways torso tilt, either side counts as a rep.
// ═══════════════════════════════════════════════════════════════════════════
class SideBendRules extends ExerciseRules {
  const SideBendRules() : super(ExerciseType.sideBend);

  static const _required = [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP];

  @override
  List<String> get phaseLabels => const ['Upright', 'Bending', 'Side Bend', 'Returning'];
  @override
  String get startInstruction => 'Stand tall facing the camera, feet hip-width apart';
  @override
  String get setupTip => ExerciseRules.frontPortraitTip;
  @override
  String get signalLabel => 'Side tilt';

  @override
  String? visibilityIssue(PoseFrame f) {
    if (!B.reliable(f, _required)) return ExerciseRules.bodyInFrameIssue(f, _required);
    if (!ExerciseRules.isFrontalView(f)) return 'Adjust your camera position — face the camera';
    return null;
  }

  @override
  Map<String, double?> measure(PoseFrame f) {
    final lean = B.lateralLean(f);
    return {
      'sideTilt': lean?.abs(),
      'leftHip': B.hipAngle(f, left: true),
      'rightHip': B.hipAngle(f, left: false),
      'leftKnee': B.kneeAngle(f, left: true),
      'rightKnee': B.kneeAngle(f, left: false),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['sideTilt']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Torso upright', ExerciseRules.r(a['sideTilt'], 6, 15), 0.6, 'Stand up straight',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Legs straight', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 160, 135), 0.4,
          'Straighten your legs', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Bend sideways', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 150, 130), 0.6,
            'Bend sideways, not forward', const [L.LEFT_HIP, L.RIGHT_HIP]),
        Check('Legs straight', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 160, 135), 0.4,
            'Keep your legs straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Bend to one side',
        RepPhase.descending => 'Slide your hand down your leg',
        RepPhase.bottom => 'Now come back up',
        RepPhase.ascending => 'Return to upright — then the other side',
      };
  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Bend a little further to the side',
        RepEventType.incompleteReturn => 'Come back fully upright',
        RepEventType.timedOut => 'Return to upright',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// SUMO SQUATS – front view, wide stance; mean knee angle.
// ═══════════════════════════════════════════════════════════════════════════
class SumoSquatRules extends ExerciseRules {
  const SumoSquatRules() : super(ExerciseType.sumoSquat);

  @override
  List<String> get phaseLabels => const ['Standing', 'Descending', 'Bottom Position', 'Ascending'];
  @override
  String get startInstruction => 'Wide stance, toes turned out, facing the camera';
  @override
  String get setupTip => ExerciseRules.frontPortraitTip;
  @override
  String get signalLabel => 'Knee';

  @override
  String? visibilityIssue(PoseFrame f) => const SquatRules().visibilityIssue(f);

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftKnee': B.kneeAngle(f, left: true),
        'rightKnee': B.kneeAngle(f, left: false),
        'torsoLean': B.torsoLean(f),
        'kneeAnkleRatio': SquatRules._kneeAnkleRatio(f),
        'stanceRatio': ExerciseRules.stanceRatio(f),
      };

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftKnee'], a['rightKnee']])};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Legs straight', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 160, 130), 0.35,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Wide stance', ExerciseRules.r(a['stanceRatio'], 1.5, 1.0), 0.4, 'Step your feet wider than your shoulders',
          const [L.LEFT_ANKLE, L.RIGHT_ANKLE]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 40), 0.25, 'Keep your chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final knee = ExerciseRules.mean([a['leftKnee'], a['rightKnee']]);
    final moving = knee != null && knee < 150;
    return [
      Check('Knees out', moving ? ExerciseRules.r(a['kneeAnkleRatio'], 0.85, 0.6) : null, 0.4,
          'Push your knees out over your toes', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Chest up', ExerciseRules.r(a['torsoLean'], 30, 55), 0.35, 'Keep your chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Stance wide', ExerciseRules.r(a['stanceRatio'], 1.4, 1.0), 0.25, 'Keep your stance wide',
          const [L.LEFT_ANKLE, L.RIGHT_ANKLE]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => const SquatRules().phaseHint(p);
  @override
  String eventMessage(RepEventType e) => const SquatRules().eventMessage(e);
}

// ═══════════════════════════════════════════════════════════════════════════
// GOOD MORNINGS – side view standing hip hinge; hip angle.
// ═══════════════════════════════════════════════════════════════════════════
class GoodMorningRules extends ExerciseRules {
  const GoodMorningRules() : super(ExerciseType.goodMorning);

  @override
  List<String> get phaseLabels => const ['Standing', 'Hinging', 'Hinge Position', 'Rising'];
  @override
  String get startInstruction => 'Stand side-on, hands on your chest or behind your head';
  @override
  String get setupTip => ExerciseRules.sidePortraitTip;
  @override
  String get signalLabel => 'Hip';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftTrunkLeg, _rightTrunkLeg);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final left = ExerciseRules.pickLeft(f, _leftTrunkLeg, _rightTrunkLeg);
    return {
      'hip': B.hipAngle(f, left: left),
      'knee': B.kneeAngle(f, left: left),
      'torsoLean': B.torsoLean(f),
    };
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['hip']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Standing tall', ExerciseRules.r(a['hip'], 165, 140), 0.4, 'Stand up tall', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Legs straight', ExerciseRules.r(a['knee'], 160, 135), 0.35, 'Straighten your legs',
          const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 35), 0.25, 'Stand upright',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Hinge, don\'t squat', ExerciseRules.r(a['knee'], 150, 125), 1.0,
            'Keep your legs nearly straight — hinge at the hips', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Push your hips back and lean forward',
        RepPhase.descending => 'Keep your back flat',
        RepPhase.bottom => 'Squeeze your glutes to stand up',
        RepPhase.ascending => 'Return to standing',
      };
  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Rep completed!',
        RepEventType.insufficientDepth => 'Hinge further — chest toward the floor',
        RepEventType.incompleteReturn => 'Stand all the way up',
        RepEventType.timedOut => 'Return to standing',
        RepEventType.tooFast => 'Slow down — control the movement',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// ELBOW CIRCLES (seated) – fingertips on shoulders; each circle lifts the
// elbows from the sides up to shoulder height and back (image-space elevation,
// so the hips may be out of frame).
// ═══════════════════════════════════════════════════════════════════════════
class ElbowCircleRules extends ExerciseRules {
  const ElbowCircleRules() : super(ExerciseType.elbowCircle);

  static const _required = [
    L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_ELBOW, L.RIGHT_ELBOW, L.LEFT_WRIST, L.RIGHT_WRIST,
  ];

  @override
  List<String> get phaseLabels => const ['Elbows Down', 'Circling Up', 'Elbows Up', 'Circling Down'];
  @override
  String get startInstruction => 'Sit tall, fingertips on your shoulders, elbows down';
  @override
  String get setupTip => ExerciseRules.seatedTip;
  @override
  String get signalLabel => 'Elbow height';

  @override
  String? visibilityIssue(PoseFrame f) => B.reliable(f, _required)
      ? null
      : ExerciseRules.bodyInFrameIssue(f, _required, fallback: 'Keep your head, shoulders and arms in view');

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftElev': B.upperArmElevation(f, left: true),
        'rightElev': B.upperArmElevation(f, left: false),
        'leftElbow': B.elbowAngle(f, left: true),
        'rightElbow': B.elbowAngle(f, left: false),
        'torsoLean': B.torsoLean(f),
      };

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftElev'], a['rightElev']])};

  double? _elevDiff(Map<String, double> a) {
    final l = a['leftElev'], r = a['rightElev'];
    return (l == null || r == null) ? null : (l - r).abs();
  }

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Fingertips on shoulders', ExerciseRules.r(ExerciseRules.maxOf([a['leftElbow'], a['rightElbow']]), 60, 95),
          0.5, 'Place your fingertips on your shoulders', const [L.LEFT_WRIST, L.RIGHT_WRIST]),
      Check('Elbows down', ExerciseRules.r(ExerciseRules.maxOf([a['leftElev'], a['rightElev']]), 40, 65), 0.25,
          'Start with your elbows down by your sides', const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Sitting tall', ExerciseRules.r(a['torsoLean'], 15, 30), 0.25, 'Sit up tall',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        Check('Hands on shoulders', ExerciseRules.r(ExerciseRules.maxOf([a['leftElbow'], a['rightElbow']]), 70, 100),
            0.6, 'Keep your fingertips on your shoulders', const [L.LEFT_WRIST, L.RIGHT_WRIST]),
        Check('Elbows together', ExerciseRules.r(_elevDiff(a), 15, 40), 0.4, 'Circle both elbows together',
            const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      ];

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Circle your elbows forward and up',
        RepPhase.descending => 'Lift them to shoulder height',
        RepPhase.bottom => 'Circle back and down',
        RepPhase.ascending => 'Bring the elbows down to finish the circle',
      };
  @override
  String eventMessage(RepEventType e) => switch (e) {
        RepEventType.completed => 'Circle completed!',
        RepEventType.insufficientDepth => 'Make bigger circles — lift your elbows higher',
        RepEventType.incompleteReturn => 'Bring your elbows all the way down',
        RepEventType.timedOut => 'Lower your elbows to your sides',
        RepEventType.tooFast => 'Slow, controlled circles',
      };
}

// ═══════════════════════════════════════════════════════════════════════════
// SQUAT TO OVERHEAD REACH – squat (knee FSM), finishing with arms overhead.
// ═══════════════════════════════════════════════════════════════════════════
class SquatReachRules extends ExerciseRules {
  const SquatReachRules() : super(ExerciseType.squatReach);

  @override
  List<String> get phaseLabels => const ['Standing', 'Squatting', 'Bottom Position', 'Rise & Reach'];
  @override
  String get startInstruction => 'Stand tall facing the camera, feet shoulder-width apart';
  @override
  String get setupTip => ExerciseRules.frontPortraitTip;
  @override
  String get signalLabel => 'Knee';

  @override
  FinishRequirement get finishRequirement => const FinishRequirement(
        key: 'armElevation',
        threshold: 140,
        prompt: 'Now reach your arms overhead!',
        missedMessage: 'Reach your arms fully overhead as you stand',
      );

  @override
  String? visibilityIssue(PoseFrame f) => const SquatRules().visibilityIssue(f);

  @override
  Map<String, double?> measure(PoseFrame f) => {
        'leftKnee': B.kneeAngle(f, left: true),
        'rightKnee': B.kneeAngle(f, left: false),
        'leftHip': B.hipAngle(f, left: true),
        'rightHip': B.hipAngle(f, left: false),
        'torsoLean': B.torsoLean(f),
        'kneeAnkleRatio': SquatRules._kneeAnkleRatio(f),
        'armElevation': ExerciseRules.mean([B.upperArmElevation(f, left: true), B.upperArmElevation(f, left: false)]),
      };

  @override
  Map<String, double?> repSignals(Map<String, double> a) =>
      {'main': ExerciseRules.mean([a['leftKnee'], a['rightKnee']])};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Knees extended', ExerciseRules.r(ExerciseRules.minOf([a['leftKnee'], a['rightKnee']]), 165, 130), 0.4,
          'Stand up straight', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Hips extended', ExerciseRules.r(ExerciseRules.minOf([a['leftHip'], a['rightHip']]), 160, 130), 0.3,
          'Stand tall — hips forward', const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Torso upright', ExerciseRules.r(a['torsoLean'], 15, 40), 0.3, 'Keep your chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) {
    final knee = ExerciseRules.mean([a['leftKnee'], a['rightKnee']]);
    final moving = knee != null && knee < 150;
    return [
      Check('Knee alignment', moving ? ExerciseRules.r(a['kneeAnkleRatio'], 0.9, 0.65) : null, 0.5,
          'Your knees are moving inward', const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      Check('Back alignment', ExerciseRules.r(a['torsoLean'], 35, 60), 0.5, 'Keep your chest up',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP]),
    ];
  }

  @override
  String phaseHint(RepPhase p) => switch (p) {
        RepPhase.top => 'Squat down',
        RepPhase.descending => 'Lower your hips',
        RepPhase.bottom => 'Drive up and reach overhead',
        RepPhase.ascending => 'Stand up and reach overhead',
      };
  @override
  String eventMessage(RepEventType e) => const SquatRules().eventMessage(e);
}

// ═══════════════════════════════════════════════════════════════════════════
// INCLINE PUSH-UPS – hands on a raised surface; side view; elbow angle.
// ═══════════════════════════════════════════════════════════════════════════
class InclinePushupRules extends ExerciseRules {
  const InclinePushupRules() : super(ExerciseType.inclinePushup);

  @override
  List<String> get phaseLabels => const ['Arms Extended', 'Lowering', 'Bottom Position', 'Pushing Up'];
  @override
  String get startInstruction => 'Hands on a bench/chair/table, body straight, side-on to the camera';
  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;
  @override
  String get signalLabel => 'Elbow';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftPlank, _rightPlank);
  @override
  Map<String, double?> measure(PoseFrame f) => _plankMetrics(f);
  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['elbow']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms extended', ExerciseRules.r(a['elbow'], 150, 115), 0.35, 'Straighten your arms',
          const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Straight body', ExerciseRules.r(a['bodyLine'], 160, 130), 0.4, 'Keep your body in a straight line',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Inclined plank', ExerciseRules.band(a['bodyTilt'], 18, 65, 15), 0.25,
          'Place your hands on a raised surface and walk your feet back', const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        _bodyAlignmentCheck(a, 0.7),
        Check('Legs straight', ExerciseRules.r(a['knee'], 160, 135), 0.3, 'Keep your knees straight',
            const [L.LEFT_KNEE, L.RIGHT_KNEE]),
      ];

  @override
  String phaseHint(RepPhase p) => const PushupRules().phaseHint(p);
  @override
  String eventMessage(RepEventType e) => const PushupRules().eventMessage(e);
}

// ═══════════════════════════════════════════════════════════════════════════
// DIAMOND PUSH-UPS – hands together under the chest; side view; elbow angle.
// ═══════════════════════════════════════════════════════════════════════════
class DiamondPushupRules extends ExerciseRules {
  const DiamondPushupRules() : super(ExerciseType.diamondPushup);

  @override
  List<String> get phaseLabels => const ['Plank Position', 'Descending', 'Bottom Position', 'Ascending'];
  @override
  String get startInstruction => 'High plank, hands together under your chest, side-on to the camera';
  @override
  String get setupTip => ExerciseRules.sideLandscapeTip;
  @override
  String get signalLabel => 'Elbow';

  @override
  String? visibilityIssue(PoseFrame f) => ExerciseRules.sideViewIssue(f, _leftPlank, _rightPlank);

  @override
  Map<String, double?> measure(PoseFrame f) {
    final m = _plankMetrics(f);
    final wrists = B.distance(f, L.LEFT_WRIST, L.RIGHT_WRIST);
    final shoulders = B.distance(f, L.LEFT_SHOULDER, L.RIGHT_SHOULDER);
    m['handsRatio'] = (wrists == null || shoulders == null || shoulders < 0.05) ? null : wrists / shoulders;
    return m;
  }

  @override
  Map<String, double?> repSignals(Map<String, double> a) => {'main': a['elbow']};

  @override
  PostureAssessment startPosture(PoseFrame f, Map<String, double> a) {
    final checks = [
      Check('Arms extended', ExerciseRules.r(a['elbow'], 150, 115), 0.3, 'Straighten your arms',
          const [L.LEFT_ELBOW, L.RIGHT_ELBOW]),
      Check('Straight body', ExerciseRules.r(a['bodyLine'], 160, 130), 0.35, 'Keep your body in a straight line',
          const [L.LEFT_HIP, L.RIGHT_HIP]),
      Check('Plank position', ExerciseRules.r(a['bodyTilt'], 35, 65), 0.15, 'Get down into a plank position',
          const [L.LEFT_SHOULDER, L.RIGHT_SHOULDER]),
      Check('Hands together', ExerciseRules.r(a['handsRatio'], 0.6, 1.0), 0.2,
          'Bring your hands together under your chest', const [L.LEFT_WRIST, L.RIGHT_WRIST]),
    ];
    return PostureAssessment(B.weightedMean(checks.map((c) => (c.score, c.weight))) ?? 0, checks);
  }

  @override
  List<Check> technique(PoseFrame f, Map<String, double> a, RepPhase phase) => [
        _bodyAlignmentCheck(a, 0.4),
        Check('Legs straight', ExerciseRules.r(a['knee'], 160, 135), 0.25, 'Keep your knees straight',
            const [L.LEFT_KNEE, L.RIGHT_KNEE]),
        Check('Hands together', ExerciseRules.r(a['handsRatio'], 0.6, 1.0), 0.35, 'Keep your hands close together',
            const [L.LEFT_WRIST, L.RIGHT_WRIST]),
      ];

  @override
  String phaseHint(RepPhase p) => const PushupRules().phaseHint(p);
  @override
  String eventMessage(RepEventType e) => const PushupRules().eventMessage(e);
}
