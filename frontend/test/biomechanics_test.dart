// Unit tests for the biomechanics pipeline.
//
// These feed *synthetic, geometrically constructed* poses with known joint
// angles into the analysis code to verify the maths and the state machines.
// They are test fixtures only; the app itself only ever analyses real
// MediaPipe output.
import 'dart:math' as math;
import 'dart:ui' show Size;

import 'package:athletiq/features/biomechanics/biomechanics_engine.dart';
import 'package:athletiq/features/biomechanics/exercise_analyzer.dart';
import 'package:athletiq/features/biomechanics/exercise_config.dart';
import 'package:athletiq/features/biomechanics/rep_state_machine.dart';
import 'package:athletiq/features/biomechanics/target_pose.dart';
import 'package:athletiq/features/pose_detection/models/pose_landmark.dart';
import 'package:flutter_test/flutter_test.dart';

const _frameMs = 33;

/// Front-facing person with both knees bent to [kneeDeg] (180 = standing).
/// World coords in metres (y down, hip centre origin); image is 480x640.
PoseFrame squatFrame(double kneeDeg, int ts, {double legVisibility = 0.95}) {
  final w = List<List<double>>.generate(33, (_) => [0, 0, 0]);
  void set(int i, double x, double y, double z) => w[i] = [x, y, z];

  // Split the knee bend equally between thigh (forward) and shin (back).
  final half = (180 - kneeDeg) / 2 * math.pi / 180;
  const seg = 0.45;
  for (final side in [-1.0, 1.0]) {
    final left = side < 0;
    final hipX = 0.15 * side;
    set(left ? L.LEFT_SHOULDER : L.RIGHT_SHOULDER, 0.2 * side, -0.5, 0);
    set(left ? L.LEFT_ELBOW : L.RIGHT_ELBOW, 0.25 * side, -0.25, 0);
    set(left ? L.LEFT_WRIST : L.RIGHT_WRIST, 0.25 * side, 0.0, 0);
    set(left ? L.LEFT_HIP : L.RIGHT_HIP, hipX, 0, 0);
    final kx = 0.17 * side, ky = seg * math.cos(half), kz = -seg * math.sin(half);
    set(left ? L.LEFT_KNEE : L.RIGHT_KNEE, kx, ky, kz);
    final ax = 0.18 * side, ay = ky + seg * math.cos(half), az = kz + seg * math.sin(half);
    set(left ? L.LEFT_ANKLE : L.RIGHT_ANKLE, ax, ay, az);
    set(left ? L.LEFT_HEEL : L.RIGHT_HEEL, ax, ay + 0.03, az + 0.03);
    set(left ? L.LEFT_FOOT_INDEX : L.RIGHT_FOOT_INDEX, ax, ay + 0.03, az - 0.12);
  }
  set(L.NOSE, 0, -0.75, -0.05);

  const legs = {L.LEFT_KNEE, L.RIGHT_KNEE, L.LEFT_ANKLE, L.RIGHT_ANKLE};
  final lms = List<PoseLandmark>.generate(33, (i) {
    final p = w[i];
    return PoseLandmark(
      index: i,
      x: (240 + p[0] * 400) / 480,
      y: (250 + p[1] * 400) / 640,
      z: p[2],
      visibility: legs.contains(i) ? legVisibility : 0.95,
      wx: p[0],
      wy: p[1],
      wz: p[2],
    );
  });
  return PoseFrame(landmarks: lms, imageSize: const Size(480, 640), mirrored: true, timestampMs: ts, inferenceMs: 30);
}

/// Feeds a knee-angle trajectory and returns the last snapshot.
class _Driver {
  _Driver(this.analyzer);
  final ExerciseAnalyzer analyzer;
  int ts = 1000;
  late AnalysisSnapshot last;

  void hold(double knee, int frames) {
    for (var i = 0; i < frames; i++) {
      step(knee);
    }
  }

