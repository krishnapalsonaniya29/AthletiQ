// AthletIQ - Progress Analytics Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../providers.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<ProgressProvider>(context, listen: false).loadProgress();
    });
  }

  String _formatDuration(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Performance Analytics',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Consumer<ProgressProvider>(
        builder: (context, progProv, _) {
          if (progProv.isLoading && progProv.overview == null) {
            return const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryBlue));
          }

          final overview = progProv.overview ?? {};
          final totalWorkouts = overview['totalWorkouts'] ?? 0;
          final totalReps = overview['totalReps'] ?? 0;
          final avgAccuracy = (overview['averageFormAccuracy'] ?? 0).toDouble();
          final totalDuration = overview['totalDurationSeconds'] ?? 0;

          final weekly = progProv.weekly ?? [];
          final exerciseAnalytics = progProv.exerciseAnalytics ?? [];

          return RefreshIndicator(
            onRefresh: () => progProv.loadProgress(),
            color: AppTheme.primaryBlue,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 4 Overview Stat Cards
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          icon: Icons.fitness_center_outlined,
                          label: 'Total Sessions',
                          value: '$totalWorkouts',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          icon: Icons.repeat_rounded,
                          label: 'Total Reps',
                          value: '$totalReps',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          icon: Icons.track_changes_outlined,
                          label: 'Form Accuracy',
                          value: '${avgAccuracy.toStringAsFixed(1)}%',
                          color: avgAccuracy >= 80
                              ? AppTheme.successColor
                              : AppTheme.warningColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          icon: Icons.timer_outlined,
                          label: 'Time Trained',
                          value: _formatDuration(totalDuration),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Weekly Repetition Bar Chart
                  const Text('Weekly Repetition Volume',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  Container(
                    height: 200,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 10)
                      ],
                    ),
                    child: weekly.isEmpty
                        ? const Center(
                            child: Text('No weekly activity yet',
                                style:
                                    TextStyle(color: AppTheme.secondaryText)))
                        : BarChart(
                            BarChartData(
                              alignment: BarChartAlignment.spaceAround,
                              titlesData: FlTitlesData(
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                leftTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (val, _) {
                                      final idx = val.toInt();
                                      if (idx >= 0 && idx < weekly.length) {
                                        final dateStr =
                                            weekly[idx]['date'] ?? '';
                                        return Text(
                                            dateStr.length >= 10
                                                ? dateStr.substring(8, 10)
                                                : '',
                                            style: const TextStyle(
                                                fontSize: 10,
                                                color: AppTheme.secondaryText));
                                      }
                                      return const Text('');
                                    },
                                  ),
                                ),
                              ),
                              gridData: const FlGridData(show: false),
                              borderData: FlBorderData(show: false),
                              barGroups: List.generate(weekly.length, (i) {
                                final reps =
                                    (weekly[i]['reps'] ?? 0).toDouble();
                                return BarChartGroupData(
                                  x: i,
                                  barRods: [
                                    BarChartRodData(
                                      toY: reps,
                                      color: AppTheme.primaryBlue,
                                      width: 16,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                  ),

                  const SizedBox(height: 24),

                  // Exercise-Specific Breakdown
                  const Text('Exercise-Wise Form Mastery',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  if (exerciseAnalytics.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      width: double.infinity,
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14)),
                      child: const Center(
                        child: Text(
                            'Complete varied exercise sessions to see per-movement breakdown.',
                            style: TextStyle(
                                color: AppTheme.secondaryText, fontSize: 13)),
                      ),
                    )
                  else
                    ...exerciseAnalytics.map((item) {
                      final ex = item['exercise'] as Map<String, dynamic>?;
                      final name = ex?['name'] ?? 'Exercise';
                      final reps = item['totalReps'] ?? 0;
                      final acc = (item['averageFormAccuracy'] ?? 0).toDouble();
                      final sessions = item['totalSessions'] ?? 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(name,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15)),
                                  Text('${acc.toStringAsFixed(1)}% accuracy',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: acc >= 80
                                            ? AppTheme.successColor
                                            : AppTheme.warningColor,
                                      )),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: (acc / 100).clamp(0, 1),
                                backgroundColor: const Color(0xFFF1F5F9),
                                valueColor: AlwaysStoppedAnimation(acc >= 80
                                    ? AppTheme.successColor
                                    : AppTheme.warningColor),
                                minHeight: 6,
                                borderRadius: BorderRadius.circular(3),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                  '$sessions sessions • $reps total reps completed',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.secondaryText)),
                            ],
                          ),
                        ),
                      );
                    }).toList(),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
