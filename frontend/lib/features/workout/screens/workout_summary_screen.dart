// AthletIQ - Workout Summary Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../providers.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  const WorkoutSummaryScreen({super.key});

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  bool _isSaving = false;
  bool _hasSaved = false;

  @override
  void initState() {
    super.initState();
    _saveSession();
  }

  Future<void> _saveSession() async {
    setState(() => _isSaving = true);
    final workoutProv = Provider.of<WorkoutProvider>(context, listen: false);
    await workoutProv.endSession();
    if (mounted) {
      setState(() {
        _isSaving = false;
        _hasSaved = true;
      });
      // Refresh dashboard analytics in background
      Provider.of<DashboardProvider>(context, listen: false).refresh();
    }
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
                  color: AppTheme.successColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_rounded,
                    color: AppTheme.successColor, size: 48),
              ),
              const SizedBox(height: 16),
              const Text(
                'Workout Complete! 🎉',
                style: TextStyle(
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
                      label: 'Valid Reps',
                      value: '${workout.correctReps}',
                      color: AppTheme.successColor,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Synchronization Status Banner
              if (_isSaving)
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
                      Text('Syncing workout session to PostgreSQL...',
                          style: TextStyle(
                              color: AppTheme.secondaryText, fontSize: 12)),
                    ],
                  ),
                )
              else if (_hasSaved)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.successColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_done_rounded,
                          color: AppTheme.successColor, size: 18),
                      SizedBox(width: 8),
                      Text('Session Saved & Synchronized to Backend',
                          style: TextStyle(
                              color: AppTheme.successColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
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
