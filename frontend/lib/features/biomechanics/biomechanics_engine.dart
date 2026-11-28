// lib/features/biomechanics/biomechanics_engine.dart
//
// Pure geometry helpers for biomechanical analysis of MediaPipe landmarks.
// Nothing in here knows about specific exercises.

import 'dart:math' as math;

import '../pose_detection/models/pose_landmark.dart';

typedef L = PoseLandmark;

class Vec3 {
  final double x, y, z;
  const Vec3(this.x, this.y, this.z);

  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 scale(double s) => Vec3(x * s, y * s, z * s);
  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;
  double get length => math.sqrt(x * x + y * y + z * z);
  bool get isFinite => x.isFinite && y.isFinite && z.isFinite;
}

class BiomechanicsEngine {
  BiomechanicsEngine._();

  static const double _radToDeg = 180.0 / math.pi;

  // ─── Coordinate access ───────────────────────────────────────────────────

  /// World coordinates (metres). Falls back to aspect-corrected image
  /// coordinates if the native side did not provide world landmarks.
  static Vec3 world(PoseFrame f, int i) {
    if (!f.hasWorld) return image(f, i);
    final l = f.landmarks[i];
    return Vec3(l.wx, l.wy, l.wz);
  }

  /// Image coordinates in pixels of the upright analysis frame. x and y share
  /// the same unit, so 2-D angles measured here are not aspect-distorted.
  static Vec3 image(PoseFrame f, int i) {
    final l = f.landmarks[i];
    final s = f.imageSize;
    return Vec3(l.x * s.width, l.y * s.height, l.z * s.width);
  }

  static Vec3 midpoint(Vec3 a, Vec3 b) => (a + b).scale(0.5);

  // ─── Reliability ─────────────────────────────────────────────────────────

  /// All [indices] are visible above the reliability threshold and inside the frame.
  static bool reliable(PoseFrame f, Iterable<int> indices) {
    if (!f.hasPose) return false;
    for (final i in indices) {
      final l = f.landmarks[i];
      if (!l.isReliable || !l.isInFrame) return false;
    }
    return true;
  }

  /// Indices from [indices] that are not reliably observed.
  static List<int> missing(PoseFrame f, Iterable<int> indices) =>
      [for (final i in indices) if (!f.landmarks[i].isReliable || !f.landmarks[i].isInFrame) i];

  /// Mean visibility of [indices]; used to pick the better-observed body side.
  static double meanVisibility(PoseFrame f, List<int> indices) {
    if (indices.isEmpty) return 0;
    var s = 0.0;
    for (final i in indices) {
      s += f.landmarks[i].visibility;
    }
    return s / indices.length;
  }

  // ─── Angles ──────────────────────────────────────────────────────────────

  /// Angle ABC in degrees at vertex [b], from vectors B→A and B→C.
  /// Returns null for degenerate or non-finite input.
  static double? angle(Vec3 a, Vec3 b, Vec3 c) {
    final ba = a - b;
    final bc = c - b;
    final mag = ba.length * bc.length;
    if (!mag.isFinite || mag < 1e-9) return null;
    final cos = (ba.dot(bc) / mag).clamp(-1.0, 1.0);
    final deg = math.acos(cos) * _radToDeg;
    return deg.isFinite ? deg : null;
  }

  /// Joint angle at [b] using world landmarks; null if any point is unreliable.
  static double? jointAngle(PoseFrame f, int a, int b, int c) {
    if (!reliable(f, [a, b, c])) return null;
    return angle(world(f, a), world(f, b), world(f, c));
  }

  static double? kneeAngle(PoseFrame f, {required bool left}) => left
      ? jointAngle(f, L.LEFT_HIP, L.LEFT_KNEE, L.LEFT_ANKLE)
      : jointAngle(f, L.RIGHT_HIP, L.RIGHT_KNEE, L.RIGHT_ANKLE);

