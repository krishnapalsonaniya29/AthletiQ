// lib/features/biomechanics/target_pose.dart
//
// Reference ("ghost") stick-figure poses, defined by segment angles and turned
// into joint positions with 2-D forward kinematics. Defining poses as angles
// (rather than hand-placed points) keeps limb lengths constant and lets the
// demo animation interpolate smoothly between the start and peak of a rep.
//
// Units: torso length (hip centre → shoulder centre) = 1. Screen axes: x right,
// y down. Output keys are MediaPipe landmark indices so the same skeleton
// topology is used as for the live overlay.
//
// SIDE view – the figure faces −x (left):
//   torso angle t: direction hip→shoulder, 0 = straight up, +90 = horizontal
//                  toward −x (head left), 180 = straight down.
//   limb angle a:  0 = pointing straight down, +90 = pointing toward −x,
//                  ±180 = straight up, −90 = pointing toward +x.
// FRONT view – the figure faces the camera, torso upright:
//   limb angle a:  0 = straight down, + = outward away from the midline,
//                  180 = straight up.

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import '../pose_detection/models/pose_landmark.dart';
import 'exercise_config.dart';

enum PoseView { front, side }

class LimbPose {
  final double upper;
  final double lower;
  const LimbPose(this.upper, this.lower);

  LimbPose lerp(LimbPose o, double t) => LimbPose(upper + (o.upper - upper) * t, lower + (o.lower - lower) * t);
}

class TargetPose {
  final PoseView view;

  /// Side view only (see file header).
  final double torso;

  /// Lying on the back: the face points up instead of forward.
  final bool supine;

  /// Front view only: thigh length factor (< 1 when the thighs point toward
  /// the camera, e.g. sitting).
  final double thighScale;

  /// Side view: near/far limbs. Front view: screen-left/screen-right limbs
  /// (with a mirrored front camera, the user's left side appears on the left).
  final LimbPose leftArm, rightArm, leftLeg, rightLeg;

  const TargetPose({
    required this.view,
    this.torso = 0,
    this.supine = false,
    this.thighScale = 1,
    required this.leftArm,
    required this.rightArm,
    required this.leftLeg,
    required this.rightLeg,
  });

  // Segment lengths in torso units (≈ adult proportions, torso ≈ 0.5 m).
  static const upperArm = 0.62, forearm = 0.56, thigh = 0.9, shin = 0.86, foot = 0.3;
  static const shoulderHalf = 0.42, hipHalf = 0.28, neck = 0.45;

  TargetPose lerp(TargetPose o, double t) {
    assert(view == o.view);
    return TargetPose(
      view: view,
      torso: torso + (o.torso - torso) * t,
      supine: t < 0.5 ? supine : o.supine,
      thighScale: thighScale + (o.thighScale - thighScale) * t,
      leftArm: leftArm.lerp(o.leftArm, t),
      rightArm: rightArm.lerp(o.rightArm, t),
      leftLeg: leftLeg.lerp(o.leftLeg, t),
      rightLeg: rightLeg.lerp(o.rightLeg, t),
    );
  }

  static Offset _dir(double deg, {double sx = -1}) {
    final r = deg * math.pi / 180;
    return Offset(sx * math.sin(r), math.cos(r));
  }

