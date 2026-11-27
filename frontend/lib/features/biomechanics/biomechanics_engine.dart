// lib/features/biomechanics/biomechanics_engine.dart

import 'dart:math' as math;

import '../pose_detection/models/pose_landmark.dart';
import 'exercise_analyzer.dart';

/// Pure-static engine for computing biomechanical metrics from raw landmarks.
///
/// All angle calculations operate on 3-D coordinates supplied by MediaPipe's
/// BlazePose GHUM 3-D Full model, so the results are more accurate than
/// 2-D-only approaches.
class BiomechanicsEngine {
  BiomechanicsEngine._(); // prevent instantiation

  // ─── Core angle calculation ───────────────────────────────────────────────

  /// Returns the angle (degrees) at vertex [b] formed by the ray b→a and b→c.
  ///
  /// Uses the dot-product form of the law of cosines so it handles any
  /// triangle, degenerate or not, without division-by-zero panics.
  static double calculateAngle(
    PoseLandmark a,
    PoseLandmark b,
    PoseLandmark c,
  ) {
    // Vectors from B to A and from B to C.
    final double bax = a.x - b.x;
    final double bay = a.y - b.y;
    final double baz = a.z - b.z;

    final double bcx = c.x - b.x;
    final double bcy = c.y - b.y;
    final double bcz = c.z - b.z;

    final double dot = bax * bcx + bay * bcy + baz * bcz;
    final double magBA = math.sqrt(bax * bax + bay * bay + baz * baz);
    final double magBC = math.sqrt(bcx * bcx + bcy * bcy + bcz * bcz);

    if (magBA < 1e-9 || magBC < 1e-9) return 0.0;

    // Clamp to [-1, 1] to guard against floating-point drift.
    final double cosAngle = (dot / (magBA * magBC)).clamp(-1.0, 1.0);
    return math.acos(cosAngle) * (180.0 / math.pi);
  }

  // ─── Convenience joint-angle accessors ───────────────────────────────────

  /// Knee angle: hip → knee → ankle.
  static double? getKneeAngle(List<PoseLandmark> landmarks, bool isLeft) {
    final int hip = isLeft ? PoseLandmark.LEFT_HIP : PoseLandmark.RIGHT_HIP;
    final int knee = isLeft ? PoseLandmark.LEFT_KNEE : PoseLandmark.RIGHT_KNEE;
    final int ankle =
        isLeft ? PoseLandmark.LEFT_ANKLE : PoseLandmark.RIGHT_ANKLE;
    if (!validateLandmarks(landmarks, [hip, knee, ankle])) return null;
    return calculateAngle(
      landmarks[hip],
      landmarks[knee],
      landmarks[ankle],
    );
  }

  /// Hip angle: shoulder → hip → knee.
  static double? getHipAngle(List<PoseLandmark> landmarks, bool isLeft) {
    final int shoulder =
        isLeft ? PoseLandmark.LEFT_SHOULDER : PoseLandmark.RIGHT_SHOULDER;
    final int hip = isLeft ? PoseLandmark.LEFT_HIP : PoseLandmark.RIGHT_HIP;
    final int knee = isLeft ? PoseLandmark.LEFT_KNEE : PoseLandmark.RIGHT_KNEE;
    if (!validateLandmarks(landmarks, [shoulder, hip, knee])) return null;
    return calculateAngle(
      landmarks[shoulder],
      landmarks[hip],
      landmarks[knee],
    );
  }

  /// Elbow angle: shoulder → elbow → wrist.
  static double? getElbowAngle(List<PoseLandmark> landmarks, bool isLeft) {
    final int shoulder =
        isLeft ? PoseLandmark.LEFT_SHOULDER : PoseLandmark.RIGHT_SHOULDER;
    final int elbow =
        isLeft ? PoseLandmark.LEFT_ELBOW : PoseLandmark.RIGHT_ELBOW;
    final int wrist =
        isLeft ? PoseLandmark.LEFT_WRIST : PoseLandmark.RIGHT_WRIST;
    if (!validateLandmarks(landmarks, [shoulder, elbow, wrist])) return null;
    return calculateAngle(
      landmarks[shoulder],
      landmarks[elbow],
      landmarks[wrist],
    );
  }

  /// Shoulder angle: elbow → shoulder → hip.
  static double? getShoulderAngle(List<PoseLandmark> landmarks, bool isLeft) {
    final int elbow =
        isLeft ? PoseLandmark.LEFT_ELBOW : PoseLandmark.RIGHT_ELBOW;
    final int shoulder =
        isLeft ? PoseLandmark.LEFT_SHOULDER : PoseLandmark.RIGHT_SHOULDER;
    final int hip = isLeft ? PoseLandmark.LEFT_HIP : PoseLandmark.RIGHT_HIP;
    if (!validateLandmarks(landmarks, [elbow, shoulder, hip])) return null;
    return calculateAngle(
      landmarks[elbow],
      landmarks[shoulder],
      landmarks[hip],
    );
  }

  // ─── Landmark validation ──────────────────────────────────────────────────

  /// Returns true if [landmarks] contains all [indices] with reliable scores.
  static bool validateLandmarks(
    List<PoseLandmark> landmarks,
    List<int> indices,
  ) {
    if (landmarks.length < 33) return false;
    for (final i in indices) {
      if (i < 0 || i >= landmarks.length) return false;
      if (!landmarks[i].isReliable) return false;
    }
    return true;
  }

