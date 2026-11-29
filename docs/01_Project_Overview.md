# 01 · Project Overview

> Last updated: 30 Nov 2026. Reflects the code on branch `main`.

---

## Project Name

**AthletIQ**

## Tagline

> *Train Smarter. Move Better.*

## Classification

AI-Based Real-Time Athlete Performance, Strength and Biomechanical Analysis System (academic major project)

---

## Problem Statement

People who train at home or in a gym without a coach get no objective feedback on how they move:

- **Injury risk**: poor joint angles in squats, lunges or push-ups load the knees, hips and lower back badly.
- **Wasted effort**: shallow or rushed repetitions reduce the training effect.
- **No feedback loop**: without a coach, mistakes are not noticed or corrected during the set.
- **Cost**: personal coaching and lab-based motion analysis are expensive.
- **After-the-fact logging**: most fitness apps record what you *say* you did; they do not watch you train.

AthletIQ uses the phone camera and an on-device pose model to watch the exercise, count repetitions, score technique and give live corrections, with no video ever leaving the phone.

---

## Objectives

1. **Real-time, on-device pose estimation**: MediaPipe Pose Landmarker (BlazePose GHUM 3D, *Full* model) on Android, running on CameraX frames, 33 body landmarks per frame.
2. **Biomechanical measurement**: joint angles (knee, hip, elbow, shoulder, body line) from 3-D world landmarks, plus torso lean, side tilt, stance width and symmetry measures.
3. **Automatic repetition counting** with a generic finite-state machine (hysteresis, debouncing, duration limits), configured per exercise.
4. **Starting-posture validation**: the user must hold the correct start position (score ≥ 75 % for 1 s) before counting begins.
5. **Form scoring and live feedback**: weighted technique checks plus range-of-motion give a 0–100 score for every repetition; one prioritised feedback message is shown at a time, and faulty joints are drawn red.
6. **Visual guidance**: a reference "ghost" skeleton for the start pose and an animated stick-figure demo of each exercise.
7. **Persistence and analytics**: every session (reps, correct/incorrect reps, accuracy, duration, joint statistics, feedback) is stored in PostgreSQL and shown as history, dashboard statistics and progress charts.
8. **Security**: JWT authentication, bcrypt password hashing, Zod input validation, Helmet headers and rate limiting.

---

## Proposed Solution

AthletIQ is a **three-tier mobile system**:

| Tier | Technology | Role |
|------|-----------|------|
| Mobile client | Flutter (Dart), Provider state management | UI, navigation, biomechanics engine, rep counting, feedback HUD, charts |
| Native AI layer | Kotlin, CameraX, MediaPipe Tasks Vision | Camera preview, frame analysis, pose landmark detection |
| Backend | Node.js, Express, Prisma, PostgreSQL | Authentication, exercise catalogue, workout storage, analytics |

**How a workout runs:**

1. The athlete picks an exercise from the catalogue, reads the instructions, watches the demo GIF or stick-figure demo, and picks a target (5, 10, 15, 20 reps or a custom number).
2. The Kotlin layer starts CameraX (front camera by default) and runs MediaPipe on each frame. 33 landmarks (image and world coordinates) are sent to Flutter through an `EventChannel`.
3. The Dart biomechanics engine checks visibility, validates the starting posture, runs the rep state machine, scores each rep and picks a feedback message. The skeleton and HUD are redrawn live.
4. When the target is reached (or the user ends early), a summary screen shows reps, accuracy, a performance score, joint-angle statistics and feedback. The session is posted to the backend; if the server can't be reached it is queued on the phone and uploaded later.

---

## Core Features (implemented)