  /// Joint positions (torso units, hip centre at the origin).
  Map<int, Offset> joints() {
    final j = <int, Offset>{};
    if (view == PoseView.side) {
      final up = Offset(-math.sin(torso * math.pi / 180), -math.cos(torso * math.pi / 180));
      const hip = Offset.zero;
      final sh = up;
      // Face direction: torso rotated 90° toward the front (or back if supine).
      final faceDir = Offset(-math.cos(torso * math.pi / 180), math.sin(torso * math.pi / 180)) * (supine ? -1 : 1);
      j[_L.NOSE] = sh + up * neck + faceDir * 0.12;
      // Tiny offset so near and far limbs don't overlap exactly.
      const far = Offset(0.04, -0.02);
      for (final near in [true, false]) {
        final o = near ? Offset.zero : far;
        final arm = near ? leftArm : rightArm;
        final leg = near ? leftLeg : rightLeg;
        final s = sh + o, h = hip + o;
        final e = s + _dir(arm.upper) * upperArm;
        final w = e + _dir(arm.lower) * forearm;
        final k = h + _dir(leg.upper) * thigh;
        final a = k + _dir(leg.lower) * shin;
        final f = a + _dir(leg.lower + 90) * foot;
        j[near ? _L.LEFT_SHOULDER : _L.RIGHT_SHOULDER] = s;
        j[near ? _L.LEFT_ELBOW : _L.RIGHT_ELBOW] = e;
        j[near ? _L.LEFT_WRIST : _L.RIGHT_WRIST] = w;
        j[near ? _L.LEFT_HIP : _L.RIGHT_HIP] = h;
        j[near ? _L.LEFT_KNEE : _L.RIGHT_KNEE] = k;
        j[near ? _L.LEFT_ANKLE : _L.RIGHT_ANKLE] = a;
        j[near ? _L.LEFT_FOOT_INDEX : _L.RIGHT_FOOT_INDEX] = f;
      }
    } else {
      // Front view: [torso] tilts the upper body sideways (+ = toward −x),
      // rotating shoulders and head about the hip centre.
      final r = -torso * math.pi / 180;
      Offset rot(Offset p) => Offset(p.dx * math.cos(r) - p.dy * math.sin(r), p.dx * math.sin(r) + p.dy * math.cos(r));
      j[_L.NOSE] = rot(const Offset(0, -1 - neck));
      for (final left in [true, false]) {
        final sx = left ? -1.0 : 1.0; // screen-left limbs point to −x when "outward"
        final arm = left ? leftArm : rightArm;
        final leg = left ? leftLeg : rightLeg;
        final s = rot(Offset(sx * shoulderHalf, -1));
        final h = Offset(sx * hipHalf, 0);
        final e = s + _dir(arm.upper, sx: sx) * upperArm;
        final w = e + _dir(arm.lower, sx: sx) * forearm;
        final k = h + _dir(leg.upper, sx: sx) * thigh * thighScale;
        final a = k + _dir(leg.lower, sx: sx) * shin;
        final f = a + Offset(sx * 0.12, 0.05);
        j[left ? _L.LEFT_SHOULDER : _L.RIGHT_SHOULDER] = s;
        j[left ? _L.LEFT_ELBOW : _L.RIGHT_ELBOW] = e;
        j[left ? _L.LEFT_WRIST : _L.RIGHT_WRIST] = w;
        j[left ? _L.LEFT_HIP : _L.RIGHT_HIP] = h;
        j[left ? _L.LEFT_KNEE : _L.RIGHT_KNEE] = k;
        j[left ? _L.LEFT_ANKLE : _L.RIGHT_ANKLE] = a;
        j[left ? _L.LEFT_FOOT_INDEX : _L.RIGHT_FOOT_INDEX] = f;
      }
    }
    return j;
  }

  static Rect bounds(Iterable<Map<int, Offset>> poses) {
    var r = Rect.zero;
    var first = true;
    for (final p in poses) {
      for (final o in p.values) {
        final pr = Rect.fromLTWH(o.dx, o.dy, 0, 0);
        r = first ? pr : r.expandToInclude(pr);
        first = false;
      }
    }
    return r.inflate(0.3); // room for the head circle
  }

  /// Stick-figure connections (MediaPipe indices).
  static const connections = [
    [_L.LEFT_SHOULDER, _L.RIGHT_SHOULDER], [_L.LEFT_HIP, _L.RIGHT_HIP],
    [_L.LEFT_SHOULDER, _L.LEFT_HIP], [_L.RIGHT_SHOULDER, _L.RIGHT_HIP],
    [_L.LEFT_SHOULDER, _L.LEFT_ELBOW], [_L.LEFT_ELBOW, _L.LEFT_WRIST],
    [_L.RIGHT_SHOULDER, _L.RIGHT_ELBOW], [_L.RIGHT_ELBOW, _L.RIGHT_WRIST],
    [_L.LEFT_HIP, _L.LEFT_KNEE], [_L.LEFT_KNEE, _L.LEFT_ANKLE], [_L.LEFT_ANKLE, _L.LEFT_FOOT_INDEX],
    [_L.RIGHT_HIP, _L.RIGHT_KNEE], [_L.RIGHT_KNEE, _L.RIGHT_ANKLE], [_L.RIGHT_ANKLE, _L.RIGHT_FOOT_INDEX],
  ];

  /// Limb segments drawn for the "far" side in side view (drawn fainter).
  static const farSide = {
    _L.RIGHT_SHOULDER, _L.RIGHT_ELBOW, _L.RIGHT_WRIST, _L.RIGHT_HIP, _L.RIGHT_KNEE, _L.RIGHT_ANKLE, _L.RIGHT_FOOT_INDEX,
  };
}

