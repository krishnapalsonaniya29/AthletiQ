// AthletIQ - Live Workout Screen
//
// Start Exercise → camera permission → native CameraX preview (platform view)
// → MediaPipe Pose Landmarker (native) → landmarks over EventChannel →
// ExerciseAnalyzer (posture validation, rep FSM, form scoring) → HUD.
//
// Per-frame data flows through ValueNotifiers so only the skeleton overlay
// and HUD widgets repaint on each camera frame; setState is reserved for
// screen-level state changes (permission, camera status, pause).
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../biomechanics/exercise_analyzer.dart';
import '../../pose_detection/services/pose_detection_service.dart';
import '../../pose_detection/widgets/skeleton_painter.dart';
import '../../pose_detection/widgets/target_pose_painter.dart';
import '../../providers.dart';

enum _CameraState { checkingPermission, permissionDenied, starting, live, error, unsupported }

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> with WidgetsBindingObserver {
  final PoseDetectionService _pose = PoseDetectionService();
  final ValueNotifier<SkeletonOverlayData> _overlay = ValueNotifier(SkeletonOverlayData.empty);
  final ValueNotifier<AnalysisSnapshot> _hud = ValueNotifier(AnalysisSnapshot.initial);

  ExerciseAnalyzer? _analyzer;
  StreamSubscription<PoseEvent>? _sub;
  Timer? _staleTimer;
  DateTime _lastEventAt = DateTime.now();

  _CameraState _camera = _CameraState.checkingPermission;
  String? _cameraError;
  bool _platformViewCreated = false;
  bool _paused = false;
  bool _finishing = false;

  // Active-duration accounting (excludes paused time).
  final Stopwatch _activeTime = Stopwatch();

  late final String _exerciseName;
  late final int _targetReps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final prov = Provider.of<WorkoutProvider>(context, listen: false);
    _exerciseName = prov.currentExercise?['name']?.toString() ?? 'Workout';
    _targetReps = prov.targetReps;

    final type = exerciseTypeFromName(_exerciseName);
    if (type == null || defaultTargetPlatform != TargetPlatform.android) {
      _camera = _CameraState.unsupported;
      return;
    }
    _analyzer = ExerciseAnalyzer(type: type, targetReps: _targetReps);
    _ensurePermission();
  }

  // ─── Camera lifecycle ────────────────────────────────────────────────────

  Future<void> _ensurePermission() async {
    if (_camera != _CameraState.checkingPermission) {
      setState(() => _camera = _CameraState.checkingPermission);
    }
    try {
      final granted = await _pose.hasCameraPermission() || await _pose.requestCameraPermission();
      if (!mounted) return;
      setState(() => _camera = granted ? _CameraState.starting : _CameraState.permissionDenied);
      // If the preview view already exists (retry path), start right away.
      if (granted && _platformViewCreated) _startCamera();
    } on PlatformException catch (e) {
      _fail(e.message ?? 'Unable to request camera permission');
    }
  }

  void _onPlatformViewCreated(int _) {
    _platformViewCreated = true;
    _startCamera();
  }

  Future<void> _startCamera() async {
    if (_finishing) return;
    setState(() {
      _camera = _CameraState.starting;
      _cameraError = null;
    });
    await _sub?.cancel();
    _sub = _pose.events.listen(_onPoseEvent, onError: (Object e) => _fail('Landmark stream error: $e'));
    try {
      await _pose.start(const PoseDetectorConfig(lensFacing: 'front'));
      if (!mounted) return;
      setState(() => _camera = _CameraState.live);
      if (!_paused) _activeTime.start();
      if (!_paused && _analyzer?.stage == WorkoutStage.validating) {
        _overlay.value = const SkeletonOverlayData(showGhost: true);
      }
      _staleTimer?.cancel();
      _staleTimer = Timer.periodic(const Duration(milliseconds: 300), (_) {
        // Never show a skeleton that is older than ~0.5 s.
        if (_overlay.value.frame != null &&
            DateTime.now().difference(_lastEventAt) > const Duration(milliseconds: 500)) {
          _overlay.value = SkeletonOverlayData(showGhost: _overlay.value.showGhost);
        }
      });
    } on PoseDetectionException catch (e) {
      _fail(e.message);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    _activeTime.stop();
    setState(() {
      _camera = _CameraState.error;
      _cameraError = message;
    });
  }

  void _onPoseEvent(PoseEvent event) {
    if (!mounted || _paused || _finishing) return;
    final analyzer = _analyzer!;
    _lastEventAt = DateTime.now();
    switch (event) {
      case PoseDetected(:final frame):
        final snap = analyzer.onFrame(frame);
        _overlay.value = SkeletonOverlayData(
          frame: frame,
          flaggedJoints: snap.flaggedJoints,
          showGhost: snap.stage == WorkoutStage.validating,
        );
        _hud.value = snap;
        if (snap.stage == WorkoutStage.complete) _finish();
      case NoPoseDetected(:final timestampMs):
        _overlay.value = SkeletonOverlayData(showGhost: analyzer.stage == WorkoutStage.validating);
        _hud.value = analyzer.onNoPose(timestampMs);
      case PoseError(:final message):
        debugPrint('[Workout] pose error: $message');
    }
  }

  // ─── Pause / resume / end ────────────────────────────────────────────────

  Future<void> _pause() async {
    if (_paused || _camera != _CameraState.live) return;
    setState(() => _paused = true);
    _activeTime.stop();
    _overlay.value = SkeletonOverlayData.empty;
    try {
      await _pose.pause();
    } catch (_) {}
  }

  Future<void> _resume() async {
    if (!_paused) return;
    _analyzer?.requireRevalidation();
    _hud.value = AnalysisSnapshot.initial;
    _overlay.value = const SkeletonOverlayData(showGhost: true);
    setState(() => _paused = false);
    try {
      await _pose.resume();
    } catch (_) {}
    if (_camera == _CameraState.live) _activeTime.start();
  }

  Future<void> _confirmEnd() async {
    if (_finishing) return;
    final reps = _analyzer?.reps ?? 0;
    final wasPaused = _paused;
    await _pause();
    if (!mounted) return;
    final end = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('End workout?'),
        content: Text(reps >= _targetReps
            ? 'Your workout will be saved.'
            : 'You have completed $reps of $_targetReps reps. The session will be saved as incomplete.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep Going')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('End Workout', style: TextStyle(color: AppTheme.errorColor)),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (end == true) {
      _finish();
    } else if (!wasPaused) {
      _resume();
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _activeTime.stop();
    _staleTimer?.cancel();
    await _sub?.cancel();
    _sub = null;
    await _pose.stop();
    if (!mounted) return;

    final prov = Provider.of<WorkoutProvider>(context, listen: false);
    final analyzer = _analyzer;
    if (analyzer != null) {
      prov.finalizeSession(
        summary: analyzer.buildSummary(),
        activeDurationSeconds: _activeTime.elapsed.inSeconds,
      );
    }
    Navigator.pushReplacementNamed(context, AppConstants.workoutSummaryRoute);
  }

  /// Leave without a summary (only when nothing was tracked / unsupported).
  void _exitWithoutSaving() {
    _finishing = true;
    _pose.stop();
    Navigator.pop(context);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // CameraX releases the camera when the activity stops and reopens it on
    // return; pause analysis so nothing is counted while the app is hidden.
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _pause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _staleTimer?.cancel();
    _sub?.cancel();
    if (!_finishing) _pose.stop();
    _overlay.dispose();
    _hud.dispose();
    super.dispose();
  }

  // ─── UI ──────────────────────────────────────────────────────────────────
  //
  // Minimal HUD over the camera: everything is small and see-through so the
  // user's body stays visible. Details are one tap away (bottom bar expands,
  // demo card enlarges) instead of permanently on screen.

  bool _detailsOpen = false;

  bool get _hasTrackedAnything => (_analyzer?.reps ?? 0) > 0 || _activeTime.elapsed.inSeconds > 0;

  String get _countingRule {
    final a = _analyzer!;
    final t = a.config.rep;
    final label = a.rules.signalLabel.toLowerCase();
    final cmp = t.inverted ? ('below', 'above') : ('above', 'below');
    return 'A rep counts when your $label angle starts ${cmp.$1} ${t.topEnter.round()}°, '
        'goes ${cmp.$2} ${t.bottomEnter.round()}°, and returns ${cmp.$1} ${t.topEnter.round()}°.';
  }

  void _openDemo() {
    final a = _analyzer;
    if (a == null) return;
    showTargetPoseDemoSheet(
      context,
      exerciseName: _exerciseName,
      poses: a.poses,
      startLabel: a.rules.phaseLabels[0],
      peakLabel: a.rules.phaseLabels[2],
      angleLabel: a.rules.signalLabel,
      setupTip: a.rules.setupTip,
      countingRule: _countingRule,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cameraUp = _camera == _CameraState.starting || _camera == _CameraState.live;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_camera == _CameraState.live || _hasTrackedAnything) {
          _confirmEnd();
        } else {
          _exitWithoutSaving();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (cameraUp || (_camera == _CameraState.error && _platformViewCreated))
              AndroidView(
                viewType: PoseDetectionService.viewType,
                layoutDirection: TextDirection.ltr,
                onPlatformViewCreated: _onPlatformViewCreated,
              ),
            if (_analyzer != null && cameraUp)
              IgnorePointer(
                child: CustomPaint(
                  painter: GhostPosePainter(pose: _analyzer!.poses.ghost, data: _overlay),
                  size: Size.infinite,
                ),
              ),
            IgnorePointer(child: CustomPaint(painter: SkeletonPainter(_overlay), size: Size.infinite)),
            _buildBody(),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_camera) {
      case _CameraState.unsupported:
        return _StatusPanel(
          icon: Icons.videocam_off_outlined,
          title: 'AI tracking unavailable',
          message: defaultTargetPlatform != TargetPlatform.android
              ? 'Live pose tracking currently runs on Android devices only.'
              : 'Real-time tracking is not available for this exercise yet.',
          actionLabel: 'Back',
          onAction: _exitWithoutSaving,
        );
      case _CameraState.checkingPermission:
        return const _StatusPanel(
            icon: Icons.camera_alt_outlined, title: 'Camera access', message: 'Requesting camera permission…', loading: true);
      case _CameraState.permissionDenied:
        return _StatusPanel(
          icon: Icons.no_photography_outlined,
          title: 'Camera permission needed',
          message: 'AthletIQ needs the camera to detect your body and count repetitions. Video stays on your device.',
          actionLabel: 'Grant Permission',
          onAction: _ensurePermission,
          secondaryLabel: 'Back',
          onSecondary: _exitWithoutSaving,
        );
      case _CameraState.error:
        return _StatusPanel(
          icon: Icons.error_outline,
          title: 'Camera could not start',
          message: _cameraError ?? 'Unknown error',
          actionLabel: 'Retry',
          onAction: _platformViewCreated ? _startCamera : _ensurePermission,
          secondaryLabel: 'Back',
          onSecondary: _hasTrackedAnything ? _confirmEnd : _exitWithoutSaving,
        );
      case _CameraState.starting:
      case _CameraState.live:
        return _buildHud();
    }
  }

  Widget _buildHud() {
    final a = _analyzer!;
    final live = _camera == _CameraState.live;
    return Stack(children: [
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: Column(children: [
            ValueListenableBuilder<AnalysisSnapshot>(
              valueListenable: _hud,
              builder: (_, s, _) => _TopBar(
                exerciseName: _exerciseName,
                status: !live
                    ? 'Starting camera…'
                    : _paused
                        ? 'Paused'
                        : switch (s.stage) {
                            WorkoutStage.validating => 'Get into position',
                            WorkoutStage.tracking => s.phaseLabel,
                            WorkoutStage.complete => 'Completed',
                          },
                reps: s.reps,
                target: _targetReps,
                onClose: _confirmEnd,
              ),
            ),
            const SizedBox(height: 8),
            // Demo: small card while getting into position, a round button afterwards.
            if (live && !_paused)
              Align(
                alignment: Alignment.centerRight,
                child: ValueListenableBuilder<AnalysisSnapshot>(
                  valueListenable: _hud,
                  builder: (_, s, _) => AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: s.stage == WorkoutStage.validating
                        ? TargetPoseDemo(
                            key: const ValueKey('demo-card'),
                            poses: a.poses,
                            startLabel: a.rules.phaseLabels[0],
                            peakLabel: a.rules.phaseLabels[2],
                            onTap: _openDemo,
                          )
                        : _RoundGlassButton(
                            key: const ValueKey('demo-btn'),
                            icon: Icons.accessibility_new,
                            tooltip: 'How to do it',
                            onTap: _openDemo,
                          ),
                  ),
                ),
              ),
            const Spacer(),
            if (!live)
              const _Glass(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  SizedBox(width: 10),
                  Text('Starting camera & AI pose model…', style: TextStyle(color: Colors.white, fontSize: 13)),
                ]),
              )
            else if (!_paused)
              ValueListenableBuilder<AnalysisSnapshot>(
                valueListenable: _hud,
                builder: (_, s, _) => _BottomBar(
                  snap: s,
                  setupTip: a.rules.setupTip,
                  expanded: _detailsOpen,
                  onToggle: () => setState(() => _detailsOpen = !_detailsOpen),
                  onPause: _pause,
                ),
              ),
          ]),
        ),
      ),
      if (_paused) _PausedOverlay(onResume: _resume, onEnd: _confirmEnd),
    ]);
  }
}

