// AthletIQ - Unit Tests for Models Serialization
import 'package:flutter_test/flutter_test.dart';
import 'package:athletiq/data/models/models.dart';

void main() {
  group('UserModel Serialization', () {
    test('UserModel serializes and deserializes correctly', () {
      final json = {
        'id': 'user-123',
        'name': 'Athlete John',
        'email': 'john@athletiq.com',
        'createdAt': '2026-11-26T10:00:00.000Z',
        'profile': {
          'age': 25,
          'weight': 75.5,
          'height': 180.0,
        },
      };

      final user = UserModel.fromJson(json);
      expect(user.id, 'user-123');
      expect(user.name, 'Athlete John');
      expect(user.email, 'john@athletiq.com');
      expect(user.profile?.age, 25);
      expect(user.profile?.weight, 75.5);
      expect(user.profile?.height, 180.0);

      final userMap = user.toJson();
      expect(userMap['name'], 'Athlete John');
      expect(userMap['email'], 'john@athletiq.com');
    });
  });

  group('ExerciseModel Serialization', () {
    test('ExerciseModel handles JSON arrays and fields correctly', () {
      final json = {
        'id': 'sq-001',
        'name': 'Squats',
        'category': 'strength',
        'bodyPart': 'upper legs',
        'targetMuscles': ['quadriceps', 'glutes', 'hamstrings'],
        'equipment': 'body weight',
        'instructions': ['Stand straight', 'Lower hips', 'Return to standing'],
        'isSupported': true,
        'difficulty': 'beginner',
      };

      final ex = ExerciseModel.fromJson(json);
      expect(ex.id, 'sq-001');
      expect(ex.name, 'Squats');
      expect(ex.isSupported, isTrue);
      expect(ex.targetMuscles.length, 3);
      expect(ex.instructions.length, 3);
    });
  });

  group('WorkoutSession Model Serialization', () {
    test('WorkoutSession serializes correctly with metrics and feedback', () {
      final session = WorkoutSession(
        exerciseId: 'sq-001',
        targetReps: 15,
        completedReps: 15,
        correctReps: 14,
        averageFormAccuracy: 88.5,
        durationSeconds: 90,
        startedAt: DateTime.parse('2026-11-26T10:00:00.000Z'),
        completedAt: DateTime.parse('2026-11-26T10:01:30.000Z'),
        sessionStatus: 'completed',
        metrics: [
          SessionMetric(metricName: 'max_knee_angle', metricValue: 92.0),
        ],
        feedback: [
          SessionFeedback(feedbackType: 'posture_tip', feedbackMessage: 'Keep knees aligned'),
        ],
      );

      final json = session.toJson();
      expect(json['targetReps'], 15);
      expect(json['completedReps'], 15);
      expect(json['correctReps'], 14);
      expect(json['averageFormAccuracy'], 88.5);
      expect((json['metrics'] as List).length, 1);
      expect((json['feedback'] as List).length, 1);
    });
  });
}
