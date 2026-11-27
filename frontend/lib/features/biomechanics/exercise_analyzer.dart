// lib/features/biomechanics/exercise_analyzer.dart

import 'package:flutter/foundation.dart';

import '../pose_detection/models/pose_landmark.dart';
import 'biomechanics_engine.dart';

// ─── Enumerations ─────────────────────────────────────────────────────────────

enum ExerciseType { squat, pushup, bicepCurl, lunge }

enum ExercisePhase {
  // Squat
  squatStanding,
  squatDescending,
  squatBottom,
  squatAscending,
  // Push-up
  pushupPlank,
  pushupDescending,
  pushupBottom,
  pushupAscending,
  // Bicep curl
  curlExtended,
  curlCurling,
  curlContracted,
  curlReturning,
  // Lunge
  lungeStanding,
  lungeDescending,
  lungeBottom,
  lungeReturning,
  // Common
  initializing,
  postureValidating,
  complete,
}

// ─── Result type ──────────────────────────────────────────────────────────────

@immutable
class ExerciseAnalysisResult {
  final int repCount;
  final ExercisePhase currentPhase;
  final double formAccuracy; // 0–100
  final List<String> feedbackMessages;
  final bool isPostureValid;
  final double postureMatchScore; // 0–100
  final Map<String, double> jointAngles;

  const ExerciseAnalysisResult({
    required this.repCount,
    required this.currentPhase,
    required this.formAccuracy,
    required this.feedbackMessages,
    required this.isPostureValid,
    required this.postureMatchScore,
    required this.jointAngles,
  });

  ExerciseAnalysisResult copyWith({
    int? repCount,
    ExercisePhase? currentPhase,
    double? formAccuracy,
    List<String>? feedbackMessages,
    bool? isPostureValid,
    double? postureMatchScore,
    Map<String, double>? jointAngles,
  }) {
    return ExerciseAnalysisResult(
      repCount: repCount ?? this.repCount,
      currentPhase: currentPhase ?? this.currentPhase,
      formAccuracy: formAccuracy ?? this.formAccuracy,
      feedbackMessages: feedbackMessages ?? this.feedbackMessages,
      isPostureValid: isPostureValid ?? this.isPostureValid,
      postureMatchScore: postureMatchScore ?? this.postureMatchScore,
      jointAngles: jointAngles ?? this.jointAngles,
    );
  }

  static ExerciseAnalysisResult initializing() => const ExerciseAnalysisResult(
        repCount: 0,
        currentPhase: ExercisePhase.initializing,
        formAccuracy: 0,
        feedbackMessages: ['Initializing…'],
        isPostureValid: false,
        postureMatchScore: 0,
        jointAngles: {},
      );
}

// ─── Thresholds ───────────────────────────────────────────────────────────────

class _SquatThresholds {
  static const double standingKnee = 160.0; // degrees
  static const double bottomKnee = 100.0;
  static const double standingHip = 150.0;
  static const double bottomHip = 100.0;
}

class _PushupThresholds {
  static const double elbowExtended = 155.0;
  static const double elbowBottom = 90.0;
}

class _CurlThresholds {
  static const double extended = 150.0;
  static const double contracted = 50.0;
}

class _LungeThresholds {
  static const double standing = 160.0;
  static const double bottom = 100.0;
}

// ─── Analyser ─────────────────────────────────────────────────────────────────

class ExerciseAnalyzer {
  ExerciseAnalyzer({required this.exerciseType});

  final ExerciseType exerciseType;

  int _repCount = 0;
  ExercisePhase _currentPhase = ExercisePhase.initializing;
  final List<double> _repAccuracies = [];

  // Per-joint angle histories for smoothing.
  final List<double> _kneeAngleHistoryL = [];
  final List<double> _kneeAngleHistoryR = [];
  final List<double> _elbowAngleHistoryL = [];
  final List<double> _elbowAngleHistoryR = [];

  double _postureMatchScore = 0.0;
  bool _postureValidated = false;
  int _postureValidFrames = 0;

  // Form accumulator for the current rep.
  final List<double> _currentRepFormSamples = [];

  static const int _postureValidationFrames = 30; // ~1 s at 30 fps
  static const double _postureThreshold = 75.0;

  // ─── Public API ────────────────────────────────────────────────────────────

  int get repCount => _repCount;
  bool get isPostureValidated => _postureValidated;

