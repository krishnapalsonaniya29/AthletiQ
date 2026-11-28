# AthletIQ - AI and Pose Detection Engine

## 1. Google MediaPipe BlazePose GHUM 3D

AthletIQ uses Google's state-of-the-art **BlazePose GHUM 3D** model via the **MediaPipe Tasks Vision** SDK.

- **Model variant**: Full (`pose_landmarker_full.task`)
- **Number of body landmarks**: 33 points
- **Coordinate space**:
  - Screen landmarks: `(x, y, z)` where `x, y ∈ [0.0, 1.0]` normalized to image dimensions, `z` represents depth relative to mid-hip point.
  - World 3D landmarks: Metric coordinates in meters centered at the pelvis.
- **Inference runtime**: Android GPU Delegate fallback to CPU multi-threading.
- **Latency target**: 25–35 ms per frame on mid-tier Android devices.

---

## 2. 33 Body Landmarks Index Reference

| Index | Landmark Name | Index | Landmark Name | Index | Landmark Name |
|---|---|---|---|---|---|
| 0 | Nose | 11 | Left Shoulder | 23 | Left Hip |
| 1 | Left Eye Inner | 12 | Right Shoulder | 24 | Right Hip |
| 2 | Left Eye | 13 | Left Elbow | 25 | Left Knee |
| 3 | Left Eye Outer | 14 | Right Elbow | 26 | Right Knee |
| 4 | Right Eye Inner | 15 | Left Wrist | 27 | Left Ankle |
| 5 | Right Eye | 16 | Right Wrist | 28 | Right Ankle |
| 6 | Right Eye Outer | 17 | Left Pinky | 29 | Left Heel |
| 7 | Left Ear | 18 | Right Pinky | 30 | Right Heel |
| 8 | Right Ear | 19 | Left Index | 31 | Left Foot Index |
| 9 | Mouth Left | 20 | Right Index | 32 | Right Foot Index |
| 10 | Mouth Right | 21 | Left Thumb | 22 | Right Thumb |

---

## 3. Android Native Pipeline Architecture

Implemented in `frontend/android/app/src/main/kotlin/com/athletiq/athletiq/`:

| File | Responsibility |
|---|---|
| `MainActivity.kt` | Creates the controller, registers the `athletiq_camera_preview` platform view, forwards permission results |
| `PoseCameraController.kt` | Camera permission, CameraX binding, MediaPipe Pose Landmarker, MethodChannel + EventChannel |
| `CameraPreviewFactory.kt` | Native `PreviewView` (TextureView mode, `FILL_CENTER`) embedded in Flutter via `AndroidView` |

```
CameraX Preview ───────────────────────────────▶ PreviewView (platform view, shown in Flutter)

CameraX ImageAnalysis (4:3, ~640x480, KEEP_ONLY_LATEST, RGBA_8888)
                      │  analyzer thread (single background executor)
                      │  skip frame if paused or an inference is still in flight
                      ▼
      ImageProxy.toBitmap() → ImageProxy.close()
                      │
      rotate by imageInfo.rotationDegrees (upright frame)
                      │
      PoseLandmarker.detectAsync(MPImage, monotonic timestamp)   ← LIVE_STREAM, numPoses = 1
                      │
      result listener: 33 normalised landmarks [x,y,z,visibility,presence]
                       + 33 world landmarks [x,y,z] (metres, hip-centred)
                      │  packed as Float64 arrays (no JSON, no raw frames)
                      ▼
     EventChannel "com.athletiq/pose_landmarks"   {type: pose | noPose | error, ...}
                      ▼
        Flutter PoseDetectionService  →  Stream<PoseEvent>
                      │
         ┌────────────┴────────────┐
         ▼                         ▼
   SkeletonPainter          ExerciseAnalyzer
  (ValueNotifier repaint)  (validation, rep FSM, form score)
```

### MethodChannel `com.athletiq/pose_control`

| Method | Purpose |
|---|---|
| `checkCameraPermission` / `requestCameraPermission` | Runtime `CAMERA` permission |
| `startPoseDetection` | Loads `pose_landmarker_full.task` (background thread) and binds the camera. Args: `lensFacing` (`front`/`back`), `minDetectionConfidence`, `minPresenceConfidence`, `minTrackingConfidence` (default 0.5 each) |
| `pauseAnalysis` / `resumeAnalysis` | Suspend inference while the preview keeps running |
| `switchCamera` | Rebinds with the other lens |
| `stopPoseDetection` | Unbinds CameraX and closes the landmarker |

### Coordinate alignment

* Landmarks are computed on the **upright, un-mirrored** analysis frame, so MediaPipe's anatomical left/right labels stay correct.
* Preview and analysis both use a 4:3 aspect ratio, so they share a field of view.
* `SkeletonPainter` maps normalised coordinates with the same centre-crop transform as `PreviewView.FILL_CENTER` (`scale = max(viewW/imgW, viewH/imgH)`, centred), then flips x for the front camera.
* Joint **angles** use world landmarks, which are not distorted by the image aspect ratio; image landmarks are only used for drawing, in-frame checks and 2-D orientation checks (torso lean, body tilt).

### Lifecycle

* The camera is bound to the activity lifecycle: CameraX releases it when the app is backgrounded and reopens it on return. The workout screen pauses analysis when the app is backgrounded.
* Disposing the platform view (leaving the workout screen) stops the camera and closes the model, so a new workout starts cleanly.

### Model asset

`frontend/android/app/src/main/assets/pose_landmarker_full.task` (BlazePose GHUM 3D **Full**, float16, ~9 MB), stored uncompressed (`androidResources.noCompress += "task"`). Inference runs on the CPU delegate for maximum device compatibility.

### Dependencies (`android/app/build.gradle.kts`)

* `androidx.camera:camera-core|camera2|camera-lifecycle|camera-view:1.7.0`
* `com.google.mediapipe:tasks-vision:0.10.35`
* `minSdk` ≥ 24 (MediaPipe requirement)

---

## 4. Why On-Device Processing?

1. **Zero Latency**: Frame-by-frame instantaneous feedback (< 30ms).
2. **Absolute User Privacy**: Camera frames never leave the device or get stored in the cloud.
3. **Offline Resilience**: Athletes can train in basements, parks, or gyms with intermittent connectivity.
