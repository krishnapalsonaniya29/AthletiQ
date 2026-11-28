// AthletIQ - Real-time skeleton overlay
//
// Maps normalised landmark coordinates (upright analysis frame) onto the
// preview widget using the same centre-crop "cover" transform as the native
// PreviewView (ScaleType.FILL_CENTER), and mirrors x for the front camera.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../models/pose_landmark.dart';

/// What the painter draws; held in a ValueNotifier so only the overlay
/// repaints on each camera frame.
class SkeletonOverlayData {
  final PoseFrame? frame;
  final Set<int> flaggedJoints;

  /// Draw the reference (ghost) starting pose – during posture validation.
  final bool showGhost;
  const SkeletonOverlayData({this.frame, this.flaggedJoints = const {}, this.showGhost = false});

  static const empty = SkeletonOverlayData();
}

/// Maps a normalised landmark onto a widget of [size] showing the camera
/// preview: centre-crop "cover" scaling (as PreviewView.FILL_CENTER) plus
/// horizontal mirroring for the front camera.
Offset Function(PoseLandmark) previewMapper(PoseFrame frame, Size size) {
  final img = frame.imageSize;
  final scale = math.max(size.width / img.width, size.height / img.height);
  final dx = (size.width - img.width * scale) / 2;
  final dy = (size.height - img.height * scale) / 2;
  return (l) {
    var x = l.x * img.width * scale + dx;
    final y = l.y * img.height * scale + dy;
    if (frame.mirrored) x = size.width - x;
    return Offset(x, y);
  };
}

class SkeletonPainter extends CustomPainter {
  SkeletonPainter(this.data) : super(repaint: data);

  final ValueListenable<SkeletonOverlayData> data;

  /// BlazePose topology (face, torso, arms, legs, feet).
  static const List<List<int>> connections = [
    // Face
    [0, 1], [1, 2], [2, 3], [3, 7], [0, 4], [4, 5], [5, 6], [6, 8], [9, 10],
    // Torso
    [11, 12], [11, 23], [12, 24], [23, 24],
    // Arms
    [11, 13], [13, 15], [12, 14], [14, 16],
    // Hands
    [15, 17], [15, 19], [15, 21], [17, 19], [16, 18], [16, 20], [16, 22], [18, 20],
    // Legs
    [23, 25], [25, 27], [24, 26], [26, 28],
    // Feet
    [27, 29], [29, 31], [27, 31], [28, 30], [30, 32], [28, 32],
  ];

  static const _bodyJoints = [0, 11, 12, 13, 14, 15, 16, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32];

  /// Below this visibility a landmark is not drawn at all.
  static const double _drawThreshold = 0.3;
  static const double _goodThreshold = 0.7;

  static const _blue = AppTheme.primaryBlue;
  static const _green = Color(0xFF22C55E);
  static const _yellow = Color(0xFFFACC15);
  static const _red = Color(0xFFEF4444);

  @override
  void paint(Canvas canvas, Size size) {
    final d = data.value;
    final frame = d.frame;
    if (frame == null || !frame.hasPose) return;

    final img = frame.imageSize;
    if (img.width <= 0 || img.height <= 0) return;
    final map = previewMapper(frame, size);

    final lm = frame.landmarks;
    final line = Paint()
      ..color = _blue.withValues(alpha: 0.9)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final faceLine = Paint()
      ..color = _blue.withValues(alpha: 0.6)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;

    for (final c in connections) {
      final a = lm[c[0]], b = lm[c[1]];
      if (a.visibility < 0.5 || b.visibility < 0.5) continue;
      canvas.drawLine(map(a), map(b), c[0] <= 10 && c[1] <= 10 ? faceLine : line);
    }

    final fill = Paint()..style = PaintingStyle.fill;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;

    for (final i in _bodyJoints) {
      final l = lm[i];
      if (l.visibility < _drawThreshold) continue;
      final Color color;
      if (d.flaggedJoints.contains(i) || l.visibility < 0.5) {
        color = _red; // form deviation or unreliable detection
      } else if (l.visibility < _goodThreshold) {
        color = _yellow; // questionable confidence
      } else {
        color = _green;
      }
      final p = map(l);
      final r = i == 0 ? 4.0 : 5.0;
      canvas.drawCircle(p, r, fill..color = color);
      canvas.drawCircle(p, r, ring);
    }
  }

  @override
  bool shouldRepaint(covariant SkeletonPainter old) => old.data != data;
}