| # | Module | What it does |
|---|--------|--------------|
| 1 | **Authentication** | Register / login with email and password; JWT stored in secure storage; splash screen auto-login; logout |
| 2 | **Profile** | Name, age, weight (kg), height (cm); edit and save |
| 3 | **Dashboard** | Total workouts, total reps, average form accuracy, total duration; weekly trend line chart; today's sessions |
| 4 | **Exercise catalogue** | The 19 AI-tracked exercises with search, category, body part, target muscles, difficulty and an "AI" badge |
| 5 | **Exercise detail** | Description, step-by-step instructions, demo GIF and image (hosted on Cloudinary), animated stick-figure "Watch Demo" |
| 6 | **Workout configuration** | Choose target reps (5 / 10 / 15 / 20 or custom) |
| 7 | **Live pose detection** | Native CameraX + MediaPipe, 33 landmarks, skeleton overlay matched to the preview |
| 8 | **Posture validation** | Exercise-specific start-pose checks, ghost reference skeleton, 75 % for 1 s |
| 9 | **Rep counting** | Generic FSM with hysteresis, 2-frame debounce, min/max rep duration; per-leg FSMs for alternating exercises |
| 10 | **Form feedback** | Live form accuracy, per-rep score, correct/incorrect reps, prioritised single message, red joints |
| 11 | **Workout summary** | Completed / correct / incorrect reps, accuracy, duration, performance score, joint min/max/mean, feedback list |
| 12 | **Offline queue** | Unsent sessions stored in `SharedPreferences` and synced at the next workout |
| 13 | **History** | Past sessions grouped by date |
| 14 | **Progress analytics** | Weekly repetition bar chart, totals, per-exercise accuracy ("form mastery") |

### The 19 tracked exercises

All are bodyweight exercises (Elbow Circles use a chair to sit on; Incline Push-Ups use a bench, chair or table).

| Lower body | Upper body | Core | Cardio / full body | Mobility |
|---|---|---|---|---|
| Squats, Lunges, Sumo Squats, Glute Bridges, Good Mornings, Squat to Overhead Reach | Push-Ups, Pike Push-Ups, Incline Push-Ups, Diamond Push-Ups | Cross-Armed Sit-Ups, Leg Raises, Side Bends | Jumping Jacks, Mountain Climbers, High Knees | Arm Raises, Lateral Raises, Elbow Circles (Seated) |

Bicep Curls, Shoulder Press, Deadlift, Tricep Dips and Plank were tracked in an earlier version. They were removed because they need equipment, or (Plank) have no repetitions to count.

---

## Project Scope

### In scope

- Android app (Flutter + Kotlin, `minSdk` 24)
- On-device AI only: no video or landmarks are uploaded
- 19 AI-tracked bodyweight exercises
- REST API with PostgreSQL persistence
- Authentication, profile, history and analytics

### Out of scope (current version)

- iOS (the Flutter UI is portable, but the native pose layer is Android-only)
- Web / desktop clients
- Exercises that need equipment or timed holds
- Voice coaching, wearables, social features, nutrition

---

## Expected Outcomes and Success Criteria

| Outcome | Criterion | How to verify |
|---------|-----------|---------------|
| Correct rep counting | Counts match a manual count for full reps; shallow reps are rejected | Unit tests with synthetic poses + device trials |
| Starting-posture gate | Counting only begins after a valid start pose is held for 1 s | Unit test + device check |
| Robust to occlusion | Hidden landmarks neither count nor reset a rep | Unit test |
| Reference poses consistent | Every exercise's demo rep counts exactly once | Automated test over all 19 exercises |
| Session persistence | Every finished session appears in History and the database | Manual check; offline queue |
| API correctness | Auth, profile and exercise endpoints behave as specified | Jest + Supertest (16 tests, all passing) |

---

## Document Navigation

| Document | Topic |
|----------|-------|
| [02 Technology Stack](./02_Technology_Stack.md) | Technologies and why they were chosen |
| [03 System Architecture](./03_System_Architecture.md) | Layers, folder structure, data flow diagrams |
| [04 Database Design](./04_Database_Design.md) | Schema, ER diagram, seed data |
| [05 AI and Pose Detection](./05_AI_and_Pose_Detection.md) | MediaPipe, CameraX and the native pipeline |
| [06 Exercise Analysis](./06_Exercise_Analysis.md) | Angle maths, state machine, thresholds, scoring |
| [07 Project Setup](./07_Project_Setup.md) | Installation and running |
| [08 Dataset and Licensing](./08_Dataset_and_Licensing.md) | Exercise data and media sources |
| [09 API Documentation](./09_API_Documentation.md) | REST endpoint reference |
| [10 Testing Guide](./10_Testing_Guide.md) | Automated tests and device checklist |
| [11 Backend Architecture](./11_Backend_Architecture.md) | Express internals and security |
| [12 Future Enhancements](./12_Future_Enhancements.md) | Done vs planned |
| [13 Project Report Guide](./13_Project_Report_Guide.md) | Material for writing the project report |
| [diagrams/](./diagrams/README.md) | ER, class, component, deployment, use-case, sequence, activity, DFD, flowchart and state diagrams (Mermaid) |
| [DEVELOPMENT_PROGRESS](./DEVELOPMENT_PROGRESS.md) | Progress log and component inventory |
