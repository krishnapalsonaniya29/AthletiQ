// lib/features/pose_detection/models/pose_landmark.dart
// ignore_for_file: constant_identifier_names

import 'dart:typed_data';
import 'dart:ui' show Size;

/// A single body landmark detected by MediaPipe Pose Landmarker (BlazePose).
///
/// Two coordinate systems are carried:
///  * [x], [y], [z] – normalised image coordinates in the *upright, un-mirrored*
///    analysis frame (0..1). Used for drawing and for in-frame checks.
///  * [wx], [wy], [wz] – MediaPipe world coordinates in metres, origin at the
///    hip centre. Used for joint angles because they are not distorted by the
///    image aspect ratio.
class PoseLandmark {
  final int index;
  final double x;
  final double y;
  final double z;
  final double visibility;
  final double presence;
  final double wx;
  final double wy;
  final double wz;

  const PoseLandmark({
    required this.index,
    required this.x,
    required this.y,
    required this.z,
    required this.visibility,
    this.presence = 1.0,
    this.wx = 0,
    this.wy = 0,
    this.wz = 0,
  });

  // ─── MediaPipe landmark indices ───────────────────────────────────────────
  static const int NOSE = 0;
  static const int LEFT_EYE_INNER = 1;
  static const int LEFT_EYE = 2;
  static const int LEFT_EYE_OUTER = 3;
  static const int RIGHT_EYE_INNER = 4;
  static const int RIGHT_EYE = 5;
  static const int RIGHT_EYE_OUTER = 6;
  static const int LEFT_EAR = 7;
  static const int RIGHT_EAR = 8;
  static const int MOUTH_LEFT = 9;
  static const int MOUTH_RIGHT = 10;
  static const int LEFT_SHOULDER = 11;
  static const int RIGHT_SHOULDER = 12;
  static const int LEFT_ELBOW = 13;
  static const int RIGHT_ELBOW = 14;
  static const int LEFT_WRIST = 15;
  static const int RIGHT_WRIST = 16;
  static const int LEFT_PINKY = 17;
  static const int RIGHT_PINKY = 18;
  static const int LEFT_INDEX = 19;
  static const int RIGHT_INDEX = 20;
  static const int LEFT_THUMB = 21;
  static const int RIGHT_THUMB = 22;
  static const int LEFT_HIP = 23;
  static const int RIGHT_HIP = 24;
  static const int LEFT_KNEE = 25;
  static const int RIGHT_KNEE = 26;
  static const int LEFT_ANKLE = 27;
  static const int RIGHT_ANKLE = 28;
  static const int LEFT_HEEL = 29;
  static const int RIGHT_HEEL = 30;
  static const int LEFT_FOOT_INDEX = 31;
  static const int RIGHT_FOOT_INDEX = 32;

  static const int count = 33;

  static const List<String> names = [
    'Nose', 'Left Eye Inner', 'Left Eye', 'Left Eye Outer', 'Right Eye Inner',
    'Right Eye', 'Right Eye Outer', 'Left Ear', 'Right Ear', 'Mouth Left',
    'Mouth Right', 'Left Shoulder', 'Right Shoulder', 'Left Elbow',
    'Right Elbow', 'Left Wrist', 'Right Wrist', 'Left Pinky', 'Right Pinky',
    'Left Index', 'Right Index', 'Left Thumb', 'Right Thumb', 'Left Hip',
    'Right Hip', 'Left Knee', 'Right Knee', 'Left Ankle', 'Right Ankle',
    'Left Heel', 'Right Heel', 'Left Foot Index', 'Right Foot Index',
  ];

  String get name => index < names.length ? names[index] : 'Landmark $index';

  /// Visibility threshold below which a landmark is treated as unobserved.
  static double reliabilityThreshold = 0.5;

  bool get isReliable => visibility >= reliabilityThreshold;

  /// True when the landmark lies inside the frame with a small margin.
  bool get isInFrame => x >= 0.0 && x <= 1.0 && y >= 0.0 && y <= 1.0;

  @override
  String toString() =>
      'PoseLandmark($name, x=${x.toStringAsFixed(3)}, y=${y.toStringAsFixed(3)}, '
      'vis=${visibility.toStringAsFixed(2)})';
}

/// One processed camera frame: 33 landmarks plus the geometry needed to map
/// them onto the on-screen preview.
class PoseFrame {
  final List<PoseLandmark> landmarks;

  /// Size of the upright analysis image the normalised coordinates refer to.
  final Size imageSize;

  /// True for the front camera: the preview is mirrored, so x must be flipped
  /// when drawing.
  final bool mirrored;

  /// Monotonic frame timestamp from the native side (milliseconds).
  final int timestampMs;

  /// End-to-end latency from frame capture to result (milliseconds).
  final int inferenceMs;

  PoseFrame({
    required this.landmarks,
    required this.imageSize,
    required this.mirrored,
    required this.timestampMs,
    required this.inferenceMs,
  });

  bool get hasPose => landmarks.length == PoseLandmark.count;

  /// True when world (metric) landmarks were provided for this frame. Decided
  /// per frame: an individual landmark may legitimately sit at the world
  /// origin (the hip centre).
  late final bool hasWorld = landmarks.any((l) => l.wx != 0 || l.wy != 0 || l.wz != 0);

  PoseLandmark operator [](int i) => landmarks[i];
}

/// Parses the compact native payload: `landmarks` is a flat Float64List of
/// [x, y, z, visibility, presence] × 33 and `worldLandmarks` is [x, y, z] × 33.
List<PoseLandmark> parseLandmarkArrays(List<double> norm, List<double>? world) {
  final n = norm.length ~/ 5;
  final hasWorld = world != null && world.length >= n * 3;
  return List<PoseLandmark>.generate(n, (i) {
    final o = i * 5;
    final w = i * 3;
    return PoseLandmark(
      index: i,
      x: norm[o],
      y: norm[o + 1],
      z: norm[o + 2],
      visibility: norm[o + 3],
      presence: norm[o + 4],
      wx: hasWorld ? world[w] : 0,
      wy: hasWorld ? world[w + 1] : 0,
      wz: hasWorld ? world[w + 2] : 0,
    );
  }, growable: false);
}

List<double> asDoubleList(dynamic v) {
  if (v is Float64List) return v;
  if (v is List) return v.map((e) => (e as num).toDouble()).toList();
  return const [];
}