// ─── Widgets ─────────────────────────────────────────────────────────────────

/// See-through dark surface used for every HUD element.
class _Glass extends StatelessWidget {
  const _Glass({required this.child, this.padding = const EdgeInsets.all(10), this.radius = 16});
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.38),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
        ),
        child: child,
      );
}

class _RoundGlassButton extends StatelessWidget {
  const _RoundGlassButton({super.key, required this.icon, required this.onTap, this.tooltip});
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip ?? '',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.black.withValues(alpha: 0.38),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
        ),
      );
}

const _shadow = [Shadow(blurRadius: 6, color: Colors.black54)];

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.exerciseName,
    required this.status,
    required this.reps,
    required this.target,
    required this.onClose,
  });
  final String exerciseName;
  final String status;
  final int reps;
  final int target;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      _RoundGlassButton(icon: Icons.close_rounded, tooltip: 'End workout', onTap: onClose),
      const SizedBox(width: 10),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(exerciseName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700, shadows: _shadow)),
          Text(status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w500, shadows: _shadow)),
        ]),
      ),
      _Glass(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: TweenAnimationBuilder<double>(
          key: ValueKey(reps), // pulse on every new rep
          tween: Tween(begin: reps == 0 ? 0 : 1, end: 0),
          duration: const Duration(milliseconds: 600),
          builder: (_, v, _) => Text.rich(
            TextSpan(children: [
              TextSpan(
                text: reps.toString().padLeft(2, '0'),
                style: TextStyle(
                  fontSize: 26 + 6 * v,
                  fontWeight: FontWeight.w800,
                  color: Color.lerp(Colors.white, AppTheme.successColor, v),
                ),
              ),
              TextSpan(
                text: '/${target.toString().padLeft(2, '0')}',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.white70),
              ),
            ]),
          ),
        ),
      ),
    ]);
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.snap,
    required this.setupTip,
    required this.expanded,
    required this.onToggle,
    required this.onPause,
  });

  final AnalysisSnapshot snap;
  final String setupTip;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onPause;

  static Color _levelColor(FeedbackLevel l) => switch (l) {
        FeedbackLevel.success => AppTheme.successColor,
        FeedbackLevel.warning => AppTheme.warningColor,
        FeedbackLevel.error => AppTheme.errorColor,
        FeedbackLevel.info => const Color(0xFF60A5FA),
      };

  @override
  Widget build(BuildContext context) {
    final s = snap;
    final validating = s.stage == WorkoutStage.validating;

    // Ring: posture match while validating, live form accuracy afterwards.
    final double? ringValue = validating ? s.postureScore : s.formAccuracy;
    final ringLabel = validating ? 'POSE' : 'FORM';
    final ringColor = ringValue == null
        ? Colors.white54
        : ringValue >= (validating ? 75 : 80)
            ? AppTheme.successColor
            : ringValue >= 60
                ? AppTheme.warningColor
                : AppTheme.errorColor;

    final String sub;
    if (validating) {
      sub = switch (s.validation) {
        ValidationStatus.checking => 'Hold still… ${(s.holdProgress * 100).round()}%',
        ValidationStatus.aligning => 'Match the white outline · 75% needed',
        _ => 'Tap for set-up tips',
      };
    } else if (s.signal != null) {
      sub = '${s.signal!.label} ${s.signal!.angle.round()}° · ${s.signal!.target}';
    } else {
      sub = s.formReason;
    }

    return GestureDetector(
      onTap: onToggle,
      behavior: HitTestBehavior.opaque,
      child: _Glass(
        padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
        radius: 18,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            SizedBox(
              width: 44,
              height: 44,
              child: Stack(alignment: Alignment.center, children: [
                CircularProgressIndicator(
                  value: ((ringValue ?? 0) / 100).clamp(0.0, 1.0),
                  strokeWidth: 4,
                  backgroundColor: Colors.white24,
                  valueColor: AlwaysStoppedAnimation(ringColor),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(ringValue == null ? '--' : '${ringValue.round()}',
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w800, height: 1)),
                  Text(ringLabel, style: const TextStyle(color: Colors.white60, fontSize: 7, letterSpacing: 0.5)),
                ]),
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _levelColor(s.feedbackLevel)),
                  ),
                  Expanded(
                    child: Text(s.feedback,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600, height: 1.2)),
                  ),
                ]),
                const SizedBox(height: 2),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11)),
              ]),
            ),
            Icon(expanded ? Icons.expand_more : Icons.expand_less, color: Colors.white54, size: 20),
            IconButton(
              onPressed: onPause,
              tooltip: 'Pause',
              icon: const Icon(Icons.pause_rounded, color: Colors.white),
              visualDensity: VisualDensity.compact,
            ),
          ]),
          if (validating && s.validation == ValidationStatus.checking)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 4),
              child: LinearProgressIndicator(
                value: s.holdProgress,
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
                backgroundColor: Colors.white12,
                valueColor: const AlwaysStoppedAnimation(AppTheme.successColor),
              ),
            ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            alignment: Alignment.topCenter,
            child: expanded ? _details(s, validating) : const SizedBox(width: double.infinity),
          ),
        ]),
      ),
    );
  }

  Widget _details(AnalysisSnapshot s, bool validating) {
    const style = TextStyle(color: Colors.white, fontSize: 12.5);
    final rows = <Widget>[];
    if (validating) {
      rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.phone_android, size: 15, color: Colors.white70),
        const SizedBox(width: 6),
        Expanded(child: Text(setupTip, style: style)),
      ]));
      for (final c in s.postureChecks) {
        rows.add(Row(children: [
          Icon(c.score >= 75 ? Icons.check_circle : Icons.cancel,
              size: 15, color: c.score >= 75 ? AppTheme.successColor : AppTheme.errorColor),
          const SizedBox(width: 6),
          Expanded(child: Text(c.label, style: style)),
          Text('${c.score.round()}%', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ]));
      }
    } else {
      rows.add(Text('Form: ${s.formReason}', style: style));
      rows.add(Text('Correct reps: ${s.correctReps} of ${s.reps}', style: style));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Divider(color: Colors.white24, height: 1),
        const SizedBox(height: 6),
        for (final r in rows) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: r),
      ]),
    );
  }
}

