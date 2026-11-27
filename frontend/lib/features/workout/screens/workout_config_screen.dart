// AthletIQ - Workout Config Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers.dart';

class WorkoutConfigScreen extends StatefulWidget {
  const WorkoutConfigScreen({super.key});

  @override
  State<WorkoutConfigScreen> createState() => _WorkoutConfigScreenState();
}

class _WorkoutConfigScreenState extends State<WorkoutConfigScreen> {
  int _selectedTarget = 10;
  final TextEditingController _customRepsController = TextEditingController();
  bool _isCustom = false;

  @override
  void dispose() {
    _customRepsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exercise =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final name = exercise?['name'] ?? 'Workout';

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Workout Configuration',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Selected Exercise Card
            Container(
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
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppTheme.lightBlue,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.fitness_center,
                        color: AppTheme.primaryBlue),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold)),
                        const Text(
                          'BlazePose GHUM 3D tracking ready',
                          style: TextStyle(
                              color: AppTheme.successColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Select Target Repetitions',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryText),
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose how many complete reps you aim to complete with proper biomechanical form.',
              style: TextStyle(fontSize: 12, color: AppTheme.secondaryText),
            ),

            const SizedBox(height: 16),

            // Rep options grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.2,
              children: [
                ...AppConstants.repOptions.map((reps) {
                  final isSelected = !_isCustom && _selectedTarget == reps;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedTarget = reps;
                        _isCustom = false;
                      });
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? AppTheme.primaryBlue : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primaryBlue
                              : const Color(0xFFE2E8F0),
                          width: 2,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '$reps Reps',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color:
                              isSelected ? Colors.white : AppTheme.primaryText,
                        ),
                      ),
                    ),
                  );
                }),
                // Custom reps button
                InkWell(
                  onTap: () {
                    setState(() {
                      _isCustom = true;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _isCustom ? AppTheme.primaryBlue : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _isCustom
                            ? AppTheme.primaryBlue
                            : const Color(0xFFE2E8F0),
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Custom',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _isCustom ? Colors.white : AppTheme.primaryText,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (_isCustom) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _customRepsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Enter Target Reps (1-100)',
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
                onChanged: (val) {
                  final n = int.tryParse(val);
                  if (n != null && n > 0 && n <= 100) {
                    _selectedTarget = n;
                  }
                },
              ),
            ],

            const SizedBox(height: 32),

            // Pre-workout tips box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.lightBlue.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: AppTheme.primaryBlue.withValues(alpha: 0.2)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.camera_alt_outlined,
                          color: AppTheme.primaryBlue, size: 20),
                      SizedBox(width: 8),
                      Text(
                        'Camera Placement Guide',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryBlue),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• Place device 2 to 3 meters away at chest height.\n'
                    '• Ensure full body (head to toes) is visible in frame.\n'
                    '• Exercise tracking begins once the starting posture threshold (75%) is maintained for 1 second.',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.primaryText, height: 1.5),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 36),

            ElevatedButton(
              onPressed: () {
                final target = _isCustom
                    ? (int.tryParse(_customRepsController.text) ?? 10)
                    : _selectedTarget;
                final workoutProv =
                    Provider.of<WorkoutProvider>(context, listen: false);
                workoutProv.startSession(
                    exercise ?? {'name': name, 'id': 'custom'}, target);

                Navigator.pushNamed(context, AppConstants.workoutRoute,
                    arguments: exercise);
              },
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 54),
                backgroundColor: AppTheme.primaryBlue,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text(
                'OPEN CAMERA & START',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
