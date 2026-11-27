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