  void move(double from, double to, int frames) {
    for (var i = 1; i <= frames; i++) {
      step(from + (to - from) * i / frames);
    }
  }

  void step(double knee, {double vis = 0.95}) {
    ts += _frameMs;
    last = analyzer.onFrame(squatFrame(knee, ts, legVisibility: vis));
  }

  void squat({double depth = 90}) {
    move(178, depth, 20);
    hold(depth, 5);
    move(depth, 178, 20);
    hold(178, 8);
  }
}

void main() {
  group('BiomechanicsEngine.angle', () {
    test('right angle and straight line', () {
      expect(BiomechanicsEngine.angle(const Vec3(1, 0, 0), const Vec3(0, 0, 0), const Vec3(0, 1, 0)), closeTo(90, 1e-9));
      expect(BiomechanicsEngine.angle(const Vec3(-1, 0, 0), const Vec3(0, 0, 0), const Vec3(1, 0, 0)), closeTo(180, 1e-9));
    });

    test('degenerate input returns null instead of NaN', () {
      expect(BiomechanicsEngine.angle(const Vec3(0, 0, 0), const Vec3(0, 0, 0), const Vec3(1, 0, 0)), isNull);
    });

    test('synthetic frame reproduces the constructed knee angle', () {
      final f = squatFrame(100, 0);
      expect(BiomechanicsEngine.kneeAngle(f, left: true), closeTo(100, 0.5));
      expect(BiomechanicsEngine.kneeAngle(f, left: false), closeTo(100, 0.5));
    });

    test('unreliable landmarks yield no angle', () {
      final f = squatFrame(100, 0, legVisibility: 0.2);
      expect(BiomechanicsEngine.kneeAngle(f, left: true), isNull);
    });

    test('ramp scoring', () {
      expect(BiomechanicsEngine.ramp(165, good: 165, bad: 130), 100);
      expect(BiomechanicsEngine.ramp(130, good: 165, bad: 130), 0);
      expect(BiomechanicsEngine.ramp(147.5, good: 165, bad: 130), closeTo(50, 1e-9));
      expect(BiomechanicsEngine.ramp(10, good: 25, bad: 50), 100); // inverted direction
    });
  });

  group('RepStateMachine', () {
    final t = ExerciseConfig.forType(ExerciseType.squat).rep;
    List<RepEvent> run(List<double> angles, {int dt = _frameMs}) {
      final m = RepStateMachine(t);
      final events = <RepEvent>[];
      var ts = 0;
      for (final a in angles) {
        ts += dt;
        final e = m.update(a, ts);
        if (e != null) events.add(e);
      }
      return events;
    }

    List<double> path(double from, double to, int n) => [for (var i = 1; i <= n; i++) from + (to - from) * i / n];

    test('one full squat counts exactly once', () {
      final e = run([...path(175, 90, 20), ...path(90, 175, 20), ...List.filled(10, 175.0)]);
      expect(e.where((x) => x.type == RepEventType.completed).length, 1);
      expect(e.single.minAngle, closeTo(90, 0.01));
    });

    test('shallow squat is not counted', () {
      final e = run([...path(175, 125, 15), ...path(125, 175, 15), ...List.filled(5, 175.0)]);
      expect(e.where((x) => x.type == RepEventType.completed), isEmpty);
      expect(e.single.type, RepEventType.insufficientDepth);
    });

    test('jitter around the top threshold does not count', () {
      final jitter = [for (var i = 0; i < 60; i++) i.isEven ? 152.0 : 158.0];
      expect(run(jitter), isEmpty);
    });

    test('bouncing at the bottom does not double count', () {
      final e = run([
        ...path(175, 90, 15),
        ...path(90, 120, 5), ...path(120, 90, 5), // bounce
        ...path(90, 175, 15), ...List.filled(5, 175.0),
      ]);
      expect(e.where((x) => x.type == RepEventType.completed).length, 1);
    });

    test('implausibly fast movement is rejected', () {
      // Full depth (held for the 2 confirmation frames) but only ~240 ms long.
      final e = run([...path(175, 90, 4), 90, ...path(90, 175, 4), 175, 175], dt: 20);
      expect(e.where((x) => x.type == RepEventType.completed), isEmpty);
      expect(e.single.type, RepEventType.tooFast);
    });
  });

  group('ExerciseAnalyzer (squat)', () {
    test('requires ~1 s of valid starting posture before tracking', () {
      final d = _Driver(ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 3));
      d.hold(178, 10);
      expect(d.last.stage, WorkoutStage.validating);
      expect(d.last.validation, ValidationStatus.checking);
      expect(d.last.postureScore, greaterThanOrEqualTo(75));
      d.hold(178, 30);
      expect(d.last.stage, WorkoutStage.tracking);
    });

    test('bent starting posture is not validated', () {
      final d = _Driver(ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 3));
      d.hold(110, 60);
      expect(d.last.stage, WorkoutStage.validating);
      expect(d.last.validation, ValidationStatus.aligning);
      expect(d.last.postureScore, lessThan(75));
    });

    test('counts full squats, ignores a shallow one, completes at target', () {
      final a = ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 2);
      final d = _Driver(a)..hold(178, 45);
      expect(d.last.stage, WorkoutStage.tracking);

      d.squat();
      expect(d.last.reps, 1);

      d.squat(depth: 128); // too shallow
      expect(d.last.reps, 1);

      d.squat();
      expect(d.last.reps, 2);
      expect(d.last.stage, WorkoutStage.complete);

      final s = a.buildSummary();
      expect(s.completedReps, 2);
      expect(s.incompleteAttempts, 1);
      expect(s.averageFormAccuracy, inInclusiveRange(0, 100));
      expect(s.reps.first.depthAngle, lessThan(100));
      expect(s.toMetrics().every((m) => m['metricValue'] is num), isTrue);
    });

    test('frames with hidden legs neither count nor reset a rep', () {
      final a = ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 5);
      final d = _Driver(a)..hold(178, 45);
      d.move(178, 90, 20);
      for (var i = 0; i < 10; i++) {
        d.step(90, vis: 0.1); // occluded at the bottom
      }
      expect(d.last.validation, ValidationStatus.bodyNotVisible);
      expect(d.last.feedback, 'Move backward to show your full body');
      d.hold(90, 3);
      d.move(90, 178, 20);
      d.hold(178, 8);
      expect(d.last.reps, 1);
    });

    test('no person resets nothing and reports waiting', () {
      final a = ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 5);
      final s = a.onNoPose(0);
      expect(s.validation, ValidationStatus.waitingForPerson);
      expect(s.reps, 0);
    });

    test('form accuracy is not a constant 100 and reflects knee valgus', () {
      ExerciseAnalyzer tracked() {
        final a = ExerciseAnalyzer(type: ExerciseType.squat, targetReps: 10);
        _Driver(a).hold(178, 45);
        return a;
      }

      // Good squat: knees track over ankles.
      final good = tracked();
      var ts = 5000;
      AnalysisSnapshot? g;
      for (var i = 0; i < 20; i++) {
        g = good.onFrame(squatFrame(100, ts += _frameMs));
      }

      // Valgus: move knees inward in both image and world space.
      final bad = tracked();
      AnalysisSnapshot? b;
      for (var i = 0; i < 20; i++) {
        final f = squatFrame(100, ts += _frameMs);
        final lms = [...f.landmarks];
        for (final k in [L.LEFT_KNEE, L.RIGHT_KNEE]) {
          final l = lms[k];
          lms[k] = PoseLandmark(
              index: k, x: 0.5 + (l.x - 0.5) * 0.3, y: l.y, z: l.z, visibility: l.visibility,
              wx: l.wx * 0.3, wy: l.wy, wz: l.wz);
        }
        b = bad.onFrame(PoseFrame(landmarks: lms, imageSize: f.imageSize, mirrored: true, timestampMs: ts, inferenceMs: 0));
      }
      expect(g!.formAccuracy, greaterThan(b!.formAccuracy!));
      expect(b.feedback, contains('knees'));
      expect(b.flaggedJoints, containsAll([L.LEFT_KNEE, L.RIGHT_KNEE]));
    });
  });

  group('ExerciseAnalyzer (push-up, side view, landscape)', () {
    /// Side-on high plank in a 640x480 landscape frame. The elbow is bent to
    /// [elbowDeg]; shoulders stay fixed so only the arm geometry changes.
    PoseFrame pushupFrame(double elbowDeg, int ts, {double legVisibility = 0.95}) {
      final w = List<List<double>>.generate(33, (_) => [0, 0, 0]);
      const shoulderY = -0.55;
      final half = elbowDeg / 2 * math.pi / 180;
      final d = 2 * 0.3 * math.sin(half); // shoulder–wrist distance
      final h = 0.3 * math.cos(half); // elbow offset behind the arm line
      for (final z in [-0.15, 0.15]) {
        final left = z < 0;
        void set(int l, int r, double x, double y) => w[left ? l : r] = [x, y, z];
        set(L.LEFT_SHOULDER, L.RIGHT_SHOULDER, 0, shoulderY);
        set(L.LEFT_ELBOW, L.RIGHT_ELBOW, h, shoulderY + d / 2);
        set(L.LEFT_WRIST, L.RIGHT_WRIST, 0, shoulderY + d);
        set(L.LEFT_HIP, L.RIGHT_HIP, 0.5, -0.357);
        set(L.LEFT_KNEE, L.RIGHT_KNEE, 0.9, -0.2);
        set(L.LEFT_ANKLE, L.RIGHT_ANKLE, 1.3, -0.05);
        set(L.LEFT_HEEL, L.RIGHT_HEEL, 1.33, -0.07);
        set(L.LEFT_FOOT_INDEX, L.RIGHT_FOOT_INDEX, 1.35, 0.0);
      }
      w[L.NOSE] = [-0.15, -0.5, 0];
      const legs = {L.LEFT_KNEE, L.RIGHT_KNEE, L.LEFT_ANKLE, L.RIGHT_ANKLE, L.LEFT_HEEL, L.RIGHT_HEEL};
      final lms = List<PoseLandmark>.generate(33, (i) {
        final p = w[i];
        return PoseLandmark(
          index: i,
          x: (100 + p[0] * 350) / 640,
          y: (240 + p[1] * 350) / 480,
          z: p[2],
          visibility: legs.contains(i) ? legVisibility : 0.95,
          wx: p[0], wy: p[1], wz: p[2],
        );
      });
      return PoseFrame(landmarks: lms, imageSize: const Size(640, 480), mirrored: false, timestampMs: ts, inferenceMs: 30);
    }

    test('synthetic frame has the constructed elbow angle', () {
      expect(BiomechanicsEngine.elbowAngle(pushupFrame(108, 0), left: true), closeTo(108, 0.5));
    });

    ({ExerciseAnalyzer a, AnalysisSnapshot Function(double, {double vis}) step}) setup() {
      final a = ExerciseAnalyzer(type: ExerciseType.pushup, targetReps: 10);
      var ts = 1000;
      AnalysisSnapshot step(double e, {double vis = 0.95}) => a.onFrame(pushupFrame(e, ts += _frameMs, legVisibility: vis));
      return (a: a, step: step);
    }

    void pushup(AnalysisSnapshot Function(double, {double vis}) step, {double depth = 108, double vis = 0.95}) {
      for (var i = 1; i <= 15; i++) {
        step(165 + (depth - 165) * i / 15, vis: vis);
      }
      for (var i = 0; i < 4; i++) {
        step(depth, vis: vis);
      }
      for (var i = 1; i <= 15; i++) {
        step(depth + (165 - depth) * i / 15, vis: vis);
      }
      for (var i = 0; i < 6; i++) {
        step(165, vis: vis);
      }
    }

    test('a normal high plank validates', () {
      final t = setup();
      late AnalysisSnapshot s;
      for (var i = 0; i < 45; i++) {
        s = t.step(165);
      }
      expect(s.stage, WorkoutStage.tracking);
    });

    test('push-up reaching ~108° elbow is counted; validation shows per-check scores', () {
      final t = setup();
      final first = t.step(165);
      expect(first.postureChecks.map((c) => c.label), containsAll(['Arms extended', 'Straight body', 'Plank position']));
      for (var i = 0; i < 45; i++) {
        t.step(165);
      }
      pushup(t.step);
      pushup(t.step);
      expect(t.a.reps, 2);
    });

    test('reps still count when knees/ankles drop out of view', () {
      final t = setup();
      for (var i = 0; i < 45; i++) {
        t.step(165);
      }
      pushup(t.step, vis: 0.1);
      expect(t.a.reps, 1);
    });

    test('live signal shows the elbow angle and the next target', () {
      final t = setup();
      for (var i = 0; i < 45; i++) {
        t.step(165);
      }
      final s = t.step(150);
      expect(s.signal?.label, 'Elbow');
      expect(s.signal?.target, 'go below 110°');
    });
  });

  test('exercise name mapping covers exactly the tracked exercises', () {
    const expected = {
      'Squats': ExerciseType.squat,
      'Push-Ups': ExerciseType.pushup,
      'Lunges': ExerciseType.lunge,
      'Cross-Armed Sit-Ups': ExerciseType.situp,
      'cross-armed-sit-up': ExerciseType.situp,
      'Mountain Climbers': ExerciseType.mountainClimber,
      'Jumping Jacks': ExerciseType.jumpingJack,
      'Glute Bridges': ExerciseType.gluteBridge,
      'Pike Push-Ups': ExerciseType.pikePushup,
      'High Knees': ExerciseType.highKnees,
      'Leg Raises': ExerciseType.legRaise,
      'Arm Raises': ExerciseType.armRaise,
      'Lateral Raises': ExerciseType.lateralRaise,
      'Side Bends': ExerciseType.sideBend,
      'Sumo Squats': ExerciseType.sumoSquat,
      'Good Mornings': ExerciseType.goodMorning,
      'Elbow Circles (Seated)': ExerciseType.elbowCircle,
      'Squat to Overhead Reach': ExerciseType.squatReach,
      'Incline Push-Ups': ExerciseType.inclinePushup,
      'Diamond Push-Ups': ExerciseType.diamondPushup,
    };
    expected.forEach((name, type) => expect(exerciseTypeFromName(name), type, reason: name));
    for (final n in ['Bicep Curls', 'Plank', 'Deadlift', 'Shoulder Press', 'Tricep Dips']) {
      expect(exerciseTypeFromName(n), isNull, reason: n);
    }
  });

  group('Reference poses agree with the counting rules (every exercise)', () {
    /// Turns a stick-figure pose into a landmark frame (square 600x600 image,
    /// torso = 12 % of the frame; world units: torso = 0.5 m).
    PoseFrame fromPose(TargetPose pose, int ts) {
      final j = pose.joints();
      final nose = j[L.NOSE]!;
      final lms = List<PoseLandmark>.generate(33, (i) {
        var o = j[i];
        if (o == null) {
          if (i == L.LEFT_HEEL) o = j[L.LEFT_ANKLE];
          if (i == L.RIGHT_HEEL) o = j[L.RIGHT_ANKLE];
          o ??= nose; // face / hand points
        }
        return PoseLandmark(
          index: i, x: 0.5 + o.dx * 0.12, y: 0.45 + o.dy * 0.12, z: 0, visibility: 0.95,
          wx: o.dx * 0.5, wy: o.dy * 0.5, wz: 0,
        );
      });
      return PoseFrame(landmarks: lms, imageSize: const Size(600, 600), mirrored: false, timestampMs: ts, inferenceMs: 0);
    }

    for (final type in ExerciseType.values) {
      test('$type: start pose validates and one demo rep counts once', () {
        final a = ExerciseAnalyzer(type: type, targetReps: 5);
        final poses = a.poses;
        var ts = 1000;
        late AnalysisSnapshot s;
        void show(TargetPose p) => s = a.onFrame(fromPose(p, ts += _frameMs));

        for (var i = 0; i < 45; i++) {
          show(poses.demoStart);
        }
        expect(s.stage, WorkoutStage.tracking,
            reason: 'start pose should validate (score ${s.postureScore.round()}, feedback "${s.feedback}")');

        void move(TargetPose from, TargetPose to) {
          for (var i = 1; i <= 20; i++) {
            show(from.lerp(to, i / 20));
          }
        }

        move(poses.demoStart, poses.demoPeak);
        for (var i = 0; i < 4; i++) {
          show(poses.demoPeak);
        }
        move(poses.demoPeak, poses.demoStart);
        for (var i = 0; i < 8; i++) {
          show(poses.demoStart);
        }
        expect(a.reps, 1, reason: 'last feedback: "${s.feedback}"');
      });

      test('$type: ghost pose (camera view) passes the starting-posture check', () {
        final a = ExerciseAnalyzer(type: type, targetReps: 5);
        var ts = 1000;
        late AnalysisSnapshot s;
        for (var i = 0; i < 45; i++) {
          s = a.onFrame(fromPose(a.poses.ghost, ts += _frameMs));
        }
        expect(s.stage, WorkoutStage.tracking, reason: 'score ${s.postureScore.round()}, "${s.feedback}"');
      });
    }
  });

  test('squat to overhead reach: a squat without the reach counts but is marked incorrect', () {
    final a = ExerciseAnalyzer(type: ExerciseType.squatReach, targetReps: 5);
    final d = _Driver(a)..hold(178, 45);
    expect(d.last.stage, WorkoutStage.tracking);
    d.squat(); // arms stay down in squatFrame
    expect(a.reps, 0, reason: 'waits for the overhead reach');
    expect(d.last.feedback, contains('overhead'));
    d.hold(178, 50); // > 1.5 s without reaching
    expect(a.reps, 1);
    expect(a.correctReps, 0);
    expect(a.buildSummary().issueCounts.keys, contains('Reach your arms fully overhead as you stand'));
  });

  group('Inverted movements (start low, peak high)', () {
    test('glute-bridge style FSM counts low → high → low once', () {
      final m = RepStateMachine(ExerciseConfig.forType(ExerciseType.gluteBridge).rep);
      final events = <RepEvent>[];
      var ts = 0;
      for (final v in [
        for (var i = 0; i <= 20; i++) 135 + 43 * i / 20,
        for (var i = 0; i < 4; i++) 178.0,
        for (var i = 0; i <= 20; i++) 178 - 43 * i / 20,
        135.0, 135.0, 135.0,
      ]) {
        final e = m.update(v, ts += _frameMs);
        if (e != null) events.add(e);
      }
      expect(events.single.type, RepEventType.completed);
      expect(events.single.minAngle, closeTo(178, 0.5)); // reports the real peak angle
    });

    test('a half bridge is reported as insufficient depth', () {
      final m = RepStateMachine(ExerciseConfig.forType(ExerciseType.gluteBridge).rep);
      final events = <RepEvent>[];
      var ts = 0;
      for (final v in [
        for (var i = 0; i <= 15; i++) 135 + 25 * i / 15,
        for (var i = 0; i <= 15; i++) 160 - 25 * i / 15,
        135.0, 135.0,
      ]) {
        final e = m.update(v, ts += _frameMs);
        if (e != null) events.add(e);
      }
      expect(events.single.type, RepEventType.insufficientDepth);
    });
  });
}
