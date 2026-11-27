// lib/features/pose_detection/services/pose_detection_service.dart

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/pose_landmark.dart';

/// Singleton service that bridges Flutter ↔ native Android pose-detection.
///
/// Communication uses two channels:
///   • MethodChannel  "com.athletiq/pose_control"   – start / stop / configure
///   • EventChannel   "com.athletiq/pose_landmarks"  – streaming landmark data
class PoseDetectionService {
  PoseDetectionService._internal();
  static final PoseDetectionService _instance = PoseDetectionService._internal();
  factory PoseDetectionService() => _instance;

  // ─── Channels ─────────────────────────────────────────────────────────────
  static const _methodChannel = MethodChannel('com.athletiq/pose_control');
  static const _eventChannel = EventChannel('com.athletiq/pose_landmarks');

  // ─── State ────────────────────────────────────────────────────────────────
  bool _isRunning = false;
  String? _currentExercise;
  StreamSubscription<dynamic>? _rawSubscription;
  final StreamController<List<PoseLandmark>> _landmarkController =
      StreamController<List<PoseLandmark>>.broadcast();

  // ─── Public API ───────────────────────────────────────────────────────────

  bool get isRunning => _isRunning;
  String? get currentExercise => _currentExercise;

  /// A broadcast stream of parsed landmark lists, one list per camera frame.
  Stream<List<PoseLandmark>> get landmarkStream => _landmarkController.stream;

  /// Starts native pose detection for [exercise].
  ///
  /// Internally calls `startPoseDetection` then `setExercise` on the
  /// MethodChannel, and subscribes to the EventChannel stream.
  Future<void> startDetection({required String exercise}) async {
    if (_isRunning) {
      await stopDetection();
    }

    try {
      await _methodChannel.invokeMethod<void>('startPoseDetection');
      await _methodChannel.invokeMethod<void>(
        'setExercise',
        {'exercise': exercise},
      );
      _currentExercise = exercise;
      _isRunning = true;
      _subscribeToEventChannel();
    } on PlatformException catch (e) {
      _isRunning = false;
      throw PoseDetectionException(
        'Failed to start detection: ${e.message}',
        code: e.code,
      );
    }
  }

  /// Stops native pose detection and closes the landmark stream subscription.
  Future<void> stopDetection() async {
    if (!_isRunning) return;

    try {
      await _methodChannel.invokeMethod<void>('stopPoseDetection');
    } on PlatformException catch (e) {
      // Log but don't rethrow – we still want to clean up local state.
      // ignore: avoid_print
      print('[PoseDetectionService] stopPoseDetection error: ${e.message}');
    } finally {
      _isRunning = false;
      _currentExercise = null;
      await _rawSubscription?.cancel();
      _rawSubscription = null;
    }
  }

  /// Switches the current exercise without restarting the camera.
  Future<void> setExercise(String exercise) async {
    if (!_isRunning) {
      throw StateError('Cannot set exercise when detection is not running.');
    }
    await _methodChannel.invokeMethod<void>(
      'setExercise',
      {'exercise': exercise},
    );
    _currentExercise = exercise;
  }

  /// Switches between front and back camera.
  Future<void> switchCamera() async {
    await _methodChannel.invokeMethod<void>('switchCamera');
  }

  /// Releases all resources. Call this when the service is no longer needed.
  Future<void> dispose() async {
    await stopDetection();
    await _landmarkController.close();
  }

  // ─── Private helpers ──────────────────────────────────────────────────────

  void _subscribeToEventChannel() {
    _rawSubscription = _eventChannel
        .receiveBroadcastStream()
        .listen(
          _onRawEvent,
          onError: _onStreamError,
          cancelOnError: false,
        );
  }

  void _onRawEvent(dynamic event) {
    try {
      List<dynamic> rawList;

      if (event is String) {
        // Serialised as a JSON string from the native side.
        final decoded = jsonDecode(event);
        rawList = decoded as List<dynamic>;
      } else if (event is List) {
        rawList = event;
      } else {
        return; // Unknown format – skip frame.
      }

      final landmarks = parseLandmarkList(rawList);
      if (!_landmarkController.isClosed) {
        _landmarkController.add(landmarks);
      }
    } catch (e) {
      // Drop the malformed frame; don't crash the stream.
      // ignore: avoid_print
      print('[PoseDetectionService] Frame parse error: $e');
    }
  }

  void _onStreamError(Object error) {
    // ignore: avoid_print
    print('[PoseDetectionService] EventChannel error: $error');
    if (!_landmarkController.isClosed) {
      _landmarkController.addError(error);
    }
  }
}

// ─── Custom exception ──────────────────────────────────────────────────────

class PoseDetectionException implements Exception {
  final String message;
  final String? code;

  const PoseDetectionException(this.message, {this.code});

  @override
  String toString() =>
      'PoseDetectionException(code: $code, message: $message)';
}
