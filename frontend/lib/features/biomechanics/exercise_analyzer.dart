// lib/features/biomechanics/exercise_analyzer.dart
//
// Orchestrates per-frame analysis for one workout:
//
//   VALIDATING ──(posture score ≥ threshold held for postureHoldMs)──▶ TRACKING ──(target reached)──▶ COMPLETE
//
// FORM ACCURACY METHODOLOGY
// -------------------------
// Live form accuracy (shown while exercising) is the weighted mean of the
// exercise's technique checks (see exercise_rules.dart), smoothed with an EMA.
// Checks that cannot be assessed (landmarks not visible, or not meaningful in
// the current phase) are excluded rather than scored as 0 or 100.
//
// Each counted repetition gets a rep score:
//     repScore = wT × mean(technique over the rep) + wR × rangeOfMotionScore
// where rangeOfMotionScore = ramp(deepest angle, romFull → 100, romNone → 0)
// and wT/wR come from FormWeights (default 0.6 / 0.4). A rep is "correct"
// when repScore ≥ correctRepThreshold (default 70).
//
// The session's average form accuracy is the mean rep score. MediaPipe
// detection confidence is never used as a form score; it only gates which
// landmarks are trusted.

import '../pose_detection/models/pose_landmark.dart';
import 'biomechanics_engine.dart';
import 'exercise_config.dart';
import 'exercise_rules.dart';
import 'rep_state_machine.dart';
import 'target_pose.dart';

export 'target_pose.dart' show ExercisePoses, TargetPose, PoseView;

export 'exercise_config.dart' show ExerciseType, exerciseTypeFromName;

enum WorkoutStage { validating, tracking, complete }

enum ValidationStatus { waitingForPerson, adjustCamera, bodyNotVisible, aligning, checking, ready }

enum FeedbackLevel { info, success, warning, error }

class RepRecord {
  final double score;
  final bool correct;
  final double depthAngle;
  final int durationMs;
  final Set<String> issues;
  const RepRecord({
    required this.score,
    required this.correct,
    required this.depthAngle,
    required this.durationMs,
    required this.issues,
  });
}

class AngleStat {
  double min = double.infinity;
  double max = -double.infinity;
  double _sum = 0;
  int _n = 0;

  void add(double v) {
    if (v < min) min = v;
    if (v > max) max = v;
    _sum += v;
    _n++;
  }

  double get mean => _n == 0 ? 0 : _sum / _n;
  bool get isEmpty => _n == 0;
}

/// One starting-posture check as shown to the user.
class CheckView {
  final String label;
  final double score;
  const CheckView(this.label, this.score);
}

/// The live angle that drives rep counting, plus what the user must do next.
class SignalView {
  final String label;
  final double angle;
  final String target;
  const SignalView(this.label, this.angle, this.target);
}

/// Everything the workout UI needs for one frame.
class AnalysisSnapshot {
  final WorkoutStage stage;
  final ValidationStatus validation;
  final double postureScore; // 0–100, starting-posture match
  final double holdProgress; // 0–1 while the posture is held
  final int reps;
  final int correctReps;
  final String phaseLabel;
  final double? formAccuracy; // live technique score, null = not assessable
  final String formReason;
  final String feedback;
  final FeedbackLevel feedbackLevel;
  final Set<int> flaggedJoints;
  final Map<String, double> angles;
  final List<CheckView> postureChecks;
  final SignalView? signal;

  const AnalysisSnapshot({
    this.postureChecks = const [],
    this.signal,
    required this.stage,
    required this.validation,
    required this.postureScore,
    required this.holdProgress,
    required this.reps,
    required this.correctReps,
    required this.phaseLabel,
    required this.formAccuracy,
    required this.formReason,
    required this.feedback,
    required this.feedbackLevel,
    required this.flaggedJoints,
    required this.angles,
  });

