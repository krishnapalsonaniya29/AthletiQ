// AthletIQ - Application Router
import 'package:material_ui/material_ui.dart';
import '../constants/app_constants.dart';
import '../../features/authentication/screens/splash_screen.dart';
import '../../features/authentication/screens/login_screen.dart';
import '../../features/authentication/screens/register_screen.dart';
import '../../features/main_nav_screen.dart';
import '../../features/exercises/screens/exercise_list_screen.dart';
import '../../features/exercises/screens/exercise_detail_screen.dart';
import '../../features/workout/screens/workout_config_screen.dart';
import '../../features/workout/screens/workout_screen.dart';
import '../../features/workout/screens/workout_summary_screen.dart';
import '../../features/history/screens/history_screen.dart';
import '../../features/progress/screens/progress_screen.dart';
import '../../features/profile/screens/profile_screen.dart';

class AppRouter {
  AppRouter._();

  static Route<dynamic> generateRoute(RouteSettings settings) {
    switch (settings.name) {
      case AppConstants.splashRoute:
        return MaterialPageRoute(
            builder: (_) => const SplashScreen(), settings: settings);

      case AppConstants.loginRoute:
        return MaterialPageRoute(
            builder: (_) => const LoginScreen(), settings: settings);

      case AppConstants.registerRoute:
        return MaterialPageRoute(
            builder: (_) => const RegisterScreen(), settings: settings);

      case AppConstants.dashboardRoute:
        return MaterialPageRoute(
            builder: (_) => const MainNavScreen(), settings: settings);

      case AppConstants.exercisesRoute:
        return MaterialPageRoute(
            builder: (_) => const ExerciseListScreen(), settings: settings);

      case AppConstants.exerciseDetailRoute:
        return MaterialPageRoute(
            builder: (_) => const ExerciseDetailScreen(), settings: settings);

      case AppConstants.workoutConfigRoute:
        return MaterialPageRoute(
            builder: (_) => const WorkoutConfigScreen(), settings: settings);

      case AppConstants.workoutRoute:
        return MaterialPageRoute(
            builder: (_) => const WorkoutScreen(), settings: settings);

      case AppConstants.workoutSummaryRoute:
        return MaterialPageRoute(
            builder: (_) => const WorkoutSummaryScreen(), settings: settings);

      case AppConstants.historyRoute:
        return MaterialPageRoute(
            builder: (_) => const HistoryScreen(), settings: settings);

      case AppConstants.progressRoute:
        return MaterialPageRoute(
            builder: (_) => const ProgressScreen(), settings: settings);

      case AppConstants.profileRoute:
        return MaterialPageRoute(
            builder: (_) => const ProfileScreen(), settings: settings);

      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: const Text('AthletIQ Navigation')),
            body: Center(child: Text('No route defined for ${settings.name}')),
          ),
        );
    }
  }
}
