// AthletIQ - Unit Tests for Biomechanical Analysis & Repetition Counting
import 'package:flutter_test/flutter_test.dart';
import 'package:athletiq/features/pose_detection/models/pose_landmark.dart';
import 'package:athletiq/features/biomechanics/biomechanics_engine.dart';
import 'package:athletiq/features/biomechanics/exercise_analyzer.dart';

void main() {
  group('BiomechanicsEngine Angle Calculation', () {
    test('calculateAngle computes accurate right angle (90 degrees)', () {
      // Vertex B is at (0, 0, 0), A is at (0, 1, 0), C is at (1, 0, 0)
      final a = PoseLandmark(index: 1, x: 0, y: 1, z: 0, visibility: 0.9);
      final b = PoseLandmark(index: 2, x: 0, y: 0, z: 0, visibility: 0.9);
      final c = PoseLandmark(index: 3, x: 1, y: 0, z: 0, visibility: 0.9);

      final angle = BiomechanicsEngine.calculateAngle(a, b, c);
      expect(angle, closeTo(90.0, 0.001));
    });

    test('calculateAngle computes accurate straight line (180 degrees)', () {
      final a = PoseLandmark(index: 1, x: 0, y: 1, z: 0, visibility: 0.9);
      final b = PoseLandmark(index: 2, x: 0, y: 0, z: 0, visibility: 0.9);
      final c = PoseLandmark(index: 3, x: 0, y: -1, z: 0, visibility: 0.9);

      final angle = BiomechanicsEngine.calculateAngle(a, b, c);
      expect(angle, closeTo(180.0, 0.001));
    });

    test('calculateAngle computes 45 degrees angle', () {
      final a = PoseLandmark(index: 1, x: 0, y: 1, z: 0, visibility: 0.9);
      final b = PoseLandmark(index: 2, x: 0, y: 0, z: 0, visibility: 0.9);
      final c = PoseLandmark(index: 3, x: 1, y: 1, z: 0, visibility: 0.9);

      final angle = BiomechanicsEngine.calculateAngle(a, b, c);
      expect(angle, closeTo(45.0, 0.001));
    });

    test('validateLandmarks returns false when landmark has low confidence', () {
      final landmarks = List.generate(
        33,
        (i) => PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0.0, visibility: i == 25 ? 0.3 : 0.9),
      );

      final valid = BiomechanicsEngine.validateLandmarks(landmarks, [23, 25, 27]);
      expect(valid, isFalse);
    });

    test('validateLandmarks returns true when all required landmarks are reliable', () {
      final landmarks = List.generate(
        33,
        (i) => PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0.0, visibility: 0.9),
      );

      final valid = BiomechanicsEngine.validateLandmarks(landmarks, [23, 25, 27]);
      expect(valid, isTrue);
    });

    test('smoothAngle computes moving average correctly', () {
      final history = <double>[];
      expect(BiomechanicsEngine.smoothAngle(100.0, history, windowSize: 3), 100.0);
      expect(BiomechanicsEngine.smoothAngle(110.0, history, windowSize: 3), 105.0);
      expect(BiomechanicsEngine.smoothAngle(120.0, history, windowSize: 3), 110.0);
      // Window size is 3, so first value (100) is dropped: (110 + 120 + 130) / 3 = 120
      expect(BiomechanicsEngine.smoothAngle(130.0, history, windowSize: 3), 120.0);
    });
  });

  group('ExerciseAnalyzer Squat State Machine & Repetition Counting', () {
    List<PoseLandmark> createPoseWithKneeAngle(double kneeAngle) {
      // In standing position (knee 180): hip(0, 0), knee(0, 1), ankle(0, 2)
      // When knee bends, ankle moves
      return List.generate(33, (i) {
        if (i == PoseLandmark.LEFT_HIP || i == PoseLandmark.RIGHT_HIP) {
          return PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0, visibility: 0.95);
        }
        if (i == PoseLandmark.LEFT_KNEE || i == PoseLandmark.RIGHT_KNEE) {
          return PoseLandmark(index: i, x: 0.5, y: 0.75, z: 0, visibility: 0.95);
        }
        if (i == PoseLandmark.LEFT_ANKLE || i == PoseLandmark.RIGHT_ANKLE) {
          // Approximate position to get given knee angle
          if (kneeAngle <= 100.0) {
            // Squat bottom: deep bend
            return PoseLandmark(index: i, x: 0.65, y: 0.76, z: 0, visibility: 0.95);
          } else {
            // Standing: straight leg
            return PoseLandmark(index: i, x: 0.5, y: 1.0, z: 0, visibility: 0.95);
          }
        }
        return PoseLandmark(index: i, x: 0.5, y: 0.5, z: 0, visibility: 0.95);
      });
    }

    test('Squat starts in posture validation and progresses to ready after 30 stable frames', () {
      final analyzer = ExerciseAnalyzer(exerciseType: ExerciseType.squat);
      final standingPose = createPoseWithKneeAngle(180.0);

      // Feed frames
      ExerciseAnalysisResult result = ExerciseAnalysisResult.initializing();
      for (int i = 0; i < 35; i++) {
        result = analyzer.analyze(standingPose);
      }

      expect(analyzer.isPostureValidated, isTrue);
      expect(result.isPostureValid, isTrue);
    });
  });

  group('PoseLandmark Model', () {
    test('PoseLandmark parses correctly from JSON map', () {
      final json = {
        'x': 0.456,
        'y': 0.789,
        'z': -0.123,
        'visibility': 0.88,
        'presence': 0.95,
      };

      final lm = PoseLandmark.fromJson(json, 11);
      expect(lm.index, 11);
      expect(lm.name, 'Left Shoulder');
      expect(lm.x, 0.456);
      expect(lm.y, 0.789);
      expect(lm.z, -0.123);
      expect(lm.visibility, 0.88);
      expect(lm.isReliable, isTrue);
    });
  });
}
