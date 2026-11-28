// AthletIQ - All Providers
import 'package:flutter/foundation.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../core/services/api_service.dart';
import 'biomechanics/exercise_analyzer.dart' show WorkoutAnalysisSummary;

// ─── Auth Provider ─────────────────────────────────────────────────────────
class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo = AuthRepository();
  UserModel? _user;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isAuthenticated = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _isAuthenticated;

  void clearError() { _errorMessage = null; notifyListeners(); }

  Future<bool> register(String name, String email, String password, String confirmPassword) async {
    _isLoading = true; _errorMessage = null; notifyListeners();
    try {
      final data = await _repo.register(name, email, password, confirmPassword);
      if (data != null && data['user'] != null) {
        _user = UserModel.fromJson(data['user']);
        _isAuthenticated = true;
      }
      _isLoading = false; notifyListeners(); return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false; notifyListeners(); return false;
    }
  }

  Future<bool> login(String email, String password) async {
    _isLoading = true; _errorMessage = null; notifyListeners();
    try {
      final data = await _repo.login(email, password);
      if (data != null && data['user'] != null) {
        _user = UserModel.fromJson(data['user']);
        _isAuthenticated = true;
      }
      _isLoading = false; notifyListeners(); return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false; notifyListeners(); return false;
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    _user = null; _isAuthenticated = false; notifyListeners();
  }

  Future<void> loadCurrentUser() async {
    try {
      if (!await _repo.isLoggedIn()) return;
      final data = await _repo.getCurrentUser();
      if (data != null) { _user = UserModel.fromJson(data); _isAuthenticated = true; notifyListeners(); }
    } catch (_) { _isAuthenticated = false; }
  }
}

// ─── Profile Provider ──────────────────────────────────────────────────────
class ProfileProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
  Map<String, dynamic>? _profile;
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get profile => _profile;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadProfile() async {
    _isLoading = true; _error = null; notifyListeners();
    final response = await _api.get('/profile');
    if (response.success) { _profile = response.data as Map<String, dynamic>?; }
    else { _error = response.message; }
    _isLoading = false; notifyListeners();
  }

  Future<bool> updateProfile({String? name, int? age, double? weight, double? height}) async {
    _isLoading = true; notifyListeners();
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (age != null) body['age'] = age;
    if (weight != null) body['weight'] = weight;
    if (height != null) body['height'] = height;
    final response = await _api.put('/profile', body);
    if (response.success) { _profile = response.data as Map<String, dynamic>?; _isLoading = false; notifyListeners(); return true; }
    _error = response.message; _isLoading = false; notifyListeners(); return false;
  }
}

// ─── Dashboard Provider ────────────────────────────────────────────────────
class DashboardProvider extends ChangeNotifier {
  final AnalyticsRepository _repo = AnalyticsRepository();
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>>? _weekly;
  List<Map<String, dynamic>>? _todaySessions;
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get overview => _overview;
  List<Map<String, dynamic>>? get weekly => _weekly;
  List<Map<String, dynamic>>? get todaySessions => _todaySessions;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadDashboard() async {
    _isLoading = true; notifyListeners();
    try {
      final results = await Future.wait([_repo.getOverview(), _repo.getWeekly(), _repo.getTodaySessions()]);
      _overview = results[0] as Map<String, dynamic>;
      _weekly = results[1] as List<Map<String, dynamic>>;
      _todaySessions = results[2] as List<Map<String, dynamic>>;
    } catch (e) { _error = e.toString(); }
    _isLoading = false; notifyListeners();
  }

  Future<void> refresh() => loadDashboard();
}

// ─── Exercise Provider ─────────────────────────────────────────────────────
class ExerciseProvider extends ChangeNotifier {
  final ExerciseRepository _repo = ExerciseRepository();
  List<Map<String, dynamic>> _exercises = [];
  List<String> _categories = [];
  Map<String, dynamic>? _selectedExercise;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _searchQuery;
  int _currentPage = 1;
  int _totalPages = 1;
  String? _selectedCategory;

  List<Map<String, dynamic>> get exercises => _exercises;
  List<String> get categories => _categories;
  Map<String, dynamic>? get selectedExercise => _selectedExercise;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get error => _error;
  String? get selectedCategory => _selectedCategory;
  bool get hasMore => _currentPage < _totalPages;

  Future<void> loadExercises() async {
    _isLoading = true; _currentPage = 1; notifyListeners();
    try {
      final data = await _repo.getExercises(page: 1, search: _searchQuery, category: _selectedCategory);
      _exercises = List<Map<String, dynamic>>.from(data['exercises'] ?? []);
      final pagination = data['pagination'] as Map<String, dynamic>?;
      _totalPages = pagination?['totalPages'] ?? 1;
    } catch (e) { _error = e.toString(); }
    _isLoading = false; notifyListeners();
  }

