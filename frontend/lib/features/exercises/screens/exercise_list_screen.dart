// AthletIQ - Exercise List Screen
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers.dart';

class ExerciseListScreen extends StatefulWidget {
  const ExerciseListScreen({super.key});

  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final prov = Provider.of<ExerciseProvider>(context, listen: false);
      prov.loadCategories();
      prov.loadExercises();
    });

    _scrollController.addListener(() {
      if (_scrollController.position.pixels >=
          _scrollController.position.maxScrollExtent - 200) {
        Provider.of<ExerciseProvider>(context, listen: false).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Exercise Catalogue',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: Consumer<ExerciseProvider>(
        builder: (context, exProv, _) {
          return Column(
            children: [
              // Search Input
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search exercises, muscle group...',
                    prefixIcon:
                        const Icon(Icons.search, color: AppTheme.secondaryText),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              exProv.search('');
                            },
                          )
                        : null,
                  ),
                  onChanged: (val) => exProv.search(val),
                ),
              ),

              // Categories Chips Horizontal List
              if (exProv.categories.isNotEmpty)
                SizedBox(
                  height: 46,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: exProv.categories.length + 1,
                    itemBuilder: (context, i) {
                      final isAll = i == 0;
                      final cat = isAll ? null : exProv.categories[i - 1];
                      final isSelected = exProv.selectedCategory == cat;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(isAll ? 'All' : cat!),
                          selected: isSelected,
                          selectedColor: AppTheme.primaryBlue,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.white
                                : AppTheme.primaryText,
                            fontWeight: isSelected
                                ? FontWeight.bold
                                : FontWeight.normal,
                            fontSize: 12,
                          ),
                          backgroundColor: Colors.white,
                          onSelected: (_) => exProv.filterByCategory(cat),
                        ),
                      );
                    },
                  ),
                ),

              const SizedBox(height: 8),

              // Exercise List
              Expanded(
                child: exProv.isLoading && exProv.exercises.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: AppTheme.primaryBlue))
                    : exProv.exercises.isEmpty
                        ? const Center(
                            child: Text(
                              'No exercises found matching criteria.',
                              style: TextStyle(color: AppTheme.secondaryText),
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: () => exProv.loadExercises(),
                            color: AppTheme.primaryBlue,
                            child: ListView.separated(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(16),
                              itemCount: exProv.exercises.length +
                                  (exProv.isLoadingMore ? 1 : 0),
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 10),
                              itemBuilder: (context, i) {
                                if (i == exProv.exercises.length) {
                                  return const Center(
                                    child: Padding(
                                      padding: EdgeInsets.all(16),
                                      child: CircularProgressIndicator(
                                          color: AppTheme.primaryBlue),
                                    ),
                                  );
                                }

                                final exercise = exProv.exercises[i];
                                final isSupported =
                                    exercise['isSupported'] ?? false;
                                final name = exercise['name'] ?? '';
                                final bodyPart = exercise['bodyPart'] ??
                                    exercise['body_part'] ??
                                    '';
                                final category = exercise['category'] ?? '';

                                return Card(
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    leading: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: isSupported
                                            ? AppTheme.primaryBlue
                                                .withValues(alpha: 0.12)
                                            : Colors.grey
                                                .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Icon(
                                        Icons.fitness_center,
                                        color: isSupported
                                            ? AppTheme.primaryBlue
                                            : Colors.grey,
                                      ),
                                    ),
                                    title: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                              color: AppTheme.primaryText,
                                            ),
                                          ),
                                        ),
                                        if (isSupported)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: AppTheme.primaryBlue,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: const Text(
                                              'AI TRACK',
                                              style: TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        '$bodyPart • $category',
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppTheme.secondaryText),
                                      ),
                                    ),
                                    trailing: const Icon(Icons.chevron_right,
                                        color: AppTheme.secondaryText),
                                    onTap: () {
                                      exProv.selectExercise(exercise['id']);
                                      Navigator.pushNamed(
                                        context,
                                        AppConstants.exerciseDetailRoute,
                                        arguments: exercise,
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          );
        },
      ),
    );
  }
}