  double get averageFormAccuracy {
    if (_repAccuracies.isEmpty) return 0.0;
    return _repAccuracies.reduce((a, b) => a + b) / _repAccuracies.length;
  }

  /// Main entry point.  Call once per camera frame.
  ExerciseAnalysisResult analyze(List<PoseLandmark> landmarks) {
    if (landmarks.length < 33) {
      return ExerciseAnalysisResult.initializing();
    }

    // ── Posture validation phase ──
    if (!_postureValidated) {
      return _runPostureValidation(landmarks);
    }

    // ── Exercise-specific analysis ──
    switch (exerciseType) {
      case ExerciseType.squat:
        return _analyzeSquat(landmarks);
      case ExerciseType.pushup:
        return _analyzePushup(landmarks);
      case ExerciseType.bicepCurl:
        return _analyzeBicepCurl(landmarks);
      case ExerciseType.lunge:
        return _analyzeLunge(landmarks);
    }
  }

  void reset() {
    _repCount = 0;
    _currentPhase = ExercisePhase.initializing;
    _repAccuracies.clear();
    _kneeAngleHistoryL.clear();
    _kneeAngleHistoryR.clear();
    _elbowAngleHistoryL.clear();
    _elbowAngleHistoryR.clear();
    _postureMatchScore = 0.0;
    _postureValidated = false;
    _postureValidFrames = 0;
    _currentRepFormSamples.clear();
  }

  // ─── Posture validation ────────────────────────────────────────────────────

  ExerciseAnalysisResult _runPostureValidation(List<PoseLandmark> landmarks) {
    _postureMatchScore = BiomechanicsEngine.calculatePostureMatchScore(
      landmarks,
      exerciseType,
    );

    if (_postureMatchScore >= _postureThreshold) {
      _postureValidFrames++;
    } else {
      _postureValidFrames = (_postureValidFrames - 1).clamp(0, _postureValidationFrames);
    }

    if (_postureValidFrames >= _postureValidationFrames) {
      _postureValidated = true;
      _currentPhase = _initialPhaseForExercise();
    }

    return ExerciseAnalysisResult(
      repCount: 0,
      currentPhase: ExercisePhase.postureValidating,
      formAccuracy: _postureMatchScore,
      feedbackMessages: _postureValidationFeedback(_postureMatchScore),
      isPostureValid: _postureValidated,
      postureMatchScore: _postureMatchScore,
      jointAngles: _collectAngles(landmarks),
    );
  }

  ExercisePhase _initialPhaseForExercise() {
    switch (exerciseType) {
      case ExerciseType.squat:
        return ExercisePhase.squatStanding;
      case ExerciseType.pushup:
        return ExercisePhase.pushupPlank;
      case ExerciseType.bicepCurl:
        return ExercisePhase.curlExtended;
      case ExerciseType.lunge:
        return ExercisePhase.lungeStanding;
    }
  }

  List<String> _postureValidationFeedback(double score) {
    if (score >= _postureThreshold) {
      return ['Great! Hold this position…'];
    }
    switch (exerciseType) {
      case ExerciseType.squat:
        return ['Stand straight with feet shoulder-width apart'];
      case ExerciseType.pushup:
        return ['Get into a plank position, arms extended'];
      case ExerciseType.bicepCurl:
        return ['Stand upright, arms extended at your sides'];
      case ExerciseType.lunge:
        return ['Stand straight, feet together'];
    }
  }

  // ─── Squat FSM ────────────────────────────────────────────────────────────