typedef _L = PoseLandmark;

/// The reference poses for one exercise.
class ExercisePoses {
  /// Starting position, in the same view the camera sees during validation.
  final TargetPose ghost;

  /// Start and peak of one repetition, for the animated demo card.
  final TargetPose demoStart;
  final TargetPose demoPeak;

  /// The joint angle that is counted (a, vertex, c), highlighted in the demo.
  final List<int> angleJoints;

  const ExercisePoses({
    required this.ghost,
    required this.demoStart,
    required this.demoPeak,
    required this.angleJoints,
  });
}

// Counted-angle triplets (near side = LEFT indices in side view).
const _knee = [_L.LEFT_HIP, _L.LEFT_KNEE, _L.LEFT_ANKLE];
const _elbow = [_L.LEFT_SHOULDER, _L.LEFT_ELBOW, _L.LEFT_WRIST];
const _hip = [_L.LEFT_SHOULDER, _L.LEFT_HIP, _L.LEFT_KNEE];
const _shoulder = [_L.LEFT_ELBOW, _L.LEFT_SHOULDER, _L.LEFT_HIP];

// ─── Shared building blocks ──────────────────────────────────────────────────

const _hang = LimbPose(4, 2);
const _standFront = TargetPose(
  view: PoseView.front,
  leftArm: LimbPose(9, 4), rightArm: LimbPose(9, 4),
  leftLeg: LimbPose(3, 1), rightLeg: LimbPose(3, 1),
);
const _standSide = TargetPose(
  view: PoseView.side,
  leftArm: _hang, rightArm: _hang,
  leftLeg: LimbPose(0, 0), rightLeg: LimbPose(0, 0),
);
// High plank, head to the left: body slopes ~20°, arms vertical.
const _plank = TargetPose(
  view: PoseView.side, torso: 70,
  leftArm: LimbPose(0, 0), rightArm: LimbPose(0, 0),
  leftLeg: LimbPose(-70, -70), rightLeg: LimbPose(-70, -70),
);
// Lying on the back, head left, knees bent ~90° with feet flat.
const _supineKneesBent = TargetPose(
  view: PoseView.side, torso: 90, supine: true,
  leftArm: LimbPose(-90, -90), rightArm: LimbPose(-90, -90),
  leftLeg: LimbPose(-135, -40), rightLeg: LimbPose(-135, -40),
);

ExercisePoses posesFor(ExerciseType type) => _poses[type]!;

const _sumoStand = TargetPose(
  view: PoseView.front,
  leftArm: LimbPose(15, -100), rightArm: LimbPose(15, -100),
  leftLeg: LimbPose(25, 15), rightLeg: LimbPose(25, 15),
);
const _standSideHandsChest = TargetPose(
  view: PoseView.side,
  leftArm: LimbPose(-20, 160), rightArm: LimbPose(-20, 160),
  leftLeg: LimbPose(0, 0), rightLeg: LimbPose(0, 0),
);
// Seated facing the camera (thighs foreshortened), fingertips on shoulders.
const _seatedHandsOnShoulders = TargetPose(
  view: PoseView.front, thighScale: 0.3,
  leftArm: LimbPose(20, 190), rightArm: LimbPose(20, 190),
  leftLeg: LimbPose(6, 2), rightLeg: LimbPose(6, 2),
);
// Hands on a raised surface, body ~40 degrees from horizontal.
const _inclinePlank = TargetPose(
  view: PoseView.side, torso: 50,
  leftArm: LimbPose(0, 0), rightArm: LimbPose(0, 0),
  leftLeg: LimbPose(-50, -50), rightLeg: LimbPose(-50, -50),
);

