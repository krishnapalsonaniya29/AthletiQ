// AthletIQ - Reference ("ghost") skeleton for posture guidance
//
// GhostPosePainter draws the exercise's starting pose as a white line
// skeleton directly over the camera preview, anchored at the user's hips and
// scaled to the user's torso length, so the user can line their own (coloured)
// skeleton up with it. TargetPoseDemo is a small card that animates one full
// repetition (start ↔ peak) with the same stick figure.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../biomechanics/target_pose.dart';
import '../models/pose_landmark.dart';
import 'skeleton_painter.dart';

typedef _L = PoseLandmark;

class GhostPosePainter extends CustomPainter {
  GhostPosePainter({required this.pose, required this.data}) : super(repaint: data);

  final TargetPose pose;
  final ValueListenable<SkeletonOverlayData> data;

  @override
  void paint(Canvas canvas, Size size) {
    final d = data.value;
    if (!d.showGhost) return;

    final joints = pose.joints();
    var scale = size.shortestSide * 0.16;
    final bounds = TargetPose.bounds([joints]);
    var anchor = size.center(Offset.zero) - bounds.center * scale;
    var flip = false;

    // Anchor to the user's body when the torso is visible.
    final f = d.frame;
    if (f != null && f.hasPose) {
      final map = previewMapper(f, size);
      Offset? mid(int a, int b) {
        final la = f[a], lb = f[b];
        if (la.isReliable && lb.isReliable) return (map(la) + map(lb)) / 2;
        if (la.isReliable) return map(la);
        if (lb.isReliable) return map(lb);
        return null;
      }

      final hip = mid(_L.LEFT_HIP, _L.RIGHT_HIP);
      final sh = mid(_L.LEFT_SHOULDER, _L.RIGHT_SHOULDER);
      if (hip != null && sh != null) {
        final torsoPx = (sh - hip).distance;
        if (torsoPx > 25) {
          scale = torsoPx;
          anchor = hip;
          if (pose.view == PoseView.side) {
            // Face the same way as the user: compare head direction.
            final head = f[_L.NOSE].isReliable ? map(f[_L.NOSE]) : sh;
            final userDir = (head.dx - hip.dx).sign;
            final ghostDir = (joints[_L.NOSE]!.dx).sign;
            flip = userDir != 0 && ghostDir != 0 && userDir != ghostDir;
          }
        }
      }
    }

    Offset p(int i) {
      final j = joints[i]!;
      return anchor + Offset(flip ? -j.dx : j.dx, j.dy) * scale;
    }

    final halo = Paint()
      ..color = Colors.black.withValues(alpha: 0.35)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    final faint = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (final c in TargetPose.connections) {
      final isFar = pose.view == PoseView.side &&
          (TargetPose.farSide.contains(c[0]) || TargetPose.farSide.contains(c[1]));
      canvas.drawLine(p(c[0]), p(c[1]), halo);
      canvas.drawLine(p(c[0]), p(c[1]), isFar ? faint : line);
    }

    // Head.
    final headPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = Colors.white.withValues(alpha: 0.85);
    canvas.drawCircle(p(_L.NOSE), scale * 0.2, headPaint);

    // Joints: hollow white, red where the posture check is failing.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Colors.white;
    final fill = Paint()..style = PaintingStyle.fill;
    for (final i in joints.keys) {
      if (i == _L.NOSE) continue;
      final flagged = d.flaggedJoints.contains(i);
      final r = flagged ? 8.0 : 5.0;
      if (flagged) canvas.drawCircle(p(i), r, fill..color = const Color(0xFFEF4444));
      canvas.drawCircle(p(i), r, ring);
    }
  }

  @override
  bool shouldRepaint(covariant GhostPosePainter old) => old.pose != pose || old.data != data;
}