  static double? hipAngle(PoseFrame f, {required bool left}) => left
      ? jointAngle(f, L.LEFT_SHOULDER, L.LEFT_HIP, L.LEFT_KNEE)
      : jointAngle(f, L.RIGHT_SHOULDER, L.RIGHT_HIP, L.RIGHT_KNEE);

  static double? elbowAngle(PoseFrame f, {required bool left}) => left
      ? jointAngle(f, L.LEFT_SHOULDER, L.LEFT_ELBOW, L.LEFT_WRIST)
      : jointAngle(f, L.RIGHT_SHOULDER, L.RIGHT_ELBOW, L.RIGHT_WRIST);

  /// Upper-arm angle relative to the torso (elbow–shoulder–hip).
  static double? shoulderAngle(PoseFrame f, {required bool left}) => left
      ? jointAngle(f, L.LEFT_ELBOW, L.LEFT_SHOULDER, L.LEFT_HIP)
      : jointAngle(f, L.RIGHT_ELBOW, L.RIGHT_SHOULDER, L.RIGHT_HIP);

  /// Straightness of the body line shoulder–hip–ankle (180 = straight).
  static double? bodyLineAngle(PoseFrame f, {required bool left}) => left
      ? jointAngle(f, L.LEFT_SHOULDER, L.LEFT_HIP, L.LEFT_ANKLE)
      : jointAngle(f, L.RIGHT_SHOULDER, L.RIGHT_HIP, L.RIGHT_ANKLE);

  /// Forward/backward torso lean from vertical in degrees (0 = upright),
  /// measured in image space (assumes the phone is held upright).
  static double? torsoLean(PoseFrame f) {
    const idx = [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP];
    Vec3 sh, hp;
    if (reliable(f, idx)) {
      sh = midpoint(image(f, L.LEFT_SHOULDER), image(f, L.RIGHT_SHOULDER));
      hp = midpoint(image(f, L.LEFT_HIP), image(f, L.RIGHT_HIP));
    } else if (reliable(f, const [L.LEFT_SHOULDER, L.LEFT_HIP])) {
      sh = image(f, L.LEFT_SHOULDER);
      hp = image(f, L.LEFT_HIP);
    } else if (reliable(f, const [L.RIGHT_SHOULDER, L.RIGHT_HIP])) {
      sh = image(f, L.RIGHT_SHOULDER);
      hp = image(f, L.RIGHT_HIP);
    } else {
      return null;
    }
    final up = Vec3(sh.x - hp.x, sh.y - hp.y, 0);
    final len = up.length;
    if (len < 1e-6) return null;
    // Image y grows downwards, so "up" is negative y.
    return math.acos((-up.y / len).clamp(-1.0, 1.0)) * _radToDeg;
  }

  /// Upper-arm elevation in image space: 0 = hanging straight down, 90 =
  /// horizontal, 180 = straight up. Needs only shoulder and elbow, so it works
  /// when the hips are out of frame (e.g. seated upper-body exercises).
  static double? upperArmElevation(PoseFrame f, {required bool left}) {
    final s = left ? L.LEFT_SHOULDER : L.RIGHT_SHOULDER;
    final e = left ? L.LEFT_ELBOW : L.RIGHT_ELBOW;
    if (!reliable(f, [s, e])) return null;
    final d = image(f, e) - image(f, s);
    final len = math.sqrt(d.x * d.x + d.y * d.y);
    if (len < 1e-6) return null;
    return math.acos((d.y / len).clamp(-1.0, 1.0)) * _radToDeg;
  }

  /// Signed sideways torso tilt in image space (front view), degrees.
  /// Positive = shoulders shifted toward image +x relative to the hips.
  static double? lateralLean(PoseFrame f) {
    const idx = [L.LEFT_SHOULDER, L.RIGHT_SHOULDER, L.LEFT_HIP, L.RIGHT_HIP];
    if (!reliable(f, idx)) return null;
    final sh = midpoint(image(f, L.LEFT_SHOULDER), image(f, L.RIGHT_SHOULDER));
    final hp = midpoint(image(f, L.LEFT_HIP), image(f, L.RIGHT_HIP));
    final dx = sh.x - hp.x, dy = hp.y - sh.y;
    if (dy.abs() < 1e-6 && dx.abs() < 1e-6) return null;
    return math.atan2(dx, dy) * _radToDeg;
  }