  static const initial = AnalysisSnapshot(
    stage: WorkoutStage.validating,
    validation: ValidationStatus.waitingForPerson,
    postureScore: 0,
    holdProgress: 0,
    reps: 0,
    correctReps: 0,
    phaseLabel: 'Getting Ready',
    formAccuracy: null,
    formReason: 'Waiting for posture validation',
    feedback: 'Position yourself in front of the camera',
    feedbackLevel: FeedbackLevel.info,
    flaggedJoints: {},
    angles: {},
  );
}

class WorkoutAnalysisSummary {
  final int completedReps;
  final int correctReps;
  final double averageFormAccuracy;
  final double averageRepDurationS;
  final int incompleteAttempts;
  final double? postureValidationS;
  final Map<String, AngleStat> angleStats;
  final Map<String, int> issueCounts;
  final List<RepRecord> reps;

  const WorkoutAnalysisSummary({
    required this.completedReps,
    required this.correctReps,
    required this.averageFormAccuracy,
    required this.averageRepDurationS,
    required this.incompleteAttempts,
    required this.postureValidationS,
    required this.angleStats,
    required this.issueCounts,
    required this.reps,
  });

  int get incorrectReps => completedReps - correctReps;

  /// Numeric metrics in the backend's SessionMetric shape.
  List<Map<String, dynamic>> toMetrics() {
    double r1(double v) => double.parse(v.toStringAsFixed(1));
    final m = <Map<String, dynamic>>[
      {'metricName': 'average_rep_score', 'metricValue': r1(averageFormAccuracy)},
      {'metricName': 'average_rep_duration_s', 'metricValue': r1(averageRepDurationS)},
      {'metricName': 'incomplete_attempts', 'metricValue': incompleteAttempts},
      if (postureValidationS != null) {'metricName': 'posture_validation_s', 'metricValue': r1(postureValidationS!)},
      if (reps.isNotEmpty) ...[
        {'metricName': 'average_depth_angle', 'metricValue': r1(reps.map((e) => e.depthAngle).reduce((a, b) => a + b) / reps.length)},
        {'metricName': 'best_depth_angle', 'metricValue': r1(reps.map((e) => e.depthAngle).reduce((a, b) => a < b ? a : b))},
      ],
    ];
    angleStats.forEach((k, s) {
      if (s.isEmpty) return;
      m.add({'metricName': '${k}_min_deg', 'metricValue': r1(s.min)});
      m.add({'metricName': '${k}_max_deg', 'metricValue': r1(s.max)});
    });
    return m;
  }

  /// Feedback in the backend's SessionFeedback shape.
  List<Map<String, dynamic>> toFeedback() {
    final f = <Map<String, dynamic>>[];
    final sorted = issueCounts.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    for (final e in sorted) {
      f.add({'feedbackType': 'technique', 'feedbackMessage': '${e.key} (${e.value} rep${e.value == 1 ? '' : 's'})'});
    }
    if (incompleteAttempts > 0) {
      f.add({
        'feedbackType': 'range_of_motion',
        'feedbackMessage': '$incompleteAttempts incomplete attempt${incompleteAttempts == 1 ? '' : 's'} not counted',
      });
    }
    if (f.isEmpty && completedReps > 0) {
      f.add({'feedbackType': 'positive', 'feedbackMessage': 'No technique issues detected'});
    }
    return f;
  }
}

class ExerciseAnalyzer {
  ExerciseAnalyzer({required this.type, required this.targetReps, ExerciseConfig? config})
      : config = config ?? ExerciseConfig.forType(type),
        rules = ExerciseRules.forType(type) {
    _smoother = EmaSmoother(alpha: this.config.smoothingAlpha);
  }

  final ExerciseType type;
  final int targetReps;

  /// Reference poses for the ghost overlay and demo animation.
  ExercisePoses get poses => rules.poses;
  final ExerciseConfig config;
  final ExerciseRules rules;
  late final EmaSmoother _smoother;

  final Map<String, RepStateMachine> _fsms = {};
  WorkoutStage _stage = WorkoutStage.validating;

  int? _firstPersonMs;
  int? _holdStartMs;
  double? _postureValidationS;

  // Current-rep accumulators.
  double _repTechSum = 0;
  int _repTechCount = 0;
  final Set<String> _repIssues = {};
  _PendingRep? _pending;