class _PausedOverlay extends StatelessWidget {
  const _PausedOverlay({required this.onResume, required this.onEnd});
  final VoidCallback onResume;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black.withValues(alpha: 0.45),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(32),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.pause_circle_filled, size: 44, color: AppTheme.primaryBlue),
            const SizedBox(height: 6),
            const Text('Workout paused',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
            const SizedBox(height: 4),
            const Text('Your reps are saved. Your starting position is checked again when you resume.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppTheme.secondaryText)),
            const SizedBox(height: 14),
            Row(mainAxisSize: MainAxisSize.min, children: [
              OutlinedButton(
                onPressed: onEnd,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.errorColor,
                  side: const BorderSide(color: AppTheme.errorColor),
                ),
                child: const Text('End Workout'),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                onPressed: onResume,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Text('Resume'),
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primaryBlue, foregroundColor: Colors.white),
              ),
            ]),
          ]),
        ),
      );
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.icon,
    required this.title,
    required this.message,
    this.loading = false,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool loading;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.background,
      padding: const EdgeInsets.all(32),
      alignment: Alignment.center,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 80,
          height: 80,
          decoration: const BoxDecoration(color: AppTheme.lightBlue, shape: BoxShape.circle),
          child: Icon(icon, size: 40, color: AppTheme.primaryBlue),
        ),
        const SizedBox(height: 20),
        Text(title, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
        const SizedBox(height: 8),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: AppTheme.secondaryText, height: 1.4)),
        const SizedBox(height: 24),
        if (loading) const CircularProgressIndicator(color: AppTheme.primaryBlue),
        if (actionLabel != null)
          ElevatedButton(
            onPressed: onAction,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size(200, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(actionLabel!),
          ),
        if (secondaryLabel != null) TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
      ]),
    );
  }
}
