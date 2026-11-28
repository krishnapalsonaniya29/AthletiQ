# AthletIQ - Testing Guide & Verification Suite

## 1. Automated Test Suites

### 1.1 Backend Unit & Integration Tests (Jest + Supertest)
```bash
cd backend
npm test
```
**Tests Covered**:
- User registration validation (email format, password complexity, mismatched passwords).
- Duplicate email prevention.
- User authentication and bcrypt password verification.
- JWT token issuance, verification, and route protection.
- Profile retrieval and update operations.
- Exercise retrieval, search, category filtering, and AI support validation.
- Workout creation, input validation, and user ownership isolation.

### 1.2 Flutter Frontend Tests
```bash
cd frontend
flutter test
```
**Tests Covered**:
- `biomechanics_test.dart`:
  - 3D Law of Cosines angle calculations ($90^\circ$, $180^\circ$, $45^\circ$).
  - Landmark visibility validation.
  - Moving-average angle smoothing.
  - Finite State Machine posture calibration and phase transitions.
- `models_test.dart`:
  - JSON serialization and deserialization for User, Exercise, WorkoutSession, and Metrics.

---

## 2. Manual Verification Checklist

| Test Item | Verification Steps | Expected Result |
|---|---|---|
| **Registration** | Register with valid credentials | User created in PostgreSQL, JWT returned, navigates to Dashboard |
| **Login** | Log in with registered email | Token stored in secure storage, profile loaded |
| **Dashboard** | View Dashboard stats | Real metrics computed from PostgreSQL |
| **Catalogue** | Search 'Squat', filter by category | Accurate list returned with AI badge on supported movements |
| **Demo Dialog** | Tap 'WATCH DEMO' on Squats | Demo dialog opens with Gym Visual attribution |
| **Workout Config** | Select 10 reps target | Config state persists to workout screen |
| **Pose Detection** | Point camera at user | 33 landmarks detected, skeleton overlaid in real-time |
| **Calibration** | Assume starting posture | Posture score $\ge 75\%$ held for 1s starts rep tracking |
| **Rep Counting** | Perform 3 complete squats | Rep counter increments to 3 with dynamic form feedback |
| **Workout Summary** | Reach target reps | Summary screen displays completed reps, accuracy %, score |
| **History & Analytics** | Open History & Progress tabs | New session appears grouped under today's date |

---

## Live AI Workout — Automated Tests

`cd frontend && flutter test test/biomechanics_test.dart test/test/`

These use synthetic, geometrically constructed poses with known joint angles (test fixtures only) to verify: angle maths, reliability gating, EMA smoothing, the rep state machine (single count per rep, shallow reps rejected, threshold jitter ignored, bottom bounces not double-counted, too-fast reps rejected), posture validation (1 s hold at ≥ 75 %), occlusion handling, completion at the target, and that form accuracy drops for knee valgus.

## Live AI Workout — Physical Device Checklist

Camera and MediaPipe behaviour must be verified on a **physical Android device** (`flutter run` with USB debugging):

1. Exercise catalogue → Squats → choose 10 reps → **Start Exercise**.
2. Grant camera permission → live front-camera preview appears ("Camera live").
3. Stand back until the full body is visible → skeleton appears and follows your movement; joints green, low-confidence joints yellow/red.
4. Stand straight → posture card reaches ≥ 75 % and holds for 1 s → "Tracking reps".
5. One full squat → counter shows `01 / 10` exactly once. A half squat shows "Improve squat depth" and is not counted.
6. Let knees cave in → "Your knees are moving inward", knees drawn red, form accuracy drops.
7. Pause → nothing counts; Resume → posture re-check, count continues.
8. Reach the target → summary screen → "Session saved to your history" → session visible in History and in PostgreSQL (`workout_sessions`, `session_metrics`, `session_feedback`).
9. End early → confirmation dialog → summary shows "Workout Ended Early", saved as `interrupted`.
10. Repeat for the other exercises. Easiest to demo: Arm Raises, Lateral Raises, Side Bends and Elbow Circles (seated) — upper body only, no floor work. Side-on exercises (Push-Ups, Pike Push-Ups, Mountain Climbers, Sit-Ups, Glute Bridges, Leg Raises): phone in landscape on the floor 1.5–2 m to your side. Front-facing (Squats, Lunges, Jumping Jacks, High Knees): phone upright 2–3 m in front.
11. During the posture check, verify the white reference outline is drawn over your body and the "HOW TO" card animates one repetition.