/// Animated stick-figure demonstration of one repetition
/// (start → peak → start), with the counted joint angle drawn as a live arc.
///
/// [compact] is the small see-through card shown over the camera; tapping it
/// calls [onTap] (the workout screen opens [showTargetPoseDemoSheet]).
class TargetPoseDemo extends StatefulWidget {
  const TargetPoseDemo({
    super.key,
    required this.poses,
    this.startLabel = 'Start',
    this.peakLabel = 'Peak',
    this.angleLabel,
    this.compact = true,
    this.onTap,
  });

  final ExercisePoses poses;
  final String startLabel;
  final String peakLabel;
  final String? angleLabel;
  final bool compact;
  final VoidCallback? onTap;

  @override
  State<TargetPoseDemo> createState() => _TargetPoseDemoState();
}

class _TargetPoseDemoState extends State<TargetPoseDemo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))
    ..repeat();

  // Hold at the start, move, hold at the peak, move back.
  late final Animation<double> _t = TweenSequence<double>([
    TweenSequenceItem(tween: ConstantTween(0), weight: 20),
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 30),
    TweenSequenceItem(tween: ConstantTween(1), weight: 20),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 30),
  ]).animate(_c);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    final figure = CustomPaint(
      painter: _DemoPainter(widget.poses, _t, dark: compact, angleLabel: widget.angleLabel),
    );
    final caption = AnimatedBuilder(
      animation: _t,
      builder: (_, _) {
        final v = _t.value;
        final step = v < 0.05 ? 1 : (v > 0.95 ? 2 : 0);
        final text = switch (step) {
          1 => '1 · ${widget.startLabel}',
          2 => '2 · ${widget.peakLabel}',
          _ => _c.value < 0.5 ? 'Move to ${widget.peakLabel.toLowerCase()}' : 'Return to start',
        };
        return Row(mainAxisSize: MainAxisSize.min, children: [
          for (final i in [1, 2])
            Container(
              width: 6,
              height: 6,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: step == i ? _amber : (compact ? Colors.white38 : AppTheme.lightBlue),
              ),
            ),
          const SizedBox(width: 2),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10 : 14,
                fontWeight: FontWeight.w600,
                color: compact ? Colors.white : AppTheme.primaryText,
              ),
            ),
          ),
        ]);
      },
    );

    if (!compact) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: AspectRatio(aspectRatio: 1, child: figure)),
        const SizedBox(height: 8),
        caption,
      ]);
    }

    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        width: 104,
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.32),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 92, height: 92, child: figure),
          const SizedBox(height: 4),
          caption,
          const SizedBox(height: 2),
          const Text('Tap to enlarge', style: TextStyle(fontSize: 8.5, color: Colors.white60)),
        ]),
      ),
    );
  }
}

const _amber = Color(0xFFFBBF24);

/// Larger demonstration with captions and the camera set-up tip.
Future<void> showTargetPoseDemoSheet(
  BuildContext context, {
  required String exerciseName,
  required ExercisePoses poses,
  required String startLabel,
  required String peakLabel,
  required String angleLabel,
  required String setupTip,
  required String countingRule,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 12),
          Text(exerciseName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 260, maxHeight: MediaQuery.of(ctx).size.height * 0.4),
              child: TargetPoseDemo(
                poses: poses,
                startLabel: startLabel,
                peakLabel: peakLabel,
                angleLabel: angleLabel,
                compact: false,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _tipRow(Icons.straighten, countingRule),
          _tipRow(Icons.phone_android, setupTip),
          _tipRow(Icons.accessibility_new, 'Line up with the white outline on the camera to start.'),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 46),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Got it'),
            ),
          ),
        ]),
      ),
    ),
  );
}

Widget _tipRow(IconData icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 18, color: AppTheme.primaryBlue),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13, color: AppTheme.primaryText, height: 1.3))),
      ]),
    );

class _DemoPainter extends CustomPainter {
  _DemoPainter(this.poses, this.t, {required this.dark, this.angleLabel}) : super(repaint: t);

  final ExercisePoses poses;
  final Animation<double> t;
  final bool dark;
  final String? angleLabel;

