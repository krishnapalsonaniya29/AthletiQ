// lib/features/pose_detection/services/pose_detection_service.dart

import 'dart:async';

import 'package:flutter/services.dart';

import '../models/pose_landmark.dart';

/// Events produced by the native pose pipeline.
sealed class PoseEvent {
  const PoseEvent();
}

/// A frame in which a person was detected.
class PoseDetected extends PoseEvent {
  final PoseFrame frame;
  const PoseDetected(this.frame);
}

/// A processed frame with no person in it.
class NoPoseDetected extends PoseEvent {
  final int timestampMs;
  const NoPoseDetected(this.timestampMs);
}

/// A native-side error (frame conversion or MediaPipe failure).
class PoseError extends PoseEvent {
  final String message;
  const PoseError(this.message);
}

/// Result of starting the camera.
class CameraStartInfo {
  final bool mirrored;
  final String lensFacing;
  const CameraStartInfo({required this.mirrored, required this.lensFacing});
}

/// MediaPipe confidence thresholds (passed to the native PoseLandmarker).
class PoseDetectorConfig {
  final double minDetectionConfidence;
  final double minPresenceConfidence;
  final double minTrackingConfidence;
  final String lensFacing; // 'front' | 'back'

  const PoseDetectorConfig({
    this.minDetectionConfidence = 0.5,
    this.minPresenceConfidence = 0.5,
    this.minTrackingConfidence = 0.5,
    this.lensFacing = 'front',
  });
}

/// Bridge to the native CameraX + MediaPipe pipeline (see
/// android/.../PoseCameraController.kt).
///
///   MethodChannel "com.athletiq/pose_control"   – permission / start / stop / pause
///   EventChannel  "com.athletiq/pose_landmarks" – compact landmark events
class PoseDetectionService {
  PoseDetectionService._internal();
  static final PoseDetectionService _instance = PoseDetectionService._internal();
  factory PoseDetectionService() => _instance;

  static const viewType = 'athletiq_camera_preview';
  static const _methodChannel = MethodChannel('com.athletiq/pose_control');
  static const _eventChannel = EventChannel('com.athletiq/pose_landmarks');

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  /// Native landmark events, parsed. Listening starts the native stream;
  /// cancelling the subscription stops event delivery.
  Stream<PoseEvent> get events => _eventChannel
      .receiveBroadcastStream()
      .map(_parseEvent)
      .where((e) => e != null)
      .cast<PoseEvent>();

  Future<bool> hasCameraPermission() async =>
      await _methodChannel.invokeMethod<bool>('checkCameraPermission') ?? false;

  Future<bool> requestCameraPermission() async =>
      await _methodChannel.invokeMethod<bool>('requestCameraPermission') ?? false;

  /// Loads the model and binds the camera. The camera platform view must
  /// already exist (call after `AndroidView.onPlatformViewCreated`).
  Future<CameraStartInfo> start([PoseDetectorConfig config = const PoseDetectorConfig()]) async {
    try {
      final res = await _methodChannel.invokeMapMethod<String, dynamic>('startPoseDetection', {
        'lensFacing': config.lensFacing,
        'minDetectionConfidence': config.minDetectionConfidence,
        'minPresenceConfidence': config.minPresenceConfidence,
        'minTrackingConfidence': config.minTrackingConfidence,
      });
      _isRunning = true;
      return CameraStartInfo(
        mirrored: res?['mirrored'] as bool? ?? config.lensFacing == 'front',
        lensFacing: res?['lensFacing'] as String? ?? config.lensFacing,
      );
    } on PlatformException catch (e) {
      _isRunning = false;
      throw PoseDetectionException(e.message ?? 'Failed to start camera', code: e.code);
    } on MissingPluginException {
      _isRunning = false;
      throw const PoseDetectionException(
        'Native pose detection is not available on this platform.',
        code: 'UNSUPPORTED_PLATFORM',
      );
    }
  }

  Future<void> stop() async {
    _isRunning = false;
    try {
      await _methodChannel.invokeMethod<void>('stopPoseDetection');
    } catch (_) {
      // Native side may already be torn down (e.g. view disposed first).
    }
  }

  /// Suspends inference; the preview keeps running.
  Future<void> pause() => _methodChannel.invokeMethod<void>('pauseAnalysis');

  Future<void> resume() => _methodChannel.invokeMethod<void>('resumeAnalysis');

  Future<bool> switchCamera() async {
    final res = await _methodChannel.invokeMapMethod<String, dynamic>('switchCamera');
    return res?['mirrored'] as bool? ?? true;
  }

  PoseEvent? _parseEvent(dynamic raw) {
    if (raw is! Map) return null;
    switch (raw['type']) {
      case 'pose':
        final norm = asDoubleList(raw['landmarks']);
        if (norm.length < PoseLandmark.count * 5) return null;
        return PoseDetected(PoseFrame(
          landmarks: parseLandmarkArrays(norm, asDoubleList(raw['worldLandmarks'])),
          imageSize: Size(
            (raw['imageWidth'] as num).toDouble(),
            (raw['imageHeight'] as num).toDouble(),
          ),
          mirrored: raw['mirrored'] as bool? ?? false,
          timestampMs: (raw['timestampMs'] as num).toInt(),
          inferenceMs: (raw['inferenceMs'] as num?)?.toInt() ?? 0,
        ));
      case 'noPose':
        return NoPoseDetected((raw['timestampMs'] as num?)?.toInt() ?? 0);
      case 'error':
        return PoseError(raw['message']?.toString() ?? 'Unknown pose error');
    }
    return null;
  }
}

class PoseDetectionException implements Exception {
  final String message;
  final String? code;
  const PoseDetectionException(this.message, {this.code});

  @override
  String toString() => message;
}