  // Bilateral curl merge.
  int _lastRepMs = -1 << 30;
  String? _lastRepKey;

  double? _liveForm;
  String? _transientMsg;
  FeedbackLevel _transientLevel = FeedbackLevel.info;
  int _transientUntilMs = 0;

  final List<RepRecord> _reps = [];
  final Map<String, int> _issueCounts = {};
  final Map<String, AngleStat> _angleStats = {};
  int _incompleteAttempts = 0;

  WorkoutStage get stage => _stage;
  int get reps => _reps.length;
  int get correctReps => _reps.where((r) => r.correct).length;

  double get averageFormAccuracy =>
      _reps.isEmpty ? 0 : _reps.map((r) => r.score).reduce((a, b) => a + b) / _reps.length;

  static const _statKeys = {
    'leftKnee', 'rightKnee', 'leftHip', 'rightHip', 'leftElbow', 'rightElbow', 'elbow', 'hip', 'knee',
    'leftShoulder', 'rightShoulder', 'torsoLean',
  };

  // ─── Public API ──────────────────────────────────────────────────────────

  /// After a pause the user may have moved: discard any half-finished rep and
  /// validate the starting posture again. Completed reps are kept.
  void requireRevalidation() {
    if (_stage == WorkoutStage.complete) return;
    _stage = WorkoutStage.validating;
    _holdStartMs = null;
    for (final f in _fsms.values) {
      f.reset();
    }
    _resetRepAccumulators();
    _pending = null;
    _smoother.reset();
  }

  AnalysisSnapshot onNoPose(int ts) {
    _holdStartMs = null;
    final tracking = _stage == WorkoutStage.tracking;
    return _snapshot(
      validation: ValidationStatus.waitingForPerson,
      feedback: tracking ? 'Position yourself in front of the camera' : 'Waiting for person detection',
      level: tracking ? FeedbackLevel.error : FeedbackLevel.info,
      formReason: 'No person detected',
    );
  }

  AnalysisSnapshot onFrame(PoseFrame f) {
    final ts = f.timestampMs;
    if (_stage == WorkoutStage.complete) {
      return _snapshot(validation: ValidationStatus.ready, feedback: 'Target reached!', level: FeedbackLevel.success);
    }
    _firstPersonMs ??= ts;

    // Smooth every measurement (EMA, reset after gaps).
    final smoothed = <String, double>{};
    rules.measure(f).forEach((k, v) {
      final s = _smoother.smooth(k, v, ts);
      if (s != null) smoothed[k] = s;
    });

    // Validation needs every landmark the starting-posture checks use. Once
    // tracking, a frame only needs the joints that drive rep counting (e.g. one
    // arm for push-ups); other checks simply skip what they cannot see.
    final visibility = rules.visibilityIssue(f);
    final blocked = _stage == WorkoutStage.validating
        ? visibility != null
        : rules.repSignals(smoothed).values.every((v) => v == null);
    if (blocked) {
      _holdStartMs = null;
      final msg = visibility ?? 'Keep your ${rules.signalLabel.toLowerCase()} in view of the camera';
      final adjust = msg.toLowerCase().contains('camera position');
      return _snapshot(
        validation: adjust ? ValidationStatus.adjustCamera : ValidationStatus.bodyNotVisible,
        feedback: msg,
        level: _stage == WorkoutStage.tracking ? FeedbackLevel.error : FeedbackLevel.warning,
        formReason: 'Required body parts not visible',
        angles: smoothed,
      );
    }

    if (_stage == WorkoutStage.validating) return _validate(f, smoothed, ts);
    return _track(f, smoothed, ts);
  }

  WorkoutAnalysisSummary buildSummary() => WorkoutAnalysisSummary(
        completedReps: reps,
        correctReps: correctReps,
        averageFormAccuracy: averageFormAccuracy,
        averageRepDurationS:
            _reps.isEmpty ? 0 : _reps.map((r) => r.durationMs).reduce((a, b) => a + b) / _reps.length / 1000,
        incompleteAttempts: _incompleteAttempts,
        postureValidationS: _postureValidationS,
        angleStats: Map.of(_angleStats),
        issueCounts: Map.of(_issueCounts),
        reps: List.unmodifiable(_reps),
      );