  ExerciseAnalysisResult _analyzeSquat(List<PoseLandmark> landmarks) {
    final feedback = <String>[];
    final angles = _collectAngles(landmarks);

    final rawKneeL = BiomechanicsEngine.getKneeAngle(landmarks, true);
    final rawKneeR = BiomechanicsEngine.getKneeAngle(landmarks, false);

    if (rawKneeL == null && rawKneeR == null) {
      return _buildResult(
        ExercisePhase.squatStanding,
        0.0,
        ['Cannot detect legs. Ensure full body is visible.'],
        angles,
      );
    }

    final kneeL = rawKneeL != null
        ? BiomechanicsEngine.smoothAngle(rawKneeL, _kneeAngleHistoryL)
        : 180.0;
    final kneeR = rawKneeR != null
        ? BiomechanicsEngine.smoothAngle(rawKneeR, _kneeAngleHistoryR)
        : 180.0;
    final kneeAvg = (kneeL + kneeR) / 2.0;

    // Form scoring: penalise asymmetry and depth deviation from ideal 90°.
    double formScore = 100.0;
    if ((kneeL - kneeR).abs() > 15) {
      formScore -= 20;
      feedback.add('Keep both knees aligned');
    }

    // Hip check
    final hipL = BiomechanicsEngine.getHipAngle(landmarks, true);
    final hipR = BiomechanicsEngine.getHipAngle(landmarks, false);
    if (hipL != null && hipL < 60) {
      formScore -= 15;
      feedback.add('Keep your back straighter');
    }
    if (hipR != null && hipR < 60) {
      formScore -= 15;
      feedback.add('Keep your back straighter');
    }

    _currentRepFormSamples.add(formScore);

    // ── FSM transitions ──
    switch (_currentPhase) {
      case ExercisePhase.squatStanding:
        if (kneeAvg < _SquatThresholds.standingKnee) {
          _currentPhase = ExercisePhase.squatDescending;
        }
        feedback.add('Squat down');

      case ExercisePhase.squatDescending:
        if (kneeAvg <= _SquatThresholds.bottomKnee) {
          _currentPhase = ExercisePhase.squatBottom;
        } else if (kneeAvg > _SquatThresholds.standingKnee) {
          // Gave up descent – go back.
          _currentPhase = ExercisePhase.squatStanding;
        }
        feedback.add('Keep descending…');

      case ExercisePhase.squatBottom:
        feedback.add('Good depth! Now stand up');
        if (kneeAvg > _SquatThresholds.bottomKnee) {
          _currentPhase = ExercisePhase.squatAscending;
        }

      case ExercisePhase.squatAscending:
        if (kneeAvg >= _SquatThresholds.standingKnee) {
          _repCount++;
          final repForm = _currentRepFormSamples.isNotEmpty
              ? _currentRepFormSamples.reduce((a, b) => a + b) /
                  _currentRepFormSamples.length
              : 100.0;
          _repAccuracies.add(repForm.clamp(0.0, 100.0));
          _currentRepFormSamples.clear();
          _currentPhase = ExercisePhase.squatStanding;
        }
        feedback.add('Almost there – stand up fully');

      default:
        _currentPhase = ExercisePhase.squatStanding;
    }

    if (feedback.isEmpty) feedback.add('Good form!');
    return _buildResult(_currentPhase, formScore.clamp(0.0, 100.0), feedback, angles);
  }

  // ─── Push-up FSM ──────────────────────────────────────────────────────────

  ExerciseAnalysisResult _analyzePushup(List<PoseLandmark> landmarks) {
    final feedback = <String>[];
    final angles = _collectAngles(landmarks);

    final rawElbowL = BiomechanicsEngine.getElbowAngle(landmarks, true);
    final rawElbowR = BiomechanicsEngine.getElbowAngle(landmarks, false);

    if (rawElbowL == null && rawElbowR == null) {
      return _buildResult(
        ExercisePhase.pushupPlank,
        0.0,
        ['Cannot detect arms. Ensure full body is visible.'],
        angles,
      );
    }

    final elbowL = rawElbowL != null
        ? BiomechanicsEngine.smoothAngle(rawElbowL, _elbowAngleHistoryL)
        : 180.0;
    final elbowR = rawElbowR != null
        ? BiomechanicsEngine.smoothAngle(rawElbowR, _elbowAngleHistoryR)
        : 180.0;
    final elbowAvg = (elbowL + elbowR) / 2.0;

    final alignScore = BiomechanicsEngine.getBodyAlignmentScore(landmarks);
    double formScore = alignScore;

    if ((elbowL - elbowR).abs() > 15) {
      formScore -= 15;
      feedback.add('Keep arms symmetric');
    }
    if (alignScore < 70) {
      feedback.add('Keep your body in a straight line');
    }

    _currentRepFormSamples.add(formScore);

    switch (_currentPhase) {
      case ExercisePhase.pushupPlank:
        if (elbowAvg < _PushupThresholds.elbowExtended) {
          _currentPhase = ExercisePhase.pushupDescending;
        }
        feedback.add('Lower your chest');

      case ExercisePhase.pushupDescending:
        if (elbowAvg <= _PushupThresholds.elbowBottom) {
          _currentPhase = ExercisePhase.pushupBottom;
        } else if (elbowAvg > _PushupThresholds.elbowExtended) {
          _currentPhase = ExercisePhase.pushupPlank;
        }
        feedback.add('Keep lowering…');

      case ExercisePhase.pushupBottom:
        feedback.add('Push up!');
        if (elbowAvg > _PushupThresholds.elbowBottom) {
          _currentPhase = ExercisePhase.pushupAscending;
        }

      case ExercisePhase.pushupAscending:
        if (elbowAvg >= _PushupThresholds.elbowExtended) {
          _repCount++;
          final repForm = _currentRepFormSamples.isNotEmpty
              ? _currentRepFormSamples.reduce((a, b) => a + b) /
                  _currentRepFormSamples.length
              : 100.0;
          _repAccuracies.add(repForm.clamp(0.0, 100.0));
          _currentRepFormSamples.clear();
          _currentPhase = ExercisePhase.pushupPlank;
        }
        feedback.add('Extend your arms fully');

      default:
        _currentPhase = ExercisePhase.pushupPlank;
    }

    if (feedback.isEmpty) feedback.add('Great form!');
    return _buildResult(_currentPhase, formScore.clamp(0.0, 100.0), feedback, angles);
  }

