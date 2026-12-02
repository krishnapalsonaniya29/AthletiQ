// AthletIQ - Exercise Detail Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/repositories.dart';
import '../../biomechanics/exercise_config.dart';
import '../../biomechanics/exercise_rules.dart';
import '../../pose_detection/widgets/target_pose_painter.dart';
import '../../providers.dart';

class ExerciseDetailScreen extends StatelessWidget {
  const ExerciseDetailScreen({super.key});

  /// Turns a DB-stored path into a loadable URL. Absolute URLs are used as-is;
  /// relative paths are resolved against the backend origin (baseUrl minus /api).
  static String? _resolveMediaUrl(dynamic path) {
    if (path == null) return null;
    final p = path.toString().trim();
    if (p.isEmpty) return null;
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    final origin = AppConstants.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return p.startsWith('/') ? '$origin$p' : '$origin/$p';
  }

  /// Fetches the latest exercise record from the DB; falls back to the
  /// route arguments if the request fails.
  Future<Map<String, dynamic>> _fetchExercise(
    Map<String, dynamic> exercise,
  ) async {
    final id = exercise['id']?.toString();
    if (id == null || id.isEmpty) return exercise;
    try {
      return await ExerciseRepository().getExerciseById(id);
    } catch (_) {
      return exercise;
    }
  }

  Widget _mediaPlaceholder({required IconData icon, required String label}) {
    return Container(
      height: 200,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppTheme.lightBlue.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: AppTheme.primaryBlue),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: AppTheme.primaryBlue,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _networkMedia(String url, {required String label}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 200,
        width: double.infinity,
        color: Colors.white,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          loadingBuilder: (context, child, progress) {
            if (progress == null) return child;
            return const Center(child: CircularProgressIndicator());
          },
          errorBuilder: (context, error, stack) => _mediaPlaceholder(
            icon: Icons.broken_image_outlined,
            label: '$label unavailable',
          ),
        ),
      ),
    );
  }

  void _showDemoDialog(BuildContext context, Map<String, dynamic> exercise) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${exercise['name']} Demo'),
        content: FutureBuilder<Map<String, dynamic>>(
          future: _fetchExercise(exercise),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const SizedBox(
                height: 200,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final data = snapshot.data ?? exercise;
            final type = exerciseTypeFromName(data['name']?.toString());
            final rules = type == null ? null : ExerciseRules.forType(type);
            final gifUrl = _resolveMediaUrl(data['gifPath'] ?? data['gif_path']);
            final imageUrl =
                _resolveMediaUrl(data['imagePath'] ?? data['image_path']);

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (gifUrl == null && imageUrl == null && rules == null)
                    _mediaPlaceholder(
                      icon: Icons.ondemand_video,
                      label: 'No demo available yet',
                    ),
                  // Animated stick-figure guide (same one used in the live
                  // workout), showing the movement and the counted angle.
                  if (rules != null) ...[
                    const Text(
                      'Movement Guide',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: SizedBox(
                        width: 220,
                        height: 250,
                        child: TargetPoseDemo(
                          poses: rules.poses,
                          startLabel: rules.phaseLabels[0],
                          peakLabel: rules.phaseLabels[2],
                          angleLabel: rules.signalLabel,
                          compact: false,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      rules.setupTip,
                      style: const TextStyle(fontSize: 11, color: AppTheme.secondaryText),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (gifUrl != null) ...[
                    const Text(
                      'Animated Demonstration',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    _networkMedia(gifUrl, label: 'Demo GIF'),
                  ],
                  if (gifUrl != null && imageUrl != null)
                    const SizedBox(height: 16),
                  if (imageUrl != null) ...[
                    const Text(
                      'Reference Image',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    _networkMedia(imageUrl, label: 'Image'),
                  ],
                  const SizedBox(height: 4),
                  const Text(
                    '© Gym Visual — gymvisual.com',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Follow the movement instructions carefully to achieve high form accuracy and prevent injury.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exercise =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;

    if (exercise == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Exercise Detail')),
        body: const Center(child: Text('Exercise not found')),
      );
    }

    final isSupported = exercise['isSupported'] ?? false;
    final name = exercise['name'] ?? '';
    final category = exercise['category'] ?? '';
    final bodyPart = exercise['bodyPart'] ?? exercise['body_part'] ?? '';
    final equipment = exercise['equipment'] ?? 'body weight';
    final description = exercise['description'] ?? 'No description available.';

    dynamic rawInstructions = exercise['instructions'];
    List<String> instructions = [];
    if (rawInstructions is List) {
      instructions = rawInstructions.map((e) => e.toString()).toList();
    } else if (rawInstructions is Map && rawInstructions['en'] != null) {
      final en = rawInstructions['en'];
      if (en is List) {
        instructions = en.map((e) => e.toString()).toList();
      } else if (en is String) {
        instructions = [en];
      }
    }

    dynamic rawMuscles =
        exercise['targetMuscles'] ?? exercise['target_muscles'];
    List<String> targetMuscles = [];
    if (rawMuscles is List) {
      targetMuscles = rawMuscles.map((e) => e.toString()).toList();
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hero card banner
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: isSupported
                          ? AppTheme.lightBlue
                          : Colors.grey.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.fitness_center,
                      size: 36,
                      color: isSupported ? AppTheme.primaryBlue : Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.primaryText,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$bodyPart • $category • $equipment',
                    style: const TextStyle(
                      color: AppTheme.secondaryText,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isSupported)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: AppTheme.successColor,
                            size: 16,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'AI Real-Time Biomechanics Supported',
                            style: TextStyle(
                              color: AppTheme.successColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Catalogue Only • Pose Tracking in Roadmap',
                        style: TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Target Muscles Chips
            if (targetMuscles.isNotEmpty) ...[
              const Text(
                'Target Muscles',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: targetMuscles
                    .map(
                      (m) => Chip(
                        label: Text(m, style: const TextStyle(fontSize: 12)),
                        backgroundColor: AppTheme.lightBlue,
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 20),
            ],

            // Description
            const Text(
              'Description',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                description,
                style: const TextStyle(
                  color: AppTheme.primaryText,
                  height: 1.5,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Instructions
            if (instructions.isNotEmpty) ...[
              const Text(
                'Step-by-Step Instructions',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: List.generate(instructions.length, (i) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 12,
                            backgroundColor: AppTheme.lightBlue,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              instructions[i],
                              style: const TextStyle(
                                color: AppTheme.primaryText,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 24),
            ],

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showDemoDialog(context, exercise),
                    icon: const Icon(Icons.play_circle_outline),
                    label: const Text('WATCH DEMO'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isSupported
                        ? () {
                            Provider.of<WorkoutConfigProvider>(
                              context,
                              listen: false,
                            ).setExercise(exercise);
                            Navigator.pushNamed(
                              context,
                              AppConstants.workoutConfigRoute,
                              arguments: exercise,
                            );
                          }
                        : null,
                    icon: const Icon(Icons.flash_on),
                    label: const Text('START EXERCISE'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryBlue,
                      minimumSize: const Size(0, 50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
