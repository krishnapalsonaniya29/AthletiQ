// AthletIQ - Workout Summary Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../biomechanics/exercise_analyzer.dart' show WorkoutAnalysisSummary;
import '../../providers.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  const WorkoutSummaryScreen({super.key});

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  @override
  void initState() {
    super.initState();
    _saveSession();
  }

  Future<void> _saveSession() async {
    final workoutProv = Provider.of<WorkoutProvider>(context, listen: false);
    // endSession() is idempotent: rebuilding or revisiting this screen never
    // submits the same workout twice.
    await workoutProv.endSession();
    if (mounted) {
      // Refresh dashboard analytics in background
      Provider.of<DashboardProvider>(context, listen: false).refresh();
    }
  }

  static const _angleLabels = {
    'leftKnee': 'Left knee',
    'rightKnee': 'Right knee',
    'leftHip': 'Left hip',
    'rightHip': 'Right hip',
    'leftElbow': 'Left elbow',
    'rightElbow': 'Right elbow',
    'elbow': 'Working elbow',
    'hip': 'Hip',
    'knee': 'Knee',
    'leftShoulder': 'Left shoulder',
    'rightShoulder': 'Right shoulder',
    'torsoLean': 'Torso lean',
  };

  Widget _card({required String title, required Widget child}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.primaryText)),
          const SizedBox(height: 10),
          child,
        ]),
      );

  Widget _jointStats(WorkoutAnalysisSummary s) {
    final entries = s.angleStats.entries.where((e) => !e.value.isEmpty && _angleLabels.containsKey(e.key)).toList();
    if (entries.isEmpty) {
      return const Text('No joint data was recorded.', style: TextStyle(color: AppTheme.secondaryText, fontSize: 13));
    }
    return Column(children: [
      const Row(children: [
        Expanded(flex: 3, child: Text('Joint', style: TextStyle(fontSize: 11, color: AppTheme.secondaryText))),
        Expanded(flex: 2, child: Text('Min', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppTheme.secondaryText))),
        Expanded(flex: 2, child: Text('Max', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppTheme.secondaryText))),
        Expanded(flex: 2, child: Text('Avg', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: AppTheme.secondaryText))),
      ]),
      const Divider(),
      for (final e in entries)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(flex: 3, child: Text(_angleLabels[e.key]!, style: const TextStyle(fontSize: 13))),
            Expanded(flex: 2, child: Text('${e.value.min.round()}°', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
            Expanded(flex: 2, child: Text('${e.value.max.round()}°', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
            Expanded(flex: 2, child: Text('${e.value.mean.round()}°', textAlign: TextAlign.right, style: const TextStyle(fontSize: 13))),
          ]),
        ),
      if (s.reps.isNotEmpty) ...[
        const Divider(),
        Text(
          'Average rep: ${s.averageRepDurationS.toStringAsFixed(1)} s · deepest angle '
          '${s.reps.map((r) => r.depthAngle).reduce((a, b) => a < b ? a : b).round()}°',
          style: const TextStyle(fontSize: 12, color: AppTheme.secondaryText),
        ),
      ],
    ]);
  }

  Widget _feedbackList(WorkoutAnalysisSummary s) {
    final items = s.toFeedback();
    if (items.isEmpty) {
      return const Text('No feedback recorded.', style: TextStyle(color: AppTheme.secondaryText, fontSize: 13));
    }
    return Column(
      children: [
        for (final f in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(
                f['feedbackType'] == 'positive' ? Icons.check_circle_outline : Icons.tips_and_updates_outlined,
                size: 18,
                color: f['feedbackType'] == 'positive' ? AppTheme.successColor : AppTheme.warningColor,
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(f['feedbackMessage'] as String, style: const TextStyle(fontSize: 13, height: 1.3))),
            ]),
          ),
      ],
    );
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m}m ${s}s';
  }

  @override
  Widget build(BuildContext context) {
    final workout = Provider.of<WorkoutProvider>(context);
    final exerciseName = workout.currentExercise?['name'] ?? 'Exercise';
    final reps = workout.completedReps;
    final target = workout.targetReps;
    final accuracy = workout.formAccuracy;
    final duration = workout.durationSeconds;
    final completed = workout.sessionStatus == 'completed';
    final summary = workout.summary;
    final saveState = workout.saveState;
    final performanceScore =
        ((accuracy * 0.7) + (target > 0 ? (reps / target).clamp(0, 1) * 30 : 0))
            .round();

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 20),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: (completed ? AppTheme.successColor : AppTheme.warningColor).withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(completed ? Icons.check_circle_rounded : Icons.flag_outlined,
                    color: completed ? AppTheme.successColor : AppTheme.warningColor, size: 48),
              ),
              const SizedBox(height: 16),
              Text(
                completed ? 'Workout Complete! 🎉' : 'Workout Ended Early',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryText),
              ),
              const SizedBox(height: 4),
              Text(
                exerciseName,
                style: const TextStyle(
                    fontSize: 16,
                    color: AppTheme.secondaryText,
                    fontWeight: FontWeight.w500),
              ),

              const SizedBox(height: 28),

              // Overall Performance Score Radial Box
              Container(
                padding:
                    const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10)
                  ],
                ),
                child: Column(
                  children: [
                    const Text('ATHLETIQ PERFORMANCE SCORE',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.secondaryText,
                            letterSpacing: 1)),
                    const SizedBox(height: 8),
                    Text(
                      '$performanceScore',
                      style: TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.bold,
                        color: performanceScore >= 80
                            ? AppTheme.primaryBlue
                            : AppTheme.darkBlue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      performanceScore >= 85
                          ? 'Outstanding Biomechanical Precision!'
                          : performanceScore >= 70
                              ? 'Good Form. Keep Practicing!'
                              : 'Focus On Controlled Range of Motion.',
                      style: TextStyle(
                        color: performanceScore >= 70
                            ? AppTheme.successColor
                            : AppTheme.warningColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Metrics 2x2 Grid
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      icon: Icons.repeat_rounded,
                      label: 'Completed Reps',
                      value: '$reps / $target',
                      color: AppTheme.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      icon: Icons.track_changes_outlined,
                      label: 'Form Accuracy',
                      value: '${accuracy.toStringAsFixed(1)}%',
                      color: accuracy >= 75
                          ? AppTheme.successColor
                          : AppTheme.warningColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: StatCard(
                      icon: Icons.timer_outlined,
                      label: 'Duration',
                      value: _formatDuration(duration),
                      color: Colors.indigo,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      icon: Icons.verified_outlined,
                      label: 'Correct / Incorrect',
                      value: '${workout.correctReps} / ${workout.incorrectReps}',
                      color: AppTheme.successColor,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              if (summary != null) ...[
                _card(title: 'Joint Angle Statistics', child: _jointStats(summary)),
                const SizedBox(height: 16),
                _card(title: 'Feedback Summary', child: _feedbackList(summary)),
              ],

              const SizedBox(height: 24),

              // Synchronization Status Banner
              if (saveState == WorkoutSaveState.saving || saveState == WorkoutSaveState.idle)
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: AppTheme.primaryBlue)),
                      SizedBox(width: 8),
                      Text('Saving workout session...',
                          style: TextStyle(
                              color: AppTheme.secondaryText, fontSize: 12)),
                    ],
                  ),
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: (saveState == WorkoutSaveState.saved ? AppTheme.successColor : AppTheme.warningColor)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(saveState == WorkoutSaveState.saved ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                          color: saveState == WorkoutSaveState.saved ? AppTheme.successColor : AppTheme.warningColor,
                          size: 18),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                            saveState == WorkoutSaveState.saved
                                ? 'Session saved to your history'
                                : 'Saved on this device — will sync when the server is reachable',
                            style: TextStyle(
                                color: saveState == WorkoutSaveState.saved ? AppTheme.successColor : AppTheme.warningColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),

              const SizedBox(height: 32),

              // Action buttons
              CustomButton(
                label: 'CONTINUE TO DASHBOARD',
                onPressed: () {
                  Navigator.pushNamedAndRemoveUntil(
                      context, AppConstants.dashboardRoute, (route) => false);
                },
              ),
              const SizedBox(height: 12),
              CustomButton(
                label: 'DO ANOTHER SET',
                isOutlined: true,
                onPressed: () {
                  Navigator.pushReplacementNamed(
                      context, AppConstants.workoutConfigRoute,
                      arguments: workout.currentExercise);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
