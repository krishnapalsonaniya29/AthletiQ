// AthletIQ - Dashboard Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../providers.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<DashboardProvider>(context, listen: false).loadDashboard();
      Provider.of<ProfileProvider>(context, listen: false).loadProfile();
    });
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppTheme.lightBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.fitness_center,
                  color: AppTheme.primaryBlue, size: 20),
            ),
            const SizedBox(width: 8),
            const Text(
              'AthletIQ',
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: AppTheme.primaryText),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: Consumer2<DashboardProvider, ProfileProvider>(
        builder: (context, dashboard, profileProv, _) {
          if (dashboard.isLoading && dashboard.overview == null) {
            return const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryBlue));
          }

          final overview = dashboard.overview ?? {};
          final totalWorkouts = overview['totalWorkouts'] ?? 0;
          final totalReps = overview['totalReps'] ?? 0;
          final avgAccuracy = (overview['averageFormAccuracy'] ?? 0).toDouble();
          final totalDuration = overview['totalDurationSeconds'] ?? 0;

          final userName = profileProv.profile?['name'] ?? 'Athlete';
          final weeklyData = dashboard.weekly ?? [];
          final todaySessions = dashboard.todaySessions ?? [];

          return RefreshIndicator(
            onRefresh: () => dashboard.refresh(),
            color: AppTheme.primaryBlue,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Welcome Header
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: AppTheme.lightBlue,
                          child: Text(
                            userName.isNotEmpty
                                ? userName[0].toUpperCase()
                                : 'A',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome back,',
                                style: TextStyle(
                                    color: AppTheme.secondaryText,
                                    fontSize: 13),
                              ),
                              Text(
                                userName,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                AppConstants.tagline,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.primaryBlue,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // Start Workout Primary Action Button
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pushNamed(context, AppConstants.exercisesRoute);
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 28),
                    label: const Text(
                      'START WORKOUT',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(double.infinity, 54),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 3,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 4 Stat Cards
                  const Text(
                    'Performance Overview',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryText),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          icon: Icons.fitness_center_outlined,
                          label: 'Total Workouts',
                          value: '$totalWorkouts',
                          color: AppTheme.primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          icon: Icons.repeat_rounded,
                          label: 'Total Repetitions',
                          value: '$totalReps',
                          color: AppTheme.darkBlue,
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
                          label: 'Avg Form Accuracy',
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
                          label: 'Workout Duration',
                          value: _formatDuration(totalDuration),
                          color: Colors.indigo,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Weekly Performance Chart
                  const Text(
                    'Form Accuracy (Last 7 Days)',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryText),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 220,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: weeklyData.isEmpty
                        ? const Center(
                            child: Text(
                              'No workout data for the past 7 days',
                              style: TextStyle(color: AppTheme.secondaryText),
                            ),
                          )
                        : LineChart(
                            LineChartData(
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                horizontalInterval: 25,
                                getDrawingHorizontalLine: (v) => FlLine(
                                  color: const Color(0xFFF1F5F9),
                                  strokeWidth: 1,
                                ),
                              ),
                              titlesData: FlTitlesData(
                                show: true,
                                rightTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                topTitles: const AxisTitles(
                                    sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    interval: 25,
                                    reservedSize: 35,
                                    getTitlesWidget: (val, _) => Text(
                                      '${val.toInt()}%',
                                      style: const TextStyle(
                                          color: AppTheme.secondaryText,
                                          fontSize: 10),
                                    ),
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 22,
                                    interval: 1,
                                    getTitlesWidget: (val, _) {
                                      final index = val.toInt();
                                      if (index >= 0 &&
                                          index < weeklyData.length) {
                                        final dateStr =
                                            weeklyData[index]['date'] ?? '';
                                        if (dateStr.length >= 10) {
                                          return Text(
                                            dateStr.substring(8, 10),
                                            style: const TextStyle(
                                                color: AppTheme.secondaryText,
                                                fontSize: 10),
                                          );
                                        }
                                      }
                                      return const Text('');
                                    },
                                  ),
                                ),
                              ),
                              borderData: FlBorderData(show: false),
                              minX: 0,
                              maxX: (weeklyData.length - 1)
                                  .toDouble()
                                  .clamp(0, 6),
                              minY: 0,
                              maxY: 100,
                              lineBarsData: [
                                LineChartBarData(
                                  spots: List.generate(weeklyData.length, (i) {
                                    final acc = (weeklyData[i]
                                                ['averageFormAccuracy'] ??
                                            0)
                                        .toDouble();
                                    return FlSpot(i.toDouble(), acc);
                                  }),
                                  isCurved: true,
                                  color: AppTheme.primaryBlue,
                                  barWidth: 3,
                                  isStrokeCapRound: true,
                                  dotData: const FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: AppTheme.primaryBlue
                                        .withValues(alpha: 0.12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),

                  const SizedBox(height: 24),

                  // Today's Sessions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        "Today's Sessions",
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryText),
                      ),
                      Text(
                        '${todaySessions.length} completed',
                        style: const TextStyle(
                            fontSize: 12, color: AppTheme.secondaryText),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (todaySessions.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 24, horizontal: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Icon(Icons.directions_run_outlined,
                              size: 40,
                              color: AppTheme.secondaryText
                                  .withValues(alpha: 0.4)),
                          const SizedBox(height: 8),
                          const Text(
                            'No sessions completed today yet',
                            style: TextStyle(
                                color: AppTheme.secondaryText, fontSize: 13),
                          ),
                        ],
                      ),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: todaySessions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final s = todaySessions[i];
                        final ex = s['exercise'] as Map<String, dynamic>?;
                        return SessionCard(
                          exerciseName: ex?['name'] ?? 'Workout',
                          reps: s['completedReps'] ?? 0,
                          accuracy: (s['averageFormAccuracy'] ?? 0).toDouble(),
                          durationSeconds: s['durationSeconds'] ?? 0,
                          status: s['sessionStatus'],
                        );
                      },
                    ),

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
