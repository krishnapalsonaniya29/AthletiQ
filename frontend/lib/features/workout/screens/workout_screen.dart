// AthletIQ - Live Workout Screen with On-Device AI Pose Detection & Biomechanics Engine
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../pose_detection/models/pose_landmark.dart';
import '../../pose_detection/services/pose_detection_service.dart';
import '../../pose_detection/widgets/skeleton_painter.dart';
import '../../biomechanics/exercise_analyzer.dart';
import '../../providers.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  final PoseDetectionService _poseService = PoseDetectionService();
  late ExerciseAnalyzer _analyzer;
  StreamSubscription<List<PoseLandmark>>? _landmarkSubscription;
  List<PoseLandmark> _latestLandmarks = [];
  ExerciseAnalysisResult? _latestResult;
  bool _isFrontCamera = false;
  String _activeFeedback = 'Initializing AI Pose Engine...';

  @override
  void initState() {
    super.initState();
    final workoutProv = Provider.of<WorkoutProvider>(context, listen: false);
    final exerciseName = workoutProv.currentExercise?['name'] ?? 'Squats';

    ExerciseType type = ExerciseType.squat;
    final lower = exerciseName.toString().toLowerCase();
    if (lower.contains('push')) {
      type = ExerciseType.pushup;
    } else if (lower.contains('curl')) {
      type = ExerciseType.bicepCurl;
    } else if (lower.contains('lunge')) {
      type = ExerciseType.lunge;
    }

    _analyzer = ExerciseAnalyzer(exerciseType: type);

    _startTracking(lower);
  }

  Future<void> _startTracking(String exerciseName) async {
    try {
      await _poseService.startDetection(exercise: exerciseName);
      _landmarkSubscription = _poseService.landmarkStream.listen((landmarks) {
        if (!mounted) return;
        final result = _analyzer.analyze(landmarks);

        setState(() {
          _latestLandmarks = landmarks;
          _latestResult = result;
          if (result.feedbackMessages.isNotEmpty) {
            _activeFeedback = result.feedbackMessages.first;
          }
        });

        final workoutProv =
            Provider.of<WorkoutProvider>(context, listen: false);
        if (result.repCount > workoutProv.completedReps) {
          final isCorrect = result.formAccuracy >= 70.0;
          workoutProv.addRep(isCorrect: isCorrect);
          workoutProv.updateFormAccuracy(_analyzer.averageFormAccuracy);

          if (workoutProv.isComplete) {
            _completeWorkout();
          }
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _activeFeedback = 'Camera/MediaPipe initialization error: $e';
        });
      }
    }
  }

  void _completeWorkout() async {
    await _stopTracking();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppConstants.workoutSummaryRoute);
  }

  Future<void> _stopTracking() async {
    await _landmarkSubscription?.cancel();
    _landmarkSubscription = null;
    await _poseService.stopDetection();
  }

  @override
  void dispose() {
    _stopTracking();
    super.dispose();
  }

  String _formatPhase(ExercisePhase phase) {
    switch (phase) {
      case ExercisePhase.squatStanding:
      case ExercisePhase.pushupPlank:
      case ExercisePhase.curlExtended:
      case ExercisePhase.lungeStanding:
        return 'Starting Posture';
      case ExercisePhase.squatDescending:
      case ExercisePhase.pushupDescending:
      case ExercisePhase.lungeDescending:
        return 'Descending Phase';
      case ExercisePhase.squatBottom:
      case ExercisePhase.pushupBottom:
      case ExercisePhase.curlContracted:
      case ExercisePhase.lungeBottom:
        return 'Peak Contraction';
      case ExercisePhase.squatAscending:
      case ExercisePhase.pushupAscending:
      case ExercisePhase.curlReturning:
      case ExercisePhase.lungeReturning:
        return 'Returning Phase';
      case ExercisePhase.curlCurling:
        return 'Curling Up';
      case ExercisePhase.postureValidating:
        return 'Validating Posture';
      default:
        return 'Ready';
    }
  }

  @override
  Widget build(BuildContext context) {
    final workoutProv = Provider.of<WorkoutProvider>(context);
    final size = MediaQuery.of(context).size;
    final isPostureValid = _latestResult?.isPostureValid ?? false;
    final postureScore = _latestResult?.postureMatchScore ?? 0.0;
    final currentPhase =
        _latestResult?.currentPhase ?? ExercisePhase.initializing;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Android Native Camera View via PlatformView
          const AndroidView(
            viewType: 'athletiq_camera_preview',
            layoutDirection: TextDirection.ltr,
          ),

          // 2. Real-Time BlazePose Skeleton CustomPainter Overlay
          CustomPaint(
            size: size,
            painter: SkeletonPainter(
              landmarks: _latestLandmarks,
              imageSize: size,
              isFrontCamera: _isFrontCamera,
            ),
          ),

          // 3. UI Overlay Controls and Biomechanical Heads-Up Display
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  // Top Status Bar: Exercise name, Target, and Stop button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.circle,
                                color: AppTheme.successColor, size: 10),
                            const SizedBox(width: 8),
                            Text(
                              workoutProv.currentExercise?['name'] ?? 'Workout',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('End Workout?'),
                              content: const Text(
                                  'Do you want to stop this workout early? Completed reps will be saved.'),
                              actions: [
                                TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: const Text('Resume')),
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _completeWorkout();
                                  },
                                  child: const Text('End Session',
                                      style: TextStyle(
                                          color: AppTheme.errorColor)),
                                ),
                              ],
                            ),
                          );
                        },
                        icon: const Icon(Icons.close_rounded,
                            color: Colors.white, size: 28),
                        style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.black.withValues(alpha: 0.5)),
                      ),
                    ],
                  ),

                  const Spacer(),

                  // Posture Matching Pre-Validation Banner (75% threshold requirement)
                  if (!isPostureValid)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: AppTheme.primaryBlue, width: 2),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.accessibility_new,
                                  color: AppTheme.primaryBlue),
                              SizedBox(width: 8),
                              Text(
                                'Starting Posture Calibration',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _activeFeedback,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: AppTheme.lightBlue, fontSize: 13),
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: (postureScore / 100).clamp(0.0, 1.0),
                            backgroundColor: Colors.grey.shade800,
                            valueColor: const AlwaysStoppedAnimation(
                                AppTheme.primaryBlue),
                            minHeight: 8,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Matching: ${postureScore.toInt()}% / 75% required (Hold 1s)',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                        ],
                      ),
                    ),

                  // Bottom HUD: Rep Counter, Form Accuracy, and Real-Time Form Feedback
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 10),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            // Repetition Count
                            Column(
                              children: [
                                Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Text(
                                      '${workoutProv.completedReps}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 38,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      ' / ${workoutProv.targetReps}',
                                      style: const TextStyle(
                                          color: Colors.white60, fontSize: 18),
                                    ),
                                  ],
                                ),
                                const Text('REPETITIONS',
                                    style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 10,
                                        letterSpacing: 1)),
                              ],
                            ),

                            // Vertical divider
                            Container(
                                height: 40, width: 1, color: Colors.white24),

                            // Form Accuracy
                            Column(
                              children: [
                                Text(
                                  '${_analyzer.averageFormAccuracy.toStringAsFixed(0)}%',
                                  style: TextStyle(
                                    color: _analyzer.averageFormAccuracy >= 80
                                        ? AppTheme.successColor
                                        : AppTheme.warningColor,
                                    fontSize: 34,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text('FORM ACCURACY',
                                    style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 10,
                                        letterSpacing: 1)),
                              ],
                            ),

                            // Vertical divider
                            Container(
                                height: 40, width: 1, color: Colors.white24),

                            // Current Exercise Phase
                            Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryBlue
                                        .withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    _formatPhase(currentPhase),
                                    style: const TextStyle(
                                        color: AppTheme.lightBlue,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text('PHASE',
                                    style: TextStyle(
                                        color: Colors.white60,
                                        fontSize: 10,
                                        letterSpacing: 1)),
                              ],
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Real-time dynamic coaching advice message
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline,
                                  color: AppTheme.lightBlue, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _activeFeedback,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
