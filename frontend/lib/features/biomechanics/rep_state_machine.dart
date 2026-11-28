// lib/features/biomechanics/rep_state_machine.dart
//
// Finite state machine for one "high angle at top, low angle at bottom"
// movement (squat knee, push-up elbow, curl elbow, lunge front knee).
//
//          angle < topExit                 angle <= bottomEnter
//   TOP ─────────────────────▶ DESCENDING ─────────────────────▶ BOTTOM
//    ▲                            │ angle >= topEnter                │ angle > bottomExit
//    │                            ▼ (too shallow: no rep)            ▼
//    │                           TOP                             ASCENDING
//    │      angle >= topEnter  (rep counted)                         │
//    └───────────────────────────────────────────────────────────────┘
//
// Robustness:
//  * Hysteresis: separate enter/exit thresholds per boundary.
//  * Each transition must hold for `confirmFrames` consecutive frames.
//  * A rep only counts after TOP → bottom depth → TOP, and only if it took at
//    least `minRepDurationMs` (rejects jitter) and at most `maxRepDurationMs`.
//  * Frames with unreliable landmarks are not fed in at all, so they can
//    neither advance nor reset the machine.
//  * Inverted movements (start low, peak high – jumping jacks, glute bridges)
//    are handled by negating angles and thresholds internally ("d-space"),
//    so the exact same logic applies. Events report real angles.

import 'dart:math' as math;

import 'exercise_config.dart';

enum RepPhase { top, descending, bottom, ascending }

enum RepEventType {
  /// A full, valid repetition was completed.
  completed,

  /// The user returned to the top without reaching the required depth.
  insufficientDepth,

  /// The user went back down before returning fully to the top.
  incompleteReturn,

  /// The movement took too long and was abandoned.
  timedOut,

  /// Completed, but faster than the minimum duration (treated as noise).
  tooFast,
}

class RepEvent {
  final RepEventType type;

  /// Smallest angle reached during the attempt (depth).
  final double minAngle;

  /// Largest angle reached at the finish (lockout / extension).
  final double maxAngle;
  final int durationMs;

  const RepEvent(this.type, {required this.minAngle, required this.maxAngle, required this.durationMs});
}

class RepStateMachine {
  RepStateMachine(this.thresholds, {this.confirmFrames = 2, this.minRepDurationMs = 500, this.maxRepDurationMs = 12000});

  final RepAngleThresholds thresholds;
  final int confirmFrames;
  final int minRepDurationMs;
  final int maxRepDurationMs;

  RepPhase _phase = RepPhase.top;
  RepPhase? _pending;
  int _pendingCount = 0;

  int _repStartMs = 0;
  double _minAngle = double.infinity;
  double _maxSinceBottom = -double.infinity;
  bool _reachedBottom = false;

  RepPhase get phase => _phase;
  bool get inRep => _phase != RepPhase.top;
  bool get reachedBottom => _reachedBottom;

  void reset() {
    _phase = RepPhase.top;
    _pending = null;
    _pendingCount = 0;
    _timedOutAttempt = false;
    _startNewAttempt(0);
  }

  void _startNewAttempt(int ts) {
    _repStartMs = ts;
    _minAngle = double.infinity;
    _maxSinceBottom = -double.infinity;
    _reachedBottom = false;
  }

  /// True once [target] has been requested on enough consecutive frames.
  bool _confirm(RepPhase target, bool condition) {
    if (!condition) {
      if (_pending == target) {
        _pending = null;
        _pendingCount = 0;
      }
      return false;
    }
    if (_pending != target) {
      _pending = target;
      _pendingCount = 0;
    }
    _pendingCount++;
    if (_pendingCount >= confirmFrames) {
      _pending = null;
      _pendingCount = 0;
      return true;
    }
    return false;
  }

  /// Feed one smoothed, reliable angle sample. Returns an event when an
  /// attempt finishes (successfully or not).
  RepEvent? update(double realAngle, int ts) {
    final r = thresholds;
    final inv = r.inverted;
    double d(double v) => inv ? -v : v;
    final angle = d(realAngle);
    final t = _DThresholds(d(r.topEnter), d(r.topExit), d(r.bottomEnter), d(r.bottomExit), r.reversalMargin);
    RepEvent ev(RepEventType type, double minA, double maxA, int dur) =>
        RepEvent(type, minAngle: d(minA), maxAngle: d(maxA), durationMs: dur);
    if (_phase != RepPhase.top) {
      if (angle < _minAngle) _minAngle = angle;
      if (!_timedOutAttempt && ts - _repStartMs > maxRepDurationMs) {
        final e = ev(RepEventType.timedOut, _minAngle, angle, ts - _repStartMs);
        // Require a fresh return to the top before the next attempt.
        _phase = RepPhase.ascending;
        _startNewAttempt(ts);
        _reachedBottom = false;
        _minAngle = angle;
        _timedOutAttempt = true;
        return e;
      }
    }

    switch (_phase) {
      case RepPhase.top:
        if (_confirm(RepPhase.descending, angle < t.topExit)) {
          _phase = RepPhase.descending;
          _startNewAttempt(ts);
          _minAngle = angle;
        }
        return null;

      case RepPhase.descending:
        if (_confirm(RepPhase.bottom, angle <= t.bottomEnter)) {
          _phase = RepPhase.bottom;
          _reachedBottom = true;
          return null;
        }
        if (_confirm(RepPhase.top, angle >= t.topEnter)) {
          _phase = RepPhase.top;
          // Only report shallow attempts that were clearly intentional.
          // (10° past the start, or a third of the start→depth range for
          // exercises with a short range such as glute bridges.)
          final margin = math.min(10.0, (t.topExit - t.bottomEnter).abs() / 3);
          if (_minAngle < t.topExit - margin) {
            return ev(RepEventType.insufficientDepth, _minAngle, angle, ts - _repStartMs);
          }
        }
        return null;

      case RepPhase.bottom:
        if (_confirm(RepPhase.ascending, angle > t.bottomExit)) {
          _phase = RepPhase.ascending;
          _maxSinceBottom = angle;
        }
        return null;

      case RepPhase.ascending:
        if (angle > _maxSinceBottom) _maxSinceBottom = angle;
        if (_confirm(RepPhase.top, angle >= t.topEnter)) {
          _phase = RepPhase.top;
          final duration = ts - _repStartMs;
          if (_timedOutAttempt || !_reachedBottom) {
            _timedOutAttempt = false;
            return null;
          }
          if (duration < minRepDurationMs) {
            return ev(RepEventType.tooFast, _minAngle, angle, duration);
          }
          return ev(RepEventType.completed, _minAngle, angle, duration);
        }
        if (_confirm(RepPhase.bottom, angle <= t.bottomEnter)) {
          _phase = RepPhase.bottom;
          _reachedBottom = !_timedOutAttempt;
          return null;
        }
        // Started going down again without finishing the return.
        if (!_timedOutAttempt &&
            _reachedBottom &&
            _confirm(RepPhase.descending, angle < _maxSinceBottom - t.reversalMargin)) {
          final e = ev(RepEventType.incompleteReturn, _minAngle, _maxSinceBottom, ts - _repStartMs);
          _phase = RepPhase.descending;
          _startNewAttempt(ts);
          _minAngle = angle;
          return e;
        }
        return null;
    }
  }

  bool _timedOutAttempt = false;
}

/// Thresholds expressed in the internal (possibly negated) angle space.
class _DThresholds {
  final double topEnter, topExit, bottomEnter, bottomExit, reversalMargin;
  const _DThresholds(this.topEnter, this.topExit, this.bottomEnter, this.bottomExit, this.reversalMargin);
}