  // ─── Validation ──────────────────────────────────────────────────────────

  AnalysisSnapshot _validate(PoseFrame f, Map<String, double> a, int ts) {
    final posture = rules.startPosture(f, a);
    final score = posture.score;
    final checks = [
      for (final c in posture.checks)
        if (c.score != null) CheckView(c.label, c.score!),
    ];

    if (score < config.postureThreshold) {
      _holdStartMs = null;
      final weak = posture.weakest;
      final failing = weak != null && weak.score! < config.issueThreshold;
      return _snapshot(
        validation: ValidationStatus.aligning,
        postureScore: score,
        postureChecks: checks,
        feedback: failing ? weak.message : 'Align yourself correctly — ${rules.startInstruction.toLowerCase()}',
        level: FeedbackLevel.warning,
        flagged: failing ? weak.joints.toSet() : const {},
        formReason: weak == null ? 'Starting posture' : 'Weakest: ${weak.label}',
        angles: a,
      );
    }

    _holdStartMs ??= ts;
    final progress = ((ts - _holdStartMs!) / config.postureHoldMs).clamp(0.0, 1.0);
    if (progress < 1.0) {
      return _snapshot(
        validation: ValidationStatus.checking,
        postureScore: score,
        postureChecks: checks,
        holdProgress: progress,
        feedback: 'Checking posture… hold still',
        level: FeedbackLevel.info,
        formReason: 'Starting posture matched',
        angles: a,
      );
    }

    // Validated.
    _stage = WorkoutStage.tracking;
    _postureValidationS ??= (ts - (_firstPersonMs ?? ts)) / 1000.0;
    for (final m in _fsms.values) {
      m.reset();
    }
    _resetRepAccumulators();
    _setTransient('Correct posture detected — ready to start!', FeedbackLevel.success, ts, 1500);
    return _snapshot(
      validation: ValidationStatus.ready,
      postureScore: score,
        postureChecks: checks,
      holdProgress: 1,
      feedback: _transientMsg!,
      level: FeedbackLevel.success,
      formReason: 'Starting posture matched',
      angles: a,
    );
  }

  // ─── Tracking ────────────────────────────────────────────────────────────