  // ─── Bicep curl FSM ───────────────────────────────────────────────────────

  ExerciseAnalysisResult _analyzeBicepCurl(List<PoseLandmark> landmarks) {
    final feedback = <String>[];
    final angles = _collectAngles(landmarks);

    final rawElbowL = BiomechanicsEngine.getElbowAngle(landmarks, true);
    final rawElbowR = BiomechanicsEngine.getElbowAngle(landmarks, false);

    if (rawElbowL == null && rawElbowR == null) {
      return _buildResult(
        ExercisePhase.curlExtended,
        0.0,
        ['Cannot detect arms. Ensure full body is visible.'],
        angles,
      );
    }

    // Track whichever arm is detected; support unilateral curls.
    final elbowL = rawElbowL != null
        ? BiomechanicsEngine.smoothAngle(rawElbowL, _elbowAngleHistoryL)
        : null;
    final elbowR = rawElbowR != null
        ? BiomechanicsEngine.smoothAngle(rawElbowR, _elbowAngleHistoryR)
        : null;

    // Use the arm with more data, or average if both present.
    final double elbowAvg = elbowL != null && elbowR != null
        ? (elbowL + elbowR) / 2.0
        : (elbowL ?? elbowR!);

    double formScore = 100.0;

    // Check for shoulder compensation (shoulder angle should stay low).
    final shoulderAngleL = BiomechanicsEngine.getShoulderAngle(landmarks, true);
    final shoulderAngleR = BiomechanicsEngine.getShoulderAngle(landmarks, false);
    if ((shoulderAngleL ?? 0) > 45 || (shoulderAngleR ?? 0) > 45) {
      formScore -= 25;
      feedback.add('Keep your upper arm stationary');
    }

    _currentRepFormSamples.add(formScore);

    switch (_currentPhase) {
      case ExercisePhase.curlExtended:
        if (elbowAvg < _CurlThresholds.extended) {
          _currentPhase = ExercisePhase.curlCurling;
        }
        feedback.add('Curl the weight up');

      case ExercisePhase.curlCurling:
        if (elbowAvg <= _CurlThresholds.contracted) {
          _currentPhase = ExercisePhase.curlContracted;
        } else if (elbowAvg >= _CurlThresholds.extended) {
          _currentPhase = ExercisePhase.curlExtended;
        }
        feedback.add('Keep curling…');

      case ExercisePhase.curlContracted:
        feedback.add('Squeeze at the top! Now lower slowly');
        if (elbowAvg > _CurlThresholds.contracted) {
          _currentPhase = ExercisePhase.curlReturning;
        }

      case ExercisePhase.curlReturning:
        if (elbowAvg >= _CurlThresholds.extended) {
          _repCount++;
          final repForm = _currentRepFormSamples.isNotEmpty
              ? _currentRepFormSamples.reduce((a, b) => a + b) /
                  _currentRepFormSamples.length
              : 100.0;
          _repAccuracies.add(repForm.clamp(0.0, 100.0));
          _currentRepFormSamples.clear();
          _currentPhase = ExercisePhase.curlExtended;
        }
        feedback.add('Lower fully before next rep');

      default:
        _currentPhase = ExercisePhase.curlExtended;
    }

    if (feedback.isEmpty) feedback.add('Perfect curl!');
    return _buildResult(_currentPhase, formScore.clamp(0.0, 100.0), feedback, angles);
  }

  // ─── Lunge FSM ────────────────────────────────────────────────────────────