  /// Angle of segment a→b from the image horizontal, 0..90 degrees.
  static double? segmentTiltFromHorizontal(PoseFrame f, int a, int b) {
    if (!reliable(f, [a, b])) return null;
    final d = image(f, b) - image(f, a);
    final len = math.sqrt(d.x * d.x + d.y * d.y);
    if (len < 1e-6) return null;
    return math.asin((d.y.abs() / len).clamp(0.0, 1.0)) * _radToDeg;
  }

  /// Signed perpendicular offset of [p] from the line a→c in image space,
  /// normalised by the line length. Positive = below the line (larger y).
  static double? offsetFromLine(PoseFrame f, int a, int p, int c) {
    if (!reliable(f, [a, p, c])) return null;
    final va = image(f, a), vp = image(f, p), vc = image(f, c);
    final dx = vc.x - va.x, dy = vc.y - va.y;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len < 1e-6) return null;
    // y-value of the line at p.x vs actual p.y, scaled by segment length.
    final cross = (dx * (vp.y - va.y) - dy * (vp.x - va.x)) / len;
    // Orient so that positive means "p lies below the line" in image space.
    final sign = dx >= 0 ? 1.0 : -1.0;
    return sign * cross / len;
  }

  /// Horizontal (x) distance between two landmarks in world space (metres).
  static double? horizontalDistance(PoseFrame f, int a, int b) {
    if (!reliable(f, [a, b])) return null;
    return (world(f, a).x - world(f, b).x).abs();
  }

  static double? distance(PoseFrame f, int a, int b) {
    if (!reliable(f, [a, b])) return null;
    return (world(f, a) - world(f, b)).length;
  }

  // ─── Scoring helpers ─────────────────────────────────────────────────────

  /// Linear score: 100 at [good] (or beyond it), 0 at [bad] (or beyond it).
  /// Works in either direction (good > bad or good < bad).
  static double ramp(double value, {required double good, required double bad}) {
    if (good == bad) return value == good ? 100 : 0;
    final t = (value - bad) / (good - bad);
    return (t.clamp(0.0, 1.0)) * 100.0;
  }

  /// 100 while [value] is inside [lo]..[hi], falling linearly to 0 at [tol]
  /// degrees (or units) outside the band.
  static double band(double value, double lo, double hi, double tol) {
    if (value >= lo && value <= hi) return 100;
    final dist = value < lo ? lo - value : value - hi;
    return ((1 - dist / tol).clamp(0.0, 1.0)) * 100;
  }

  /// Weighted mean of (score, weight) pairs, ignoring null scores. Null when
  /// nothing could be assessed.
  static double? weightedMean(Iterable<(double?, double)> parts) {
    var sum = 0.0, w = 0.0;
    for (final (score, weight) in parts) {
      if (score == null || !score.isFinite) continue;
      sum += score * weight;
      w += weight;
    }
    return w > 0 ? sum / w : null;
  }
}

/// Exponential moving average per named signal. Resets a signal if no sample
/// arrived for [resetAfterMs] (e.g. after occlusion), so stale values never
/// leak into new measurements.
class EmaSmoother {
  EmaSmoother({this.alpha = 0.5, this.resetAfterMs = 500});

  final double alpha;
  final int resetAfterMs;
  final Map<String, double> _value = {};
  final Map<String, int> _lastTs = {};

  double? smooth(String key, double? sample, int ts) {
    if (sample == null || !sample.isFinite) return null;
    final prev = _value[key];
    final last = _lastTs[key];
    final fresh = prev == null || last == null || ts - last > resetAfterMs;
    final v = fresh ? sample : prev + alpha * (sample - prev);
    _value[key] = v;
    _lastTs[key] = ts;
    return v;
  }

  void reset() {
    _value.clear();
    _lastTs.clear();
  }
}
