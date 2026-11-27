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

```
CameraX (ImageAnalysis - STRATEGY_KEEP_ONLY_LATEST)
                      │ (RGBA_8888 ImageProxy)
                      ▼
       PoseLandmarkerHelper (Kotlin)
                      │
           MPImage Bitmap Builder
                      │
         detectAsync(mpImage, frameTime)
                      │
      PoseLandmarkerResult (33 landmarks)
                      │
           JSON Map Serialization
                      │
     EventChannel ("com.athletiq/pose_landmarks")
                      │
                      ▼
        Flutter PoseDetectionService
                      │
           Stream<List<PoseLandmark>>
                      │
         ┌────────────┴────────────┐
         ▼                         ▼
   SkeletonPainter         ExerciseAnalyzer
  (Live visual overlay)  (Biomechanical calculation)
```

---

## 4. Why On-Device Processing?

1. **Zero Latency**: Frame-by-frame instantaneous feedback (< 30ms).
2. **Absolute User Privacy**: Camera frames never leave the device or get stored in the cloud.
3. **Offline Resilience**: Athletes can train in basements, parks, or gyms with intermittent connectivity.
