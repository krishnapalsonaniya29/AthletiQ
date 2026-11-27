// AthletIQ - Repositories
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/api_service.dart';
import '../../core/constants/app_constants.dart';

// ─── Auth Repository ───────────────────────────────────────────────────────
class AuthRepository {
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>?> register(String name, String email,
      String password, String confirmPassword) async {
    final response = await _api.post('/auth/register', {
      'name': name,
      'email': email,
      'password': password,
      'confirmPassword': confirmPassword,
    });
    if (response.success && response.data != null) {
      final token = response.data['token'];
      if (token != null) await _api.saveToken(token);
      return response.data as Map<String, dynamic>;
    }
    throw Exception(response.message ?? 'Registration failed');
  }

  Future<Map<String, dynamic>?> login(String email, String password) async {
    final response =
        await _api.post('/auth/login', {'email': email, 'password': password});
    if (response.success && response.data != null) {
      final token = response.data['token'];
      if (token != null) await _api.saveToken(token);
      return response.data as Map<String, dynamic>;
    }
    throw Exception(response.message ?? 'Login failed');
  }

  Future<void> logout() async => await _api.clearToken();
  Future<bool> isLoggedIn() async => await _api.hasToken();

  Future<Map<String, dynamic>?> getCurrentUser() async {
    final response = await _api.get('/auth/me');
    if (response.success) return response.data as Map<String, dynamic>?;
    if (response.statusCode == 401) return null;
    throw Exception(response.message ?? 'Failed to get user');
  }
}

// ─── Exercise Repository ───────────────────────────────────────────────────
class ExerciseRepository {
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> getExercises(
      {int page = 1,
      int limit = 20,
      String? search,
      String? category,
      String? bodyPart,
      bool? isSupported}) async {
    final params = <String>['page=$page', 'limit=$limit'];
    if (search != null && search.isNotEmpty) params.add('search=$search');
    if (category != null) params.add('category=$category');
    if (bodyPart != null) params.add('bodyPart=$bodyPart');
    if (isSupported != null) params.add('isSupported=$isSupported');
    final response = await _api.get('/exercises?${params.join('&')}');
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Failed to load exercises');
  }

  Future<Map<String, dynamic>> getExerciseById(String id) async {
    final response = await _api.get('/exercises/$id');
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Exercise not found');
  }

  Future<List<String>> getCategories() async {
    final response = await _api.get('/exercises/categories');
    if (response.success) return List<String>.from(response.data);
    throw Exception(response.message ?? 'Failed to load categories');
  }

  Future<List<Map<String, dynamic>>> getSupportedExercises() async {
    final response = await _api.get('/exercises/supported');
    if (response.success) return List<Map<String, dynamic>>.from(response.data);
    throw Exception(response.message ?? 'Failed to load supported exercises');
  }
}

// ─── Workout Repository ────────────────────────────────────────────────────
class WorkoutRepository {
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> createWorkout(
      Map<String, dynamic> sessionData) async {
    final response = await _api.post('/workouts', sessionData);
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Failed to save workout');
  }

  Future<Map<String, dynamic>> getWorkouts(
      {int page = 1, int limit = 20}) async {
    final response = await _api.get('/workouts?page=$page&limit=$limit');
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Failed to load workouts');
  }

  Future<Map<String, dynamic>> getWorkoutById(String id) async {
    final response = await _api.get('/workouts/$id');
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Workout not found');
  }

  Future<void> savePendingWorkout(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getStringList(AppConstants.pendingWorkoutsKey) ?? [];
    pending.add(jsonEncode(data));
    await prefs.setStringList(AppConstants.pendingWorkoutsKey, pending);
  }

  Future<void> syncPendingWorkouts() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = prefs.getStringList(AppConstants.pendingWorkoutsKey) ?? [];
    final failed = <String>[];
    for (final item in pending) {
      try {
        final data = jsonDecode(item) as Map<String, dynamic>;
        await createWorkout(data);
      } catch (_) {
        failed.add(item);
      }
    }
    await prefs.setStringList(AppConstants.pendingWorkoutsKey, failed);
  }
}

// ─── Analytics Repository ──────────────────────────────────────────────────
class AnalyticsRepository {
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> getOverview() async {
    final response = await _api.get('/analytics/overview');
    if (response.success) return response.data as Map<String, dynamic>;
    throw Exception(response.message ?? 'Failed to load analytics');
  }

  Future<List<Map<String, dynamic>>> getWeekly() async {
    final response = await _api.get('/analytics/weekly');
    if (response.success) return List<Map<String, dynamic>>.from(response.data);
    throw Exception(response.message ?? 'Failed to load weekly analytics');
  }

  Future<List<Map<String, dynamic>>> getExerciseAnalytics() async {
    final response = await _api.get('/analytics/exercises');
    if (response.success) return List<Map<String, dynamic>>.from(response.data);
    throw Exception(response.message ?? 'Failed to load exercise analytics');
  }

  Future<List<Map<String, dynamic>>> getTodaySessions() async {
    final response = await _api.get('/analytics/today');
    if (response.success) return List<Map<String, dynamic>>.from(response.data);
    throw Exception(response.message ?? 'Failed to load today sessions');
  }
}
