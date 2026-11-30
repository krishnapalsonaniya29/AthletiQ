// lib/core/constants/app_constants.dart

class AppConstants {
  AppConstants._();

  // App info
  static const String appName = 'AthletIQ';
  static const String tagline = 'Train Smarter. Move Better.';

  // API
  //static const String baseUrl = 'http://192.168.29.246:3000/api';
  static const String baseUrl = 'https://backend-hzes.onrender.com/api';
  static const Duration connectionTimeout = Duration(seconds: 30);
  static const Duration receiveTimeout = Duration(seconds: 30);

  // Storage keys
  static const String tokenKey = 'auth_token';
  static const String userIdKey = 'user_id';
  static const String pendingWorkoutsKey = 'pending_workouts';

  // Pagination
  static const int defaultPageSize = 20;

  // Rep options
  static const List<int> repOptions = [5, 10, 15, 20];

  // Routes
  static const String splashRoute = '/splash';
  static const String loginRoute = '/login';
  static const String registerRoute = '/register';
  static const String dashboardRoute = '/dashboard';
  static const String exercisesRoute = '/exercises';
  static const String exerciseDetailRoute = '/exercise-detail';
  static const String workoutConfigRoute = '/workout-config';
  static const String workoutRoute = '/workout';
  static const String workoutSummaryRoute = '/workout-summary';
  static const String historyRoute = '/history';
  static const String progressRoute = '/progress';
  static const String profileRoute = '/profile';
}
