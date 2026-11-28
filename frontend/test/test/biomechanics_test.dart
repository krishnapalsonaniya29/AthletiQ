// AthletIQ - Unit Tests for Biomechanical Analysis
// (Ported to the current BiomechanicsEngine / PoseLandmark API. Rep-counting
// and posture-validation tests live in test/biomechanics_test.dart.)
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:athletiq/features/pose_detection/models/pose_landmark.dart';
import 'package:athletiq/features/biomechanics/biomechanics_engine.dart';

PoseFrame _frame(List<PoseLandmark> l) =>
    PoseFrame(landmarks: l, imageSize: const Size(480, 640), mirrored: false, timestampMs: 0, inferenceMs: 0);

void main() {
  group('BiomechanicsEngine Angle Calculation', () {
    test('computes accurate right angle (90 degrees)', () {
      expect(BiomechanicsEngine.angle(const Vec3(0, 1, 0), const Vec3(0, 0, 0), const Vec3(1, 0, 0)),
          closeTo(90.0, 0.001));
    });

    test('computes accurate straight line (180 degrees)', () {
      expect(BiomechanicsEngine.angle(const Vec3(0, 1, 0), const Vec3(0, 0, 0), const Vec3(0, -1, 0)),
          closeTo(180.0, 0.001));
    });

    test('computes 45 degrees angle', () {
      expect(BiomechanicsEngine.angle(const Vec3(0, 1, 0), const Vec3(0, 0, 0), const Vec3(1, 1, 0)),
          closeTo(45.0, 0.001));
    });

    test('reliable() is false when a landmark has low confidence', () {
      final landmarks = List.generate(
        33,
        (i) => PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0.0, visibility: i == 25 ? 0.3 : 0.9),
      );
      expect(BiomechanicsEngine.reliable(_frame(landmarks), [23, 25, 27]), isFalse);
    });

    test('reliable() is true when all required landmarks are reliable', () {
      final landmarks = List.generate(
        33,
        (i) => PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0.0, visibility: 0.9),
      );
      expect(BiomechanicsEngine.reliable(_frame(landmarks), [23, 25, 27]), isTrue);
    });

    test('EmaSmoother smooths and resets after a gap', () {
      final s = EmaSmoother(alpha: 0.5, resetAfterMs: 500);
      expect(s.smooth('k', 100, 0), 100.0);
      expect(s.smooth('k', 110, 33), 105.0);
      expect(s.smooth('k', 120, 66), 112.5);
      // After a long gap the old value is discarded.
      expect(s.smooth('k', 40, 2000), 40.0);
    });
  });

  group('PoseLandmark Model', () {
    test('parses the compact native payload', () {
      final norm = Float64List(33 * 5);
      final world = Float64List(33 * 3);
      norm.setAll(11 * 5, [0.456, 0.789, -0.123, 0.88, 0.95]);
      world.setAll(11 * 3, [0.1, -0.4, 0.05]);

      final lm = parseLandmarkArrays(norm, world)[11];
      expect(lm.index, 11);
      expect(lm.name, 'Left Shoulder');
      expect(lm.x, 0.456);
      expect(lm.y, 0.789);
      expect(lm.z, -0.123);
      expect(lm.visibility, 0.88);
      expect(lm.presence, 0.95);
      expect(lm.wy, -0.4);
      expect(lm.isReliable, isTrue);
    });
  });
}