  AnalysisSnapshot _track(PoseFrame f, Map<String, double> a, int ts) {
    for (final k in _statKeys) {
      final v = a[k];
      if (v != null) _angleStats.putIfAbsent(k, AngleStat.new).add(v);
    }

    // Technique.
    final phase = _primaryPhase();
    final checks = rules.technique(f, a, phase);
    final tech = B.weightedMean(checks.map((c) => (c.score, c.weight)));
    if (tech != null) {
      _liveForm = _liveForm == null ? tech : _liveForm! + 0.25 * (tech - _liveForm!);
    }
    final failing = checks.where((c) => c.score != null && c.score! < config.issueThreshold).toList()
      ..sort((x, y) => (y.weight * (100 - y.score!)).compareTo(x.weight * (100 - x.score!)));

    // Repetition FSMs.
    final signals = rules.repSignals(a);
    final anyInRepBefore = _fsms.values.any((m) => m.inRep);
    RepEvent? event;
    String? eventKey;
    signals.forEach((key, value) {
      if (value == null) return; // unreliable: don't advance or reset
      final m = _fsms.putIfAbsent(
          key,
          () => RepStateMachine(config.rep,
              confirmFrames: config.confirmFrames,
              minRepDurationMs: config.minRepDurationMs,
              maxRepDurationMs: config.maxRepDurationMs));
      final e = m.update(value, ts);
      if (e != null && event == null) {
        event = e;
        eventKey = key;
      }
    });

    if (anyInRepBefore || _fsms.values.any((m) => m.inRep)) {
      if (tech != null) {
        _repTechSum += tech;
        _repTechCount++;
      }
      for (final c in failing) {
        _repIssues.add(c.message);
      }
    }

    if (_pending != null) {
      // A new attempt started before the finishing movement: resolve now.
      _checkPending(a, ts, force: _fsms.values.any((m) => m.inRep));
    }
    if (event != null) _handleEvent(event!, eventKey!, ts, a);

    // Feedback priority: transient rep events > technique issues > phase hint.
    String feedback;
    FeedbackLevel level;
    Set<int> flagged = const {};
    if (_transientMsg != null && ts < _transientUntilMs) {
      feedback = _transientMsg!;
      level = _transientLevel;
      if (failing.isNotEmpty) flagged = failing.first.joints.toSet();
    } else if (failing.isNotEmpty) {
      feedback = failing.first.message;
      level = FeedbackLevel.warning;
      flagged = failing.first.joints.toSet();
    } else {
      final p = _primaryPhase();
      feedback = p == RepPhase.top && reps > 0 && (tech ?? 0) >= 85 ? 'Good posture — ${rules.phaseHint(p).toLowerCase()}' : rules.phaseHint(p);
      level = FeedbackLevel.info;
    }

    final String reason;
    if (tech == null) {
      reason = 'Insufficient landmark data for technique checks';
    } else if (failing.isEmpty) {
      reason = 'All technique checks passed';
    } else {
      reason = '${failing.first.label} ${failing.first.score!.round()}%';
    }

    // Live counting angle and the next target, so the user can see exactly
    // how reps are being counted.
    SignalView? signal;
    String? activeKey;
    for (final e in _fsms.entries) {
      if (activeKey == null || e.value.phase.index > _fsms[activeKey]!.phase.index) activeKey = e.key;
    }
    final activeAngle = activeKey == null ? null : signals[activeKey];
    if (activeAngle != null) {
      final p = _fsms[activeKey]!.phase;
      final t = config.rep;
      final toFarEnd = p == RepPhase.top || p == RepPhase.descending;
      final String target;
      if (!t.inverted) {
        target = toFarEnd ? 'go below ${t.bottomEnter.round()}°' : 'return above ${t.topEnter.round()}°';
      } else {
        target = toFarEnd ? 'go above ${t.bottomEnter.round()}°' : 'return below ${t.topEnter.round()}°';
      }
      signal = SignalView(rules.signalLabel, activeAngle, target);
    }

    return _snapshot(
      validation: ValidationStatus.ready,
      feedback: feedback,
      level: level,
      flagged: flagged,
      formReason: reason,
      angles: a,
      signal: signal,
    );
  }

  void _handleEvent(RepEvent e, String key, int ts, Map<String, double> a) {
    if (e.type == RepEventType.completed) {
      // Two limbs finishing together = one bilateral rep.
      if (_fsms.length > 1 && key != _lastRepKey && ts - _lastRepMs < config.bilateralMergeMs) {
        _lastRepMs = ts;
        _lastRepKey = key;
        return;
      }
      _lastRepMs = ts;
      _lastRepKey = key;

      final techAvg = _repTechCount > 0 ? _repTechSum / _repTechCount : null;
      final issues = Set.of(_repIssues);
      _resetRepAccumulators();

      // Some exercises finish with an extra movement (e.g. reaching overhead
      // after the squat). Wait for it briefly before finalising the rep.
      final req = rules.finishRequirement;
      if (req != null && !req.isMet(a)) {
        _pending = _PendingRep(e, ts, techAvg, issues);
        _setTransient(req.prompt, FeedbackLevel.info, ts, req.windowMs);
        return;
      }
      _finalizeRep(e, ts, techAvg, issues);
      return;
    }

    if (e.type == RepEventType.insufficientDepth || e.type == RepEventType.incompleteReturn) {
      _incompleteAttempts++;
    }
    _resetRepAccumulators();
    _setTransient(rules.eventMessage(e.type), FeedbackLevel.warning, ts, 1800);
  }