const Map<ExerciseType, ExercisePoses> _poses = {
  ExerciseType.squat: ExercisePoses(
    angleJoints: _knee,
    ghost: _standFront,
    demoStart: _standSide,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 35,
      leftArm: LimbPose(85, 85), rightArm: LimbPose(85, 85),
      leftLeg: LimbPose(88, -22), rightLeg: LimbPose(88, -22),
    ),
  ),
  ExerciseType.pushup: ExercisePoses(
    angleJoints: _elbow,
    ghost: _plank,
    demoStart: _plank,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 82,
      leftArm: LimbPose(-50, 25), rightArm: LimbPose(-50, 25),
      leftLeg: LimbPose(-82, -82), rightLeg: LimbPose(-82, -82),
    ),
  ),
  ExerciseType.lunge: ExercisePoses(
    angleJoints: _knee,
    ghost: _standFront,
    demoStart: _standSide,
    demoPeak: TargetPose(
      view: PoseView.side,
      leftArm: _hang, rightArm: _hang,
      leftLeg: LimbPose(85, -5), rightLeg: LimbPose(-25, -95),
    ),
  ),
  ExerciseType.situp: ExercisePoses(
    angleJoints: _hip,
    ghost: TargetPose(
      view: PoseView.side, torso: 90, supine: true,
      leftArm: LimbPose(-105, 75), rightArm: LimbPose(-105, 75),
      leftLeg: LimbPose(-135, -40), rightLeg: LimbPose(-135, -40),
    ),
    demoStart: TargetPose(
      view: PoseView.side, torso: 90, supine: true,
      leftArm: LimbPose(-105, 75), rightArm: LimbPose(-105, 75),
      leftLeg: LimbPose(-135, -40), rightLeg: LimbPose(-135, -40),
    ),
    demoPeak: TargetPose(
      view: PoseView.side, torso: -25, supine: true,
      leftArm: LimbPose(-15, -170), rightArm: LimbPose(-15, -170),
      leftLeg: LimbPose(-135, -40), rightLeg: LimbPose(-135, -40),
    ),
  ),
  ExerciseType.mountainClimber: ExercisePoses(
    angleJoints: _hip,
    ghost: _plank,
    demoStart: _plank,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 72,
      leftArm: LimbPose(0, 0), rightArm: LimbPose(0, 0),
      leftLeg: LimbPose(45, -60), rightLeg: LimbPose(-70, -70),
    ),
  ),
  ExerciseType.jumpingJack: ExercisePoses(
    angleJoints: _shoulder,
    ghost: _standFront,
    demoStart: _standFront,
    demoPeak: TargetPose(
      view: PoseView.front,
      leftArm: LimbPose(160, 168), rightArm: LimbPose(160, 168),
      leftLeg: LimbPose(17, 17), rightLeg: LimbPose(17, 17),
    ),
  ),
  ExerciseType.gluteBridge: ExercisePoses(
    angleJoints: _hip,
    ghost: _supineKneesBent,
    demoStart: _supineKneesBent,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 120, supine: true,
      leftArm: LimbPose(-75, -90), rightArm: LimbPose(-75, -90),
      leftLeg: LimbPose(-120, -8), rightLeg: LimbPose(-120, -8),
    ),
  ),
  ExerciseType.pikePushup: ExercisePoses(
    angleJoints: _elbow,
    ghost: TargetPose(
      view: PoseView.side, torso: 140,
      leftArm: LimbPose(40, 40), rightArm: LimbPose(40, 40),
      leftLeg: LimbPose(-40, -40), rightLeg: LimbPose(-40, -40),
    ),
    demoStart: TargetPose(
      view: PoseView.side, torso: 140,
      leftArm: LimbPose(40, 40), rightArm: LimbPose(40, 40),
      leftLeg: LimbPose(-40, -40), rightLeg: LimbPose(-40, -40),
    ),
    demoPeak: TargetPose(
      view: PoseView.side, torso: 150,
      leftArm: LimbPose(-25, 55), rightArm: LimbPose(-25, 55),
      leftLeg: LimbPose(-38, -38), rightLeg: LimbPose(-38, -38),
    ),
  ),
  ExerciseType.highKnees: ExercisePoses(
    angleJoints: _hip,
    ghost: _standFront,
    demoStart: _standSide,
    demoPeak: TargetPose(
      view: PoseView.side,
      leftArm: LimbPose(-30, 40), rightArm: LimbPose(45, 110),
      leftLeg: LimbPose(90, 0), rightLeg: LimbPose(0, 0),
    ),
  ),
  ExerciseType.legRaise: ExercisePoses(
    angleJoints: _hip,
    ghost: TargetPose(
      view: PoseView.side, torso: 90, supine: true,
      leftArm: LimbPose(-90, -90), rightArm: LimbPose(-90, -90),
      leftLeg: LimbPose(-90, -90), rightLeg: LimbPose(-90, -90),
    ),
    demoStart: TargetPose(
      view: PoseView.side, torso: 90, supine: true,
      leftArm: LimbPose(-90, -90), rightArm: LimbPose(-90, -90),
      leftLeg: LimbPose(-90, -90), rightLeg: LimbPose(-90, -90),
    ),
    demoPeak: TargetPose(
      view: PoseView.side, torso: 90, supine: true,
      leftArm: LimbPose(-90, -90), rightArm: LimbPose(-90, -90),
      leftLeg: LimbPose(-178, -178), rightLeg: LimbPose(-178, -178),
    ),
  ),
  ExerciseType.armRaise: ExercisePoses(
    angleJoints: _shoulder,
    ghost: _standFront,
    demoStart: _standFront,
    demoPeak: TargetPose(
      view: PoseView.front,
      leftArm: LimbPose(165, 170), rightArm: LimbPose(165, 170),
      leftLeg: LimbPose(3, 1), rightLeg: LimbPose(3, 1),
    ),
  ),
  ExerciseType.lateralRaise: ExercisePoses(
    angleJoints: _shoulder,
    ghost: _standFront,
    demoStart: _standFront,
    demoPeak: TargetPose(
      view: PoseView.front,
      leftArm: LimbPose(88, 90), rightArm: LimbPose(88, 90),
      leftLeg: LimbPose(3, 1), rightLeg: LimbPose(3, 1),
    ),
  ),
  ExerciseType.sideBend: ExercisePoses(
    angleJoints: [_L.LEFT_SHOULDER, _L.LEFT_HIP, _L.LEFT_KNEE],
    ghost: _standFront,
    demoStart: _standFront,
    demoPeak: TargetPose(
      view: PoseView.front, torso: 26,
      leftArm: LimbPose(4, 0), rightArm: LimbPose(-10, -20),
      leftLeg: LimbPose(3, 1), rightLeg: LimbPose(3, 1),
    ),
  ),
  ExerciseType.sumoSquat: ExercisePoses(
    angleJoints: _knee,
    ghost: _sumoStand,
    demoStart: _sumoStand,
    demoPeak: TargetPose(
      view: PoseView.front,
      leftArm: LimbPose(15, -100), rightArm: LimbPose(15, -100),
      leftLeg: LimbPose(70, -15), rightLeg: LimbPose(70, -15),
    ),
  ),
  ExerciseType.goodMorning: ExercisePoses(
    angleJoints: _hip,
    ghost: _standSideHandsChest,
    demoStart: _standSideHandsChest,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 75,
      leftArm: LimbPose(-20, 160), rightArm: LimbPose(-20, 160),
      leftLeg: LimbPose(8, 0), rightLeg: LimbPose(8, 0),
    ),
  ),
  ExerciseType.elbowCircle: ExercisePoses(
    angleJoints: [_L.LEFT_ELBOW, _L.LEFT_SHOULDER, _L.LEFT_HIP],
    ghost: _seatedHandsOnShoulders,
    demoStart: _seatedHandsOnShoulders,
    demoPeak: TargetPose(
      view: PoseView.front, thighScale: 0.3,
      leftArm: LimbPose(90, 270), rightArm: LimbPose(90, 270),
      leftLeg: LimbPose(6, 2), rightLeg: LimbPose(6, 2),
    ),
  ),
  ExerciseType.squatReach: ExercisePoses(
    angleJoints: _knee,
    ghost: _standFront,
    demoStart: TargetPose(
      view: PoseView.side,
      leftArm: LimbPose(178, 178), rightArm: LimbPose(178, 178),
      leftLeg: LimbPose(0, 0), rightLeg: LimbPose(0, 0),
    ),
    demoPeak: TargetPose(
      view: PoseView.side, torso: 35,
      leftArm: LimbPose(85, 85), rightArm: LimbPose(85, 85),
      leftLeg: LimbPose(88, -22), rightLeg: LimbPose(88, -22),
    ),
  ),
  ExerciseType.inclinePushup: ExercisePoses(
    angleJoints: _elbow,
    ghost: _inclinePlank,
    demoStart: _inclinePlank,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 58,
      leftArm: LimbPose(-45, 30), rightArm: LimbPose(-45, 30),
      leftLeg: LimbPose(-58, -58), rightLeg: LimbPose(-58, -58),
    ),
  ),
  ExerciseType.diamondPushup: ExercisePoses(
    angleJoints: _elbow,
    ghost: _plank,
    demoStart: _plank,
    demoPeak: TargetPose(
      view: PoseView.side, torso: 80,
      leftArm: LimbPose(-50, 25), rightArm: LimbPose(-50, 25),
      leftLeg: LimbPose(-80, -80), rightLeg: LimbPose(-80, -80),
    ),
  ),
};