  ExerciseAnalysisResult _analyzeLunge(List<PoseLandmark> landmarks) {
    final feedback = <String>[];
    final angles = _collectAngles(landmarks);

    // For lunge, track the front (left) knee.
    final rawKneeL = BiomechanicsEngine.getKneeAngle(landmarks, true);
    final rawKneeR = BiomechanicsEngine.getKneeAngle(landmarks, false);

    if (rawKneeL == null && rawKneeR == null) {
      return _buildResult(
        ExercisePhase.lungeStanding,
        0.0,
        ['Cannot detect legs. Ensure full body is visible.'],
        angles,
      );
    }

    // Use the more bent knee as the front leg.
    final kneeL = rawKneeL != null
        ? BiomechanicsEngine.smoothAngle(rawKneeL, _kneeAngleHistoryL)
        : 180.0;
    final kneeR = rawKneeR != null
        ? BiomechanicsEngine.smoothAngle(rawKneeR, _kneeAngleHistoryR)
        : 180.0;
    final frontKnee = kneeL < kneeR ? kneeL : kneeR;

    double formScore = 100.0;

    // Knee should not go too far forward (over toe) – hard to detect without
    // depth, so we use the knee angle as a proxy for depth.
    if (frontKnee < 80) {
      formScore -= 20;
      feedback.add('Don\'t lunge too deep – 90° is ideal');
    }

    _currentRepFormSamples.add(formScore);

    switch (_currentPhase) {
      case ExercisePhase.lungeStanding:
        if (frontKnee < _LungeThresholds.standing) {
          _currentPhase = ExercisePhase.lungeDescending;
        }
        feedback.add('Step forward and lunge');

      case ExercisePhase.lungeDescending:
        if (frontKnee <= _LungeThresholds.bottom) {
          _currentPhase = ExercisePhase.lungeBottom;
        } else if (frontKnee > _LungeThresholds.standing) {
          _currentPhase = ExercisePhase.lungeStanding;
        }
        feedback.add('Lower your back knee…');

      case ExercisePhase.lungeBottom:
        feedback.add('Good! Now push back up');
        if (frontKnee > _LungeThresholds.bottom) {
          _currentPhase = ExercisePhase.lungeReturning;
        }

      case ExercisePhase.lungeReturning:
        if (frontKnee >= _LungeThresholds.standing) {
          _repCount++;
          final repForm = _currentRepFormSamples.isNotEmpty
              ? _currentRepFormSamples.reduce((a, b) => a + b) /
                  _currentRepFormSamples.length
              : 100.0;
          _repAccuracies.add(repForm.clamp(0.0, 100.0));
          _currentRepFormSamples.clear();
          _currentPhase = ExercisePhase.lungeStanding;
        }
        feedback.add('Return to standing position');

      default:
        _currentPhase = ExercisePhase.lungeStanding;
    }

    if (feedback.isEmpty) feedback.add('Good lunge!');
    return _buildResult(_currentPhase, formScore.clamp(0.0, 100.0), feedback, angles);
  }

  // ─── Shared helpers ────────────────────────────────────────────────────────

  ExerciseAnalysisResult _buildResult(
    ExercisePhase phase,
    double formAccuracy,
    List<String> feedback,
    Map<String, double> angles,
  ) {
    return ExerciseAnalysisResult(
      repCount: _repCount,
      currentPhase: phase,
      formAccuracy: formAccuracy,
      feedbackMessages: feedback,
      isPostureValid: _postureValidated,
      postureMatchScore: _postureMatchScore,
      jointAngles: angles,
    );
  }

  Map<String, double> _collectAngles(List<PoseLandmark> landmarks) {
    final map = <String, double>{};

    void put(String key, double? v) {
      if (v != null) map[key] = v;
    }

    put('leftKnee', BiomechanicsEngine.getKneeAngle(landmarks, true));
    put('rightKnee', BiomechanicsEngine.getKneeAngle(landmarks, false));
    put('leftHip', BiomechanicsEngine.getHipAngle(landmarks, true));
    put('rightHip', BiomechanicsEngine.getHipAngle(landmarks, false));
    put('leftElbow', BiomechanicsEngine.getElbowAngle(landmarks, true));
    put('rightElbow', BiomechanicsEngine.getElbowAngle(landmarks, false));
    put('leftShoulder', BiomechanicsEngine.getShoulderAngle(landmarks, true));
    put('rightShoulder', BiomechanicsEngine.getShoulderAngle(landmarks, false));

    return map;
  }
}