  /// Resolves a rep that is waiting for its finishing movement.
  void _checkPending(Map<String, double> a, int ts, {bool force = false}) {
    final p = _pending;
    final req = rules.finishRequirement;
    if (p == null || req == null) return;
    if (req.isMet(a)) {
      _pending = null;
      _finalizeRep(p.event, ts, p.techAvg, p.issues);
    } else if (force || ts - p.ts > req.windowMs) {
      _pending = null;
      _finalizeRep(p.event, ts, p.techAvg, {...p.issues, req.missedMessage}, missedFinish: true);
    }
  }

  /// Records a completed repetition.
  ///
  /// repScore = (wT × mean technique + wR × ROM) / (wT + wR); a missed
  /// finishing movement (e.g. no overhead reach) costs 30 points and makes the
  /// rep incorrect.
  void _finalizeRep(RepEvent e, int ts, double? techAvg, Set<String> issues, {bool missedFinish = false}) {
    final rom = B.ramp(e.minAngle, good: config.rep.romFull, bad: config.rep.romNone);
    final w = config.weights;
    var score = techAvg == null ? rom : (w.technique * techAvg + w.rangeOfMotion * rom) / (w.technique + w.rangeOfMotion);
    if (missedFinish) score -= 30;
    score = score.clamp(0.0, 100.0);
    final correct = score >= config.correctRepThreshold && !missedFinish;

    _reps.add(RepRecord(
      score: score,
      correct: correct,
      depthAngle: e.minAngle,
      durationMs: e.durationMs,
      issues: issues,
    ));
    for (final i in issues) {
      _issueCounts[i] = (_issueCounts[i] ?? 0) + 1;
    }

    if (reps >= targetReps) {
      _stage = WorkoutStage.complete;
      _setTransient('Target reached!', FeedbackLevel.success, ts, 3000);
    } else if (correct) {
      _setTransient('Rep completed!', FeedbackLevel.success, ts, 1200);
    } else if (missedFinish) {
      _setTransient('Rep counted — ${rules.finishRequirement!.missedMessage.toLowerCase()}', FeedbackLevel.warning, ts, 1500);
    } else {
      _setTransient('Rep counted — ${rom < 60 ? rules.eventMessage(RepEventType.insufficientDepth).toLowerCase() : 'watch your form'}',
          FeedbackLevel.warning, ts, 1500);
    }
  }

  // ─── Helpers ─────────────────────────────────────────────────────────────

  RepPhase _primaryPhase() {
    var best = RepPhase.top;
    for (final m in _fsms.values) {
      if (m.phase.index > best.index) best = m.phase;
    }
    return best;
  }

  void _resetRepAccumulators() {
    _repTechSum = 0;
    _repTechCount = 0;
    _repIssues.clear();
  }

  void _setTransient(String msg, FeedbackLevel level, int ts, int durationMs) {
    _transientMsg = msg;
    _transientLevel = level;
    _transientUntilMs = ts + durationMs;
  }

  AnalysisSnapshot _snapshot({
    required ValidationStatus validation,
    required String feedback,
    required FeedbackLevel level,
    double postureScore = 0,
    double holdProgress = 0,
    Set<int> flagged = const {},
    String formReason = '',
    Map<String, double> angles = const {},
    List<CheckView> postureChecks = const [],
    SignalView? signal,
  }) {
    final tracking = _stage != WorkoutStage.validating;
    return AnalysisSnapshot(
      postureChecks: postureChecks,
      signal: signal,
      stage: _stage,
      validation: validation,
      postureScore: postureScore,
      holdProgress: holdProgress,
      reps: reps,
      correctReps: correctReps,
      phaseLabel: switch (_stage) {
        WorkoutStage.validating => 'Posture Check',
        WorkoutStage.complete => 'Completed',
        WorkoutStage.tracking => rules.phaseLabels[_primaryPhase().index],
      },
      formAccuracy: tracking ? _liveForm : null,
      formReason: formReason,
      feedback: feedback,
      feedbackLevel: level,
      flaggedJoints: flagged,
      angles: angles,
    );
  }
}

class _PendingRep {
  final RepEvent event;
  final int ts;
  final double? techAvg;
  final Set<String> issues;
  _PendingRep(this.event, this.ts, this.techAvg, this.issues);
}