  Future<void> loadMore() async {
    if (_isLoadingMore || _currentPage >= _totalPages) return;
    _isLoadingMore = true; notifyListeners();
    _currentPage++;
    try {
      final data = await _repo.getExercises(page: _currentPage, search: _searchQuery, category: _selectedCategory);
      _exercises.addAll(List<Map<String, dynamic>>.from(data['exercises'] ?? []));
    } catch (e) { _currentPage--; }
    _isLoadingMore = false; notifyListeners();
  }

  Future<void> search(String query) async {
    _searchQuery = query.isEmpty ? null : query;
    await loadExercises();
  }

  Future<void> filterByCategory(String? category) async {
    _selectedCategory = category;
    await loadExercises();
  }

  Future<void> loadCategories() async {
    try { _categories = await _repo.getCategories(); notifyListeners(); } catch (_) {}
  }

  Future<void> selectExercise(String id) async {
    try { _selectedExercise = await _repo.getExerciseById(id); notifyListeners(); } catch (e) { _error = e.toString(); }
  }
}

// ─── Workout Config Provider ───────────────────────────────────────────────
class WorkoutConfigProvider extends ChangeNotifier {
  Map<String, dynamic>? _selectedExercise;
  int _targetReps = 10;

  Map<String, dynamic>? get selectedExercise => _selectedExercise;
  int get targetReps => _targetReps;

  void setExercise(Map<String, dynamic> exercise) { _selectedExercise = exercise; notifyListeners(); }
  void setTargetReps(int reps) { _targetReps = reps; notifyListeners(); }
}

// ─── Workout Provider ──────────────────────────────────────────────────────
enum WorkoutSaveState { idle, saving, saved, pendingSync }

class WorkoutProvider extends ChangeNotifier {
  final WorkoutRepository _repo = WorkoutRepository();
  Map<String, dynamic>? _currentExercise;
  int _targetReps = 10;
  int _completedReps = 0;
  int _correctReps = 0;
  double _formAccuracy = 0;
  bool _isActive = false;
  DateTime? _startedAt;
  DateTime? _completedAt;
  int? _activeDurationSeconds;
  String _sessionStatus = 'active';
  WorkoutAnalysisSummary? _summary;
  Future<Map<String, dynamic>?>? _saveFuture;
  WorkoutSaveState _saveState = WorkoutSaveState.idle;

  Map<String, dynamic>? get currentExercise => _currentExercise;
  int get targetReps => _targetReps;
  int get completedReps => _completedReps;
  int get correctReps => _correctReps;
  int get incorrectReps => _completedReps - _correctReps;
  double get formAccuracy => _formAccuracy;
  bool get isActive => _isActive;
  DateTime? get startedAt => _startedAt;
  String get sessionStatus => _sessionStatus;
  WorkoutAnalysisSummary? get summary => _summary;
  WorkoutSaveState get saveState => _saveState;

  /// Active (unpaused) duration once finalised; live wall-clock time before that.
  int get durationSeconds =>
      _activeDurationSeconds ?? (_startedAt != null ? DateTime.now().difference(_startedAt!).inSeconds : 0);
  double get completionPercentage => _targetReps > 0 ? (_completedReps / _targetReps * 100).clamp(0, 100) : 0;
  bool get isComplete => _completedReps >= _targetReps;

  void startSession(Map<String, dynamic> exercise, int targetReps) {
    _currentExercise = exercise;
    _targetReps = targetReps;
    _completedReps = 0;
    _correctReps = 0;
    _formAccuracy = 0;
    _isActive = true;
    _startedAt = DateTime.now();
    _completedAt = null;
    _activeDurationSeconds = null;
    _sessionStatus = 'active';
    _summary = null;
    _saveFuture = null;
    _saveState = WorkoutSaveState.idle;
    notifyListeners();
    // Opportunistically upload sessions saved while offline.
    _repo.syncPendingWorkouts().catchError((_) {});
  }

  /// Freezes the measured results of the session. Only the first call counts.
  void finalizeSession({
    required WorkoutAnalysisSummary summary,
    required int activeDurationSeconds,
  }) {
    if (!_isActive) return;
    _isActive = false;
    _summary = summary;
    _completedReps = summary.completedReps;
    _correctReps = summary.correctReps;
    _formAccuracy = summary.averageFormAccuracy;
    _activeDurationSeconds = activeDurationSeconds;
    _completedAt = DateTime.now();
    _sessionStatus = _completedReps >= _targetReps ? 'completed' : 'interrupted';
    notifyListeners();
  }

