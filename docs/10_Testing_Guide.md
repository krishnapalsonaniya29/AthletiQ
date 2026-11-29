# 10 · Testing Guide

## 1. Summary

| Suite | Tool | Location | Tests | Latest result |
|---|---|---|---|---|
| Backend API | Jest + Supertest | `backend/tests/api.test.js` | 16 | ✅ 16 / 16 passed (30 Nov 2026, ~15 s) |
| Biomechanics engine | flutter_test | `frontend/test/biomechanics_test.dart` | 27 test definitions; 2 are generated for each of the 19 exercises → 63 test cases | Not run on 30 Nov 2026 (see note) |
| Engine basics + payload | flutter_test | `frontend/test/test/biomechanics_test.dart` | 7 | Not run on 30 Nov 2026 |
| Model serialisation | flutter_test | `frontend/test/test/models_test.dart` | 3 | Not run on 30 Nov 2026 |
| Demo widget | flutter_test | `frontend/test/target_pose_demo_test.dart` | 1 per exercise (19) | Not run on 30 Nov 2026 |
| App smoke test | flutter_test | `frontend/test/widget_test.dart` | 1 | Not run on 30 Nov 2026 |

> **Note:** on the development PC, Windows Smart App Control blocked `flutter_tester.exe` ("An Application Control policy has blocked this file"), so the Flutter suites could not start. This is a machine policy issue, not a test failure. Add an exclusion for the Flutter SDK folder, or run `flutter test` on another machine, and record the result here.

---

## 2. Backend Tests

```bash
cd backend
npm test        # jest --runInBand --forceExit
```

Runs against the database in `.env` and deletes the test users it creates.

| Group | Test cases |
|---|---|
| `POST /api/auth/register` | registers a new user · rejects duplicate email (409) · rejects invalid email · rejects weak password · rejects mismatched passwords |
| `POST /api/auth/login` | logs in with valid credentials · rejects wrong password · rejects unknown email |
| `GET /api/auth/me` | returns user with valid token · rejects missing token · rejects invalid token |
| Profile API | gets profile · updates profile |
| Exercise API | lists exercises · filters AI-supported · lists categories |

Last run output:
```
PASS tests/api.test.js (14.164 s)
Tests:       16 passed, 16 total
```

Workout and analytics endpoints don't have automated tests yet. They are checked manually (section 4) and through Swagger.

---

## 3. Flutter Tests

```bash
cd frontend
flutter test                              # everything
flutter test test/biomechanics_test.dart  # engine only
```

The tests use **synthetic poses**: landmark frames built mathematically from chosen joint angles, so the expected answer is known exactly.

| Area | What is verified |
|---|---|
| Angle maths | 90°, 180°, 45° cases; degenerate input gives `null`, not `NaN`; synthetic frame reproduces the built knee/elbow angle |
| Reliability | low-visibility landmarks give no angle; `reliable()` true/false cases |
| Smoothing | EMA smooths and resets after a 500 ms gap |
| Scoring | `ramp()` returns 100 / 0 / linear in between |
| Rep FSM | one full squat counts once · shallow squat not counted · jitter at the threshold ignored · bouncing at the bottom not double-counted · too-fast movement rejected · inverted (glute bridge) counts low→high→low once · half bridge reported as insufficient depth |
| Posture gate | ~1 s of valid start posture needed · bent start posture not validated |
| Analyzer (squat) | counts full squats, ignores a shallow one, stops at target · hidden legs neither count nor reset · no person → "waiting" · form accuracy reflects knee valgus |
| Analyzer (push-up, side, landscape) | plank validates · ~108° elbow counted · reps still count when legs leave the frame · live signal shows elbow angle and next target |
| Name mapping | `exerciseTypeFromName` covers exactly the 19 tracked exercises |
| Reference poses (all 19) | ghost start pose passes posture validation · one demo start→peak→start cycle counts exactly one rep |
| Squat to overhead reach | a squat without the reach counts but is marked incorrect |
| Native payload | compact Float64 landmark arrays parse into `PoseFrame` |
| Models | `UserModel`, `ExerciseModel`, `WorkoutSession` JSON round-trip |
| Widgets | demo renders (compact + full sheet) for every exercise; app starts |

---

## 4. Manual / Device Checklist

| # | Test | Steps | Expected |
|---|---|---|---|
| 1 | Register | New name, email, strong password | Account created, dashboard opens |
| 2 | Validation | Weak password / mismatch / used email | Clear error message, no account |
| 3 | Auto-login | Close and reopen app | Splash goes straight to dashboard |
| 4 | Catalogue | Open exercises, search "squat" | Squats, Sumo Squats, Squat to Overhead Reach listed with AI badge |
| 5 | Detail media | Open each exercise | Demo GIF and image load from Cloudinary; WATCH DEMO animates |
| 6 | Config | Pick 10 reps or a custom value | Workout starts with that target |
| 7 | Camera | Grant permission | Front camera preview, skeleton follows body |
| 8 | Posture gate | Stand in start position | Checklist turns green, ≥ 75 % held 1 s → "Tracking reps" |
| 9 | Counting | 3 full squats | Counter shows 03 exactly |
| 10 | Shallow rep | Half squat | "Improve squat depth", not counted |
| 11 | Form fault | Let knees cave in | "Your knees are moving inward", knees red, accuracy drops |
| 12 | Occlusion | Step partly out of frame | "Move backward…" message, no false count |
| 13 | Pause/resume | Pause, move around, resume | Nothing counted while paused; posture re-checked |
| 14 | Finish | Reach target | Summary with reps, accuracy, score, joint stats, feedback; "saved" |
| 15 | End early | End → confirm | Saved as `interrupted` |
| 16 | Offline | Stop backend, finish a workout, restart backend, start another | First session uploaded from the queue |
| 17 | History / progress | Open tabs | New session under today; charts updated |
| 18 | Profile | Edit age/weight/height | "Profile updated successfully!" |
| 19 | Logout | Logout | Back to login; token removed |

**Camera placement:** front-facing exercises (Squats, Sumo Squats, Lunges, Jumping Jacks, High Knees, Arm/Lateral Raises, Side Bends, Squat to Overhead Reach): phone upright, 2–3 m in front. Side-on floor exercises (Push-Up variants, Mountain Climbers, Sit-Ups, Glute Bridges, Leg Raises): phone in landscape on the floor, 1.5–2 m to the side. Good Mornings: side-on, standing. Elbow Circles: seated, upper body in view.

---

## 5. Suggested Accuracy Trial (for the report)

To report real accuracy numbers, run this on a phone and fill in the table:

1. Choose 5–6 exercises (e.g. Squats, Push-Ups, Jumping Jacks, Arm Raises, Glute Bridges, Side Bends).
2. For each, do **20 reps** at normal speed, including about 5 deliberately bad reps (too shallow, too fast, bad form).
3. Count by hand (or from a video) and compare with the app.

| Exercise | Actual full reps | App counted | False counts | Missed | Bad reps flagged correctly | Count accuracy |
|---|---|---|---|---|---|---|
| Squats | | | | | | |
| … | | | | | | |

Count accuracy = (correctly counted reps) / (actual full reps) × 100. Also note lighting, distance and phone model.
