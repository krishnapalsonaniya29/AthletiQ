// AthletIQ - Data Models
// User, Exercise, Workout, Analytics models

// ─── User ──────────────────────────────────────────────────────────────────
class UserModel {
  final String id;
  final String name;
  final String email;
  final DateTime createdAt;
  final UserProfile? profile;

  UserModel({required this.id, required this.name, required this.email, required this.createdAt, this.profile});

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      createdAt: json['createdAt'] != null ? DateTime.parse(json['createdAt']) : DateTime.now(),
      profile: json['profile'] != null ? UserProfile.fromJson(json['profile']) : null,
    );
  }

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'email': email, 'createdAt': createdAt.toIso8601String()};
}

class UserProfile {
  final int? age;
  final double? weight;
  final double? height;

  UserProfile({this.age, this.weight, this.height});

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      age: json['age'] as int?,
      weight: (json['weight'] as num?)?.toDouble(),
      height: (json['height'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {'age': age, 'weight': weight, 'height': height};
}

// ─── Exercise ──────────────────────────────────────────────────────────────
class ExerciseModel {
  final String id;
  final String? datasetId;
  final String name;
  final String category;
  final String bodyPart;
  final List<String> targetMuscles;
  final String equipment;
  final List<String> instructions;
  final String? description;
  final String? imagePath;
  final String? gifPath;
  final bool isSupported;
  final String difficulty;

  ExerciseModel({
    required this.id, this.datasetId, required this.name, required this.category,
    required this.bodyPart, this.targetMuscles = const [], required this.equipment,
    this.instructions = const [], this.description, this.imagePath, this.gifPath,
    this.isSupported = false, this.difficulty = 'beginner',
  });

  factory ExerciseModel.fromJson(Map<String, dynamic> json) {
    List<String> parseList(dynamic v) {
      if (v is List) return v.map((e) => e.toString()).toList();
      if (v is String) {
        try { return (List<dynamic>.from(List.from(v as dynamic))).map((e) => e.toString()).toList(); } catch (_) {}
      }
      return [];
    }
    return ExerciseModel(
      id: json['id'] ?? '', datasetId: json['datasetId'],
      name: json['name'] ?? '', category: json['category'] ?? '',
      bodyPart: json['bodyPart'] ?? json['body_part'] ?? '',
      targetMuscles: parseList(json['targetMuscles'] ?? json['target_muscles']),
      equipment: json['equipment'] ?? 'body weight',
      instructions: parseList(json['instructions']),
      description: json['description'],
      imagePath: json['imagePath'] ?? json['image_path'],
      gifPath: json['gifPath'] ?? json['gif_path'],
      isSupported: json['isSupported'] ?? json['is_supported'] ?? false,
      difficulty: json['difficulty'] ?? 'beginner',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'category': category, 'bodyPart': bodyPart,
    'targetMuscles': targetMuscles, 'equipment': equipment,
    'instructions': instructions, 'isSupported': isSupported,
  };
}

// ─── Workout ───────────────────────────────────────────────────────────────
class WorkoutSession {
  final String? id;
  final String? exerciseId;
  final int targetReps;
  final int completedReps;
  final int correctReps;
  final int incorrectReps;
  final double averageFormAccuracy;
  final int durationSeconds;
  final DateTime startedAt;
  final DateTime? completedAt;
  final String sessionStatus;
  final String? exerciseName;
  final String? exerciseCategory;
  final List<SessionMetric> metrics;
  final List<SessionFeedback> feedback;

  WorkoutSession({
    this.id, this.exerciseId, required this.targetReps,
    this.completedReps = 0, this.correctReps = 0, this.incorrectReps = 0,
    this.averageFormAccuracy = 0, this.durationSeconds = 0,
    required this.startedAt, this.completedAt, this.sessionStatus = 'completed',
    this.exerciseName, this.exerciseCategory,
    this.metrics = const [], this.feedback = const [],
  });

  factory WorkoutSession.fromJson(Map<String, dynamic> json) {
    final exercise = json['exercise'] as Map<String, dynamic>?;
    return WorkoutSession(
      id: json['id'], exerciseId: json['exerciseId'] ?? json['exercise_id'],
      targetReps: json['targetReps'] ?? json['target_reps'] ?? 0,
      completedReps: json['completedReps'] ?? json['completed_reps'] ?? 0,
      correctReps: json['correctReps'] ?? json['correct_reps'] ?? 0,
      incorrectReps: json['incorrectReps'] ?? json['incorrect_reps'] ?? 0,
      averageFormAccuracy: (json['averageFormAccuracy'] ?? json['average_form_accuracy'] ?? 0).toDouble(),
      durationSeconds: json['durationSeconds'] ?? json['duration_seconds'] ?? 0,
      startedAt: DateTime.parse(json['startedAt'] ?? json['started_at'] ?? DateTime.now().toIso8601String()),
      completedAt: json['completedAt'] != null ? DateTime.parse(json['completedAt']) : null,
      sessionStatus: json['sessionStatus'] ?? json['session_status'] ?? 'completed',
      exerciseName: exercise?['name'] ?? json['exerciseName'],
      exerciseCategory: exercise?['category'] ?? json['exerciseCategory'],
      metrics: (json['metrics'] as List?)?.map((m) => SessionMetric.fromJson(m)).toList() ?? [],
      feedback: (json['feedback'] as List?)?.map((f) => SessionFeedback.fromJson(f)).toList() ?? [],
    );
  }

  Map<String, dynamic> toJson() => {
    'exerciseId': exerciseId, 'targetReps': targetReps, 'completedReps': completedReps,
    'correctReps': correctReps, 'incorrectReps': incorrectReps,
    'averageFormAccuracy': averageFormAccuracy, 'durationSeconds': durationSeconds,
    'startedAt': startedAt.toIso8601String(),
    'completedAt': completedAt?.toIso8601String(),
    'sessionStatus': sessionStatus,
    'metrics': metrics.map((m) => m.toJson()).toList(),
    'feedback': feedback.map((f) => f.toJson()).toList(),
  };
}

class SessionMetric {
  final String metricName;
  final double metricValue;
  SessionMetric({required this.metricName, required this.metricValue});
  factory SessionMetric.fromJson(Map<String, dynamic> json) => SessionMetric(
    metricName: json['metricName'] ?? json['metric_name'] ?? '', metricValue: (json['metricValue'] ?? json['metric_value'] ?? 0).toDouble(),
  );
  Map<String, dynamic> toJson() => {'metricName': metricName, 'metricValue': metricValue};
}

class SessionFeedback {
  final String feedbackType;
  final String feedbackMessage;
  SessionFeedback({required this.feedbackType, required this.feedbackMessage});
  factory SessionFeedback.fromJson(Map<String, dynamic> json) => SessionFeedback(
    feedbackType: json['feedbackType'] ?? json['feedback_type'] ?? '',
    feedbackMessage: json['feedbackMessage'] ?? json['feedback_message'] ?? '',
  );
  Map<String, dynamic> toJson() => {'feedbackType': feedbackType, 'feedbackMessage': feedbackMessage};
}

// ─── Analytics ─────────────────────────────────────────────────────────────
class OverviewAnalytics {
  final int totalWorkouts;
  final int totalReps;
  final int totalDurationSeconds;
  final double averageFormAccuracy;
  OverviewAnalytics({required this.totalWorkouts, required this.totalReps, required this.totalDurationSeconds, required this.averageFormAccuracy});
  factory OverviewAnalytics.fromJson(Map<String, dynamic> json) => OverviewAnalytics(
    totalWorkouts: json['totalWorkouts'] ?? 0, totalReps: json['totalReps'] ?? 0,
    totalDurationSeconds: json['totalDurationSeconds'] ?? 0,
    averageFormAccuracy: (json['averageFormAccuracy'] ?? 0).toDouble(),
  );
}

class WeeklyAnalytics {
  final String date;
  final int workouts;
  final int reps;
  final double averageFormAccuracy;
  final int durationSeconds;
  WeeklyAnalytics({required this.date, required this.workouts, required this.reps, required this.averageFormAccuracy, required this.durationSeconds});
  factory WeeklyAnalytics.fromJson(Map<String, dynamic> json) => WeeklyAnalytics(
    date: json['date'] ?? '', workouts: json['workouts'] ?? 0, reps: json['reps'] ?? 0,
    averageFormAccuracy: (json['averageFormAccuracy'] ?? 0).toDouble(),
    durationSeconds: json['durationSeconds'] ?? 0,
  );
}
