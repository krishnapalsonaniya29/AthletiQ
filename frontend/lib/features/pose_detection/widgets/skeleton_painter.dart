// AthletIQ - Skeleton Painter for Pose Overlay
import 'package:material_ui/material_ui.dart';
import '../models/pose_landmark.dart';
import '../../../core/theme/app_theme.dart';

class SkeletonPainter extends CustomPainter {
  final List<PoseLandmark> landmarks;
  final Size imageSize;
  final bool isFrontCamera;

  SkeletonPainter(
      {required this.landmarks,
      required this.imageSize,
      this.isFrontCamera = false});

  static const List<List<int>> connections = [
    [11, 12],
    [11, 13],
    [13, 15],
    [12, 14],
    [14, 16],
    [11, 23],
    [12, 24],
    [23, 24],
    [23, 25],
    [25, 27],
    [24, 26],
    [26, 28],
    [27, 29],
    [28, 30],
    [29, 31],
    [30, 32],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (landmarks.isEmpty) return;

    final linePaint = Paint()
      ..color = AppTheme.primaryBlue
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = AppTheme.successColor
      ..style = PaintingStyle.fill;

    final lowConfDotPaint = Paint()
      ..color = Colors.grey
      ..style = PaintingStyle.fill;

    // Draw connections
    for (final conn in connections) {
      if (conn[0] >= landmarks.length || conn[1] >= landmarks.length) continue;
      final a = landmarks[conn[0]];
      final b = landmarks[conn[1]];
      if (!a.isReliable || !b.isReliable) continue;
      final pA = _transformPoint(a, size);
      final pB = _transformPoint(b, size);
      canvas.drawLine(pA, pB, linePaint);
    }

    // Draw joints
    for (final lm in landmarks) {
      if (lm.index > 10 || lm.index == 0) {
        // Skip face landmarks except nose
        final p = _transformPoint(lm, size);
        canvas.drawCircle(p, lm.isReliable ? 6 : 3,
            lm.isReliable ? dotPaint : lowConfDotPaint);
      }
    }
  }

  Offset _transformPoint(PoseLandmark landmark, Size widgetSize) {
    double x = landmark.x * widgetSize.width;
    final double y = landmark.y * widgetSize.height;
    if (isFrontCamera) x = widgetSize.width - x;
    return Offset(x, y);
  }

  @override
  bool shouldRepaint(covariant SkeletonPainter oldDelegate) => true;
}
