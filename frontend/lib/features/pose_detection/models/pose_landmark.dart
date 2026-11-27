// lib/features/pose_detection/models/pose_landmark.dart

/// Represents a single body landmark detected by MediaPipe Pose Landmarker.
class PoseLandmark {
  final int index;
  final double x;
  final double y;
  final double z;
  final double visibility;
  final double presence;

  const PoseLandmark({
    required this.index,
    required this.x,
    required this.y,
    required this.z,
    required this.visibility,
    this.presence = 1.0,
  });

  // ─── MediaPipe landmark index constants ───────────────────────────────────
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

  // ─── Human-readable names for each index ─────────────────────────────────
  static const Map<int, String> landmarkNames = {
    0: 'Nose',
    1: 'Left Eye Inner',
    2: 'Left Eye',
    3: 'Left Eye Outer',
    4: 'Right Eye Inner',
    5: 'Right Eye',
    6: 'Right Eye Outer',
    7: 'Left Ear',
    8: 'Right Ear',
    9: 'Mouth Left',
    10: 'Mouth Right',
    11: 'Left Shoulder',
    12: 'Right Shoulder',
    13: 'Left Elbow',
    14: 'Right Elbow',
    15: 'Left Wrist',
    16: 'Right Wrist',
    17: 'Left Pinky',
    18: 'Right Pinky',
    19: 'Left Index',
    20: 'Right Index',
    21: 'Left Thumb',
    22: 'Right Thumb',
    23: 'Left Hip',
    24: 'Right Hip',
    25: 'Left Knee',
    26: 'Right Knee',
    27: 'Left Ankle',
    28: 'Right Ankle',
    29: 'Left Heel',
    30: 'Right Heel',
    31: 'Left Foot Index',
    32: 'Right Foot Index',
  };

  // ─── Reliability ──────────────────────────────────────────────────────────

  /// Returns true when this landmark is considered reliably detected.
  bool get isReliable => visibility > 0.5;

  /// Returns true when both visibility AND presence scores are high.
  bool get isHighConfidence => visibility > 0.7 && presence > 0.7;

  String get name => landmarkNames[index] ?? 'Landmark $index';

  // ─── Serialisation ────────────────────────────────────────────────────────

  factory PoseLandmark.fromJson(Map<dynamic, dynamic> json, int index) {
    return PoseLandmark(
      index: index,
      x: (json['x'] as num).toDouble(),
      y: (json['y'] as num).toDouble(),
      z: (json['z'] as num).toDouble(),
      visibility: (json['visibility'] as num?)?.toDouble() ?? 0.0,
      presence: (json['presence'] as num?)?.toDouble() ?? 1.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'index': index,
        'x': x,
        'y': y,
        'z': z,
        'visibility': visibility,
        'presence': presence,
      };

  PoseLandmark copyWith({
    int? index,
    double? x,
    double? y,
    double? z,
    double? visibility,
    double? presence,
  }) {
    return PoseLandmark(
      index: index ?? this.index,
      x: x ?? this.x,
      y: y ?? this.y,
      z: z ?? this.z,
      visibility: visibility ?? this.visibility,
      presence: presence ?? this.presence,
    );
  }

  @override
  String toString() =>
      'PoseLandmark(index=$index, name=${name}, x=${x.toStringAsFixed(3)}, '
      'y=${y.toStringAsFixed(3)}, z=${z.toStringAsFixed(3)}, '
      'visibility=${visibility.toStringAsFixed(2)})';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PoseLandmark &&
          runtimeType == other.runtimeType &&
          index == other.index &&
          x == other.x &&
          y == other.y &&
          z == other.z &&
          visibility == other.visibility;

  @override
  int get hashCode =>
      index.hashCode ^ x.hashCode ^ y.hashCode ^ z.hashCode ^ visibility.hashCode;
}

/// Parses a full list of 33 landmarks from the native channel payload.
///
/// [data] is expected to be a List of Maps, one per landmark, in index order.
List<PoseLandmark> parseLandmarkList(List<dynamic> data) {
  return List<PoseLandmark>.generate(
    data.length,
    (i) => PoseLandmark.fromJson(data[i] as Map<dynamic, dynamic>, i),
  );
}
