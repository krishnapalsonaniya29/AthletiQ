// AthletIQ - Workout History Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/widgets.dart';
import '../../providers.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<HistoryProvider>(context, listen: false).loadHistory();
    });

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        Provider.of<HistoryProvider>(context, listen: false).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Workout History',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Consumer<HistoryProvider>(
        builder: (context, histProv, _) {
          if (histProv.isLoading && histProv.sessions.isEmpty) {
            return const Center(
                child: CircularProgressIndicator(color: AppTheme.primaryBlue));
          }

          if (histProv.sessions.isEmpty) {
            return const EmptyState(
              icon: Icons.history_rounded,
              title: 'No Workouts Yet',
              subtitle:
                  'Start your first AI biomechanical workout to track sessions here.',
            );
          }

          final grouped = histProv.groupedSessions;

          return RefreshIndicator(
            onRefresh: () => histProv.loadHistory(),
            color: AppTheme.primaryBlue,
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: grouped.keys.length,
              itemBuilder: (context, i) {
                final dateKey = grouped.keys.elementAt(i);
                final sessions = grouped[dateKey] ?? [];

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 10, horizontal: 4),
                      child: Text(
                        dateKey,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.secondaryText,
                        ),
                      ),
                    ),
                    ...sessions.map((s) {
                      final exercise = s['exercise'] as Map<String, dynamic>?;
                      final name = exercise?['name'] ?? 'Exercise';
                      final reps = s['completedReps'] ?? 0;
                      final acc = (s['averageFormAccuracy'] ?? 0).toDouble();
                      final dur = s['durationSeconds'] ?? 0;
                      final status = s['sessionStatus'] ?? 'completed';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SessionCard(
                          exerciseName: name,
                          reps: reps,
                          accuracy: acc,
                          durationSeconds: dur,
                          status: status,
                        ),
                      );
                    }).toList(),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