  @override
  void paint(Canvas canvas, Size size) {
    final a = poses.demoStart.joints();
    final b = poses.demoPeak.joints();
    final bounds = TargetPose.bounds([a, b]);
    final scale = math.min(size.width / bounds.width, size.height / bounds.height);
    final offset = Offset(
      (size.width - bounds.width * scale) / 2 - bounds.left * scale,
      (size.height - bounds.height * scale) / 2 - bounds.top * scale,
    );
    final joints = poses.demoStart.lerp(poses.demoPeak, t.value).joints();
    Offset p(int i) => offset + joints[i]! * scale;

    final main = dark ? Colors.white : AppTheme.primaryBlue;
    final w = math.max(2.5, scale * 0.09);

    // Floor line under the lowest point of either keyframe.
    var floor = -double.infinity;
    for (final m in [a, b]) {
      for (final o in m.values) {
        floor = math.max(floor, o.dy);
      }
    }
    final fy = offset.dy + floor * scale + w;
    canvas.drawLine(Offset(size.width * 0.05, fy), Offset(size.width * 0.95, fy),
        Paint()..color = main.withValues(alpha: 0.25)..strokeWidth = 1.5..strokeCap = StrokeCap.round);

    // Limbs: far side faded, counted segments highlighted.
    final aj = poses.angleJoints;
    bool counted(List<int> c) => (c.contains(aj[1]) && (c.contains(aj[0]) || c.contains(aj[2])));
    final side = poses.demoStart.view == PoseView.side;
    for (final c in TargetPose.connections) {
      final isFar = side && (TargetPose.farSide.contains(c[0]) || TargetPose.farSide.contains(c[1]));
      final paint = Paint()
        ..strokeWidth = isFar ? w * 0.8 : w
        ..strokeCap = StrokeCap.round
        ..color = counted(c) ? _amber : main.withValues(alpha: isFar ? 0.35 : 0.95);
      canvas.drawLine(p(c[0]), p(c[1]), paint);
    }

    // Head (filled) and neck.
    final headCentre = p(_L.NOSE);
    canvas.drawCircle(headCentre, scale * 0.19, Paint()..color = main.withValues(alpha: 0.95));

    // Counted-angle arc at the vertex joint.
    final va = p(aj[0]), vb = p(aj[1]), vc = p(aj[2]);
    final a1 = math.atan2(va.dy - vb.dy, va.dx - vb.dx);
    final a2 = math.atan2(vc.dy - vb.dy, vc.dx - vb.dx);
    var sweep = a2 - a1;
    while (sweep > math.pi) {
      sweep -= 2 * math.pi;
    }
    while (sweep < -math.pi) {
      sweep += 2 * math.pi;
    }
    final r = scale * 0.32;
    canvas.drawArc(Rect.fromCircle(center: vb, radius: r), a1, sweep, true,
        Paint()..color = _amber.withValues(alpha: 0.25));
    canvas.drawArc(Rect.fromCircle(center: vb, radius: r), a1, sweep, false,
        Paint()..color = _amber..style = PaintingStyle.stroke..strokeWidth = 2);
    canvas.drawCircle(vb, w * 0.9, Paint()..color = _amber);

    final deg = (sweep.abs() * 180 / math.pi).round();
    final label = angleLabel == null ? '$deg°' : '$angleLabel $deg°';
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          fontSize: math.max(9, scale * 0.2),
          fontWeight: FontWeight.w700,
          color: dark ? Colors.white : AppTheme.primaryText,
          shadows: dark ? const [Shadow(blurRadius: 3)] : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Place the label on the outside of the angle.
    final mid = a1 + sweep / 2;
    var pos = vb - Offset(math.cos(mid), math.sin(mid)) * (r + tp.height) - Offset(tp.width / 2, tp.height / 2);
    pos = Offset(pos.dx.clamp(0, size.width - tp.width), pos.dy.clamp(0, size.height - tp.height));
    tp.paint(canvas, pos);
  }

  @override
  bool shouldRepaint(covariant _DemoPainter old) => old.poses != poses || old.dark != dark;
}