  /// Submits the finalised session exactly once; repeated calls return the
  /// same future. Falls back to local storage if the backend is unreachable.
  Future<Map<String, dynamic>?> endSession() {
    return _saveFuture ??= _submit();
  }

  Future<Map<String, dynamic>?> _submit() async {
    if (_isActive) {
      // Defensive: a session ended without analysis data.
      _isActive = false;
      _completedAt = DateTime.now();
      _activeDurationSeconds = durationSeconds;
      _sessionStatus = 'interrupted';
    }
    final sessionData = {
      'exerciseId': _currentExercise?['id'],
      'targetReps': _targetReps,
      'completedReps': _completedReps,
      'correctReps': _correctReps,
      'incorrectReps': _completedReps - _correctReps,
      'averageFormAccuracy': double.parse(_formAccuracy.toStringAsFixed(1)),
      'durationSeconds': _activeDurationSeconds ?? 0,
      // Backend validates ISO-8601 with a UTC designator.
      'startedAt': (_startedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'completedAt': (_completedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'sessionStatus': _sessionStatus == 'active' ? 'interrupted' : _sessionStatus,
      'metrics': _summary?.toMetrics() ?? const [],
      'feedback': _summary?.toFeedback() ?? const [],
    };
    _saveState = WorkoutSaveState.saving;
    notifyListeners();
    try {
      final saved = await _repo.createWorkout(sessionData);
      _saveState = WorkoutSaveState.saved;
      notifyListeners();
      return saved;
    } catch (_) {
      await _repo.savePendingWorkout(sessionData);
      _saveState = WorkoutSaveState.pendingSync;
      notifyListeners();
      return sessionData;
    }
  }
}

// ─── History Provider ──────────────────────────────────────────────────────
class HistoryProvider extends ChangeNotifier {
  final WorkoutRepository _repo = WorkoutRepository();
  List<Map<String, dynamic>> _sessions = [];
  Map<String, List<Map<String, dynamic>>> _groupedSessions = {};
  bool _isLoading = false;
  String? _error;
  int _currentPage = 1;
  int _totalPages = 1;

  List<Map<String, dynamic>> get sessions => _sessions;
  Map<String, List<Map<String, dynamic>>> get groupedSessions => _groupedSessions;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasMore => _currentPage < _totalPages;

  Future<void> loadHistory() async {
    _isLoading = true; _currentPage = 1; notifyListeners();
    try {
      final data = await _repo.getWorkouts(page: 1, limit: 50);
      _sessions = List<Map<String, dynamic>>.from(data['sessions'] ?? []);
      final pagination = data['pagination'] as Map<String, dynamic>?;
      _totalPages = pagination?['totalPages'] ?? 1;
      _groupSessionsByDate();
    } catch (e) { _error = e.toString(); }
    _isLoading = false; notifyListeners();
  }

  void _groupSessionsByDate() {
    _groupedSessions = {};
    for (final session in _sessions) {
      final startedAt = session['startedAt'] ?? session['started_at'];
      if (startedAt == null) continue;
      final date = DateTime.parse(startedAt);
      final months = ['January','February','March','April','May','June','July','August','September','October','November','December'];
      final key = '${date.day} ${months[date.month - 1]} ${date.year}';
      _groupedSessions.putIfAbsent(key, () => []).add(session);
    }
  }

  Future<void> loadMore() async {
    if (_currentPage >= _totalPages) return;
    _currentPage++;
    try {
      final data = await _repo.getWorkouts(page: _currentPage);
      _sessions.addAll(List<Map<String, dynamic>>.from(data['sessions'] ?? []));
      _groupSessionsByDate();
      notifyListeners();
    } catch (_) { _currentPage--; }
  }
}

// ─── Progress Provider ─────────────────────────────────────────────────────
class ProgressProvider extends ChangeNotifier {
  final AnalyticsRepository _repo = AnalyticsRepository();
  Map<String, dynamic>? _overview;
  List<Map<String, dynamic>>? _weekly;
  List<Map<String, dynamic>>? _exerciseAnalytics;
  bool _isLoading = false;
  String? _error;

  Map<String, dynamic>? get overview => _overview;
  List<Map<String, dynamic>>? get weekly => _weekly;
  List<Map<String, dynamic>>? get exerciseAnalytics => _exerciseAnalytics;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadProgress() async {
    _isLoading = true; notifyListeners();
    try {
      final results = await Future.wait([_repo.getOverview(), _repo.getWeekly(), _repo.getExerciseAnalytics()]);
      _overview = results[0] as Map<String, dynamic>;
      _weekly = results[1] as List<Map<String, dynamic>>;
      _exerciseAnalytics = results[2] as List<Map<String, dynamic>>;
    } catch (e) { _error = e.toString(); }
    _isLoading = false; notifyListeners();
  }
}