  // ─── Body alignment score (push-up plank) ────────────────────────────────

  /// Computes a 0-100 body-alignment score for the plank position.
  ///
  /// A perfect plank has the shoulder, hip, and ankle on a straight line.
  /// We average the left-side and right-side scores.
  static double getBodyAlignmentScore(List<PoseLandmark> landmarks) {
    if (landmarks.length < 33) return 0.0;

    double totalScore = 0.0;
    int validSides = 0;

    for (final isLeft in [true, false]) {
      final int shoulderIdx =
          isLeft ? PoseLandmark.LEFT_SHOULDER : PoseLandmark.RIGHT_SHOULDER;
      final int hipIdx =
          isLeft ? PoseLandmark.LEFT_HIP : PoseLandmark.RIGHT_HIP;
      final int ankleIdx =
          isLeft ? PoseLandmark.LEFT_ANKLE : PoseLandmark.RIGHT_ANKLE;

      if (!validateLandmarks(landmarks, [shoulderIdx, hipIdx, ankleIdx])) {
        continue;
      }

      // The angle at the hip (shoulder→hip→ankle) should be close to 180°
      // for a perfect plank.
      final double angle = calculateAngle(
        landmarks[shoulderIdx],
        landmarks[hipIdx],
        landmarks[ankleIdx],
      );

      // Map: 180° → 100, 90° → 0 (linear, clamped).
      final double score = ((angle - 90.0) / 90.0 * 100.0).clamp(0.0, 100.0);
      totalScore += score;
      validSides++;
    }

    return validSides == 0 ? 0.0 : totalScore / validSides;
  }

  // ─── Posture matching score ───────────────────────────────────────────────

  /// Returns 0-100 indicating how well [landmarks] match the starting posture
  /// for [exercise].  Used during the validation phase before rep-counting
  /// begins.
  static double calculatePostureMatchScore(
    List<PoseLandmark> landmarks,
    ExerciseType exercise,
  ) {
    if (landmarks.length < 33) return 0.0;

    switch (exercise) {
      case ExerciseType.squat:
        return _squatStartScore(landmarks);
      case ExerciseType.pushup:
        return _pushupStartScore(landmarks);
      case ExerciseType.bicepCurl:
        return _bicepCurlStartScore(landmarks);
      case ExerciseType.lunge:
        return _lungeStartScore(landmarks);
    }
  }

  // Standing upright: both knee angles > 160° and both hip angles > 150°.
  static double _squatStartScore(List<PoseLandmark> landmarks) {
    final scores = <double>[];

    for (final isLeft in [true, false]) {
      final knee = getKneeAngle(landmarks, isLeft);
      final hip = getHipAngle(landmarks, isLeft);
      if (knee != null) {
        scores.add((knee / 160.0 * 100.0).clamp(0.0, 100.0));
      }
      if (hip != null) {
        scores.add((hip / 150.0 * 100.0).clamp(0.0, 100.0));
      }
    }

    if (scores.isEmpty) return 0.0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  // Plank: both elbows > 150° (arms extended), body alignment > 70.
  static double _pushupStartScore(List<PoseLandmark> landmarks) {
    final alignScore = getBodyAlignmentScore(landmarks);
    final scores = <double>[alignScore];

    for (final isLeft in [true, false]) {
      final elbow = getElbowAngle(landmarks, isLeft);
      if (elbow != null) {
        scores.add((elbow / 160.0 * 100.0).clamp(0.0, 100.0));
      }
    }

    return scores.reduce((a, b) => a + b) / scores.length;
  }

  // Standing with arms at sides: both elbows > 150°.
  static double _bicepCurlStartScore(List<PoseLandmark> landmarks) {
    final scores = <double>[];

    for (final isLeft in [true, false]) {
      final elbow = getElbowAngle(landmarks, isLeft);
      if (elbow != null) {
        scores.add((elbow / 150.0 * 100.0).clamp(0.0, 100.0));
      }
    }

    if (scores.isEmpty) return 0.0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  // Standing upright (same as squat start).
  static double _lungeStartScore(List<PoseLandmark> landmarks) =>
      _squatStartScore(landmarks);

  // ─── Angle smoothing ──────────────────────────────────────────────────────

  /// Applies a simple moving-average filter to [newAngle] using [history].
  ///
  /// Appends [newAngle] to [history], trims to [windowSize], and returns the
  /// average.  Mutates [history] in-place.
  static double smoothAngle(
    double newAngle,
    List<double> history, {
    int windowSize = 5,
  }) {
    history.add(newAngle);
    if (history.length > windowSize) {
      history.removeAt(0);
    }
    final sum = history.fold<double>(0.0, (acc, v) => acc + v);
    return sum / history.length;
  }

  // ─── Utility helpers ──────────────────────────────────────────────────────

  /// Linear interpolation between [a] and [b] by factor [t] ∈ [0, 1].
  static double lerp(double a, double b, double t) => a + (b - a) * t.clamp(0.0, 1.0);

  /// Maps [value] from [inMin..inMax] to [outMin..outMax], clamped.
  static double mapRange(
    double value,
    double inMin,
    double inMax,
    double outMin,
    double outMax,
  ) {
    if (inMax == inMin) return outMin;
    final t = (value - inMin) / (inMax - inMin);
    return lerp(outMin, outMax, t);
  }

  /// Euclidean distance between two landmarks in 3-D space (normalised units).
  static double distance3D(PoseLandmark a, PoseLandmark b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    final dz = a.z - b.z;
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }
}
