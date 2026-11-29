# 13 · Project Report Guide

Material for writing the AthletIQ major-project report: a chapter outline, draft text you can adapt, the facts and numbers to quote, which diagrams to include and where to find them, algorithms in pseudocode, and a checklist of screenshots and measurements still to collect.

> **Rules for using this file**
> - Every number here comes from the code or a real test run. Anything marked **[MEASURE]** must come from your own device trials. Do not fill those in by guessing.
> - Rewrite the draft paragraphs in your own words; examiners notice copied text.
> - Check every reference against the original source before citing it.

---

## 0. Quick Fact Sheet

| Item | Value |
|---|---|
| Title | AthletIQ: AI-Based Real-Time Athlete Performance, Strength and Biomechanical Analysis System |
| Platform | Android app (Flutter + Kotlin) with a Node.js REST backend |
| AI model | MediaPipe Pose Landmarker, BlazePose GHUM 3D **Full** (~9 MB, float16), CPU, on-device |
| Landmarks | 33 per frame: image (x, y, z, visibility, presence) + world (x, y, z in metres) |
| Exercises tracked | **19** bodyweight exercises |
| Rep counting | Generic finite-state machine: 4 phases, hysteresis, 2-frame debounce, 0.5–12 s rep window |
| Posture gate | Start-pose score ≥ 75 % held for 1 s |
| Rep score | 0.6 × technique + 0.4 × range of motion; rep is "correct" if ≥ 70 |
| Smoothing | EMA, α = 0.5, reset after 500 ms gap |
| Landmark reliability | visibility ≥ 0.5 and inside the frame |
| Backend | Node.js + Express, 18 REST endpoints, JWT (HS256, 7 d), bcrypt (12 rounds), Zod, Helmet, rate limits (100 and 10 per 15 min) |
| Database | PostgreSQL, 6 tables, Prisma ORM |
| Media | Cloudinary-hosted image + GIF per exercise; in-app stick-figure demo |
| Code size | ~9,800 lines Dart (app), ~540 Kotlin, ~2,200 JavaScript (backend incl. seed/tests), ~750 lines of Flutter tests |
| Tests | Backend 16/16 passing; Flutter: 63 engine test cases + 19 widget + 11 other (written; run pending, see doc 10) |

---

## 1. Suggested Report Structure

| Part | Contents | Source in docs |
|---|---|---|
| Front matter | Title page, certificate, declaration, acknowledgement, abstract, contents, list of figures, list of tables, abbreviations | §2, §12 below |
| Ch 1 Introduction | Background, motivation, problem statement, objectives, scope, report organisation | 01 |
| Ch 2 Literature Survey | Pose estimation history, on-device models, existing fitness apps, research gap | §4 below |
| Ch 3 Requirement Analysis | Feasibility, functional and non-functional requirements, hardware/software requirements, use cases | §5 below |
| Ch 4 System Design | Architecture, module design, data flow diagrams, sequence diagrams, ER diagram, UI flow | 03, 04, §6 below |
| Ch 5 Methodology & Algorithms | Pose pipeline, angle maths, smoothing, FSM, posture validation, scoring, feedback | 05, 06, §7 below |
| Ch 6 Implementation | Tech stack, frontend, native layer, backend, database, API, security | 02, 05, 09, 11 |
| Ch 7 Testing | Strategy, unit/integration/system tests, test cases table | 10 |
| Ch 8 Results & Discussion | Screenshots, accuracy trial, performance, limitations | §9 below |
| Ch 9 Conclusion & Future Scope | Summary of achievements, future work | 12, §10 below |
| References | IEEE style | §11 below |
| Appendices | API table, thresholds table, installation guide, sample code | 06, 07, 09 |

---

## 2. Abstract (draft, about 250 words)

> People who exercise without a coach rarely get objective feedback on their technique, which reduces training benefit and raises the risk of injury. This project presents **AthletIQ**, an Android application that uses the phone camera to analyse bodyweight exercises in real time. The system runs Google's MediaPipe BlazePose GHUM 3D model entirely on the device to detect 33 body landmarks in each camera frame, so no video leaves the phone. A biomechanics engine written in Dart converts the 3-D world landmarks into joint angles, smooths them with an exponential moving average, and uses only landmarks that are visible and in frame. Before counting begins, the user must hold an exercise-specific starting posture (score of at least 75 % for one second), guided by a reference "ghost" skeleton. Repetitions are counted by a generic finite-state machine with hysteresis, debouncing and duration limits, configured for 19 exercises. Each repetition is scored from weighted technique checks (60 %) and range of motion (40 %), and the single most important correction is shown on screen with the faulty joints highlighted. Session results (correct and incorrect repetitions, form accuracy, duration, joint-angle statistics and feedback) are stored through a secure Node.js/Express REST API in a PostgreSQL database and presented as history, dashboard statistics and progress charts. Automated tests built on synthetic poses check the angle calculations, the counting logic and the consistency of every exercise's reference poses, and all 16 backend API tests pass. **[MEASURE: add one sentence with your device trial result, e.g. "In trials on N exercises the counter agreed with manual counts in X % of repetitions."]**

**Keywords:** pose estimation, MediaPipe, BlazePose, biomechanics, repetition counting, finite-state machine, Flutter, real-time feedback, fitness.

---

## 3. Chapter 1: Introduction (points to expand)

- **Background:** growth of home workouts; cost of personal trainers; poor technique causes injuries (knee valgus in squats, sagging hips in push-ups).
- **Motivation:** smartphones now run accurate pose models in real time, so a phone can act as a basic coach.
- **Problem statement:** use [01 Project Overview](./01_Project_Overview.md) → *Problem Statement*.
- **Objectives:** the 8 objectives in doc 01.
- **Scope / limitations:** Android only; 19 bodyweight rep-based exercises; one person in frame; needs good light and the full body (or the required body parts) in view; rule-based scoring, not a medical assessment.
- **Organisation of the report:** one line per chapter.

---

## 4. Chapter 2: Literature Survey (structure + references to verify)

Organise it as a short history, then a comparison table, then the research gap.

1. **Classical / marker-based motion capture**: accurate but needs labs, markers and multiple cameras.
2. **Deep-learning 2-D pose estimation**: OpenPose (part affinity fields, multi-person, bottom-up) [3]; stacked hourglass / HRNet (high accuracy, heavy) [5]; PoseNet / MoveNet (lightweight, browser/mobile, 17 keypoints) [6].
3. **On-device 3-D pose**: BlazePose (detector–tracker, 33 keypoints, real time on phones) [1]; GHUM body model behind BlazePose GHUM 3D [2]; MediaPipe framework [4].
4. **Exercise analysis applications**: rule-based angle thresholds vs learned classifiers; commercial AI-fitness apps that count reps from the camera (describe in general terms; check any product claims you make).

**Comparison table to include**

| Approach | Keypoints | 3-D | Runs on phone in real time | Notes |
|---|---|---|---|---|
| OpenPose | 18/25 | No | No (GPU needed) | Multi-person |
| HRNet | 17 | No | No | High accuracy, heavy |
| MoveNet | 17 | No | Yes | No hands/feet detail |
| **BlazePose GHUM 3D (used)** | **33** | **Yes (world coords)** | **Yes** | Feet, hands, depth |

**Research gap AthletIQ addresses:** many demos count reps for 2–4 exercises with a single angle threshold. AthletIQ adds (a) a posture gate before counting, (b) hysteresis + debounce + duration limits, (c) occlusion-aware checks that never penalise what the camera can't see, (d) per-rep technique and ROM scoring, (e) automated consistency tests between reference poses and counting rules, and (f) full persistence and analytics, all on-device.

---

## 5. Chapter 3: Requirement Analysis

### 5.1 Feasibility
- **Technical:** pre-trained on-device model; open-source stack; runs on mid-range Android phones.
- **Economic:** no licence costs (open source); free tiers for Cloudinary; only a phone and a PC are needed.
- **Operational:** simple flow (pick exercise → set reps → train); no wearables.

### 5.2 Functional requirements

| ID | Requirement |
|---|---|
| FR1 | The user can register, log in, stay logged in and log out |
| FR2 | The user can view and edit their profile (name, age, weight, height) |
| FR3 | The system lists the supported exercises with search, details, instructions and demo media |
| FR4 | The user can set a target number of repetitions |
| FR5 | The system detects body landmarks in real time from the camera |
| FR6 | The system validates the starting posture before counting |
| FR7 | The system counts valid repetitions automatically and rejects invalid ones |
| FR8 | The system scores each repetition and gives live corrective feedback |
| FR9 | The system shows a session summary and stores the session |
| FR10 | The system keeps unsent sessions offline and uploads them later |
| FR11 | The user can view workout history and progress analytics |

### 5.3 Non-functional requirements

| ID | Category | Requirement |
|---|---|---|
| NFR1 | Privacy | No video or landmarks leave the device |
| NFR2 | Performance | Feedback updates every processed frame; frames are dropped rather than queued (no lag build-up) **[MEASURE fps / inference ms]** |
| NFR3 | Security | Hashed passwords, signed tokens, validated input, rate limiting |
| NFR4 | Reliability | Occluded joints never cause false counts; sessions are never lost (offline queue) |
| NFR5 | Usability | One feedback message at a time; visual guide for the start pose |
| NFR6 | Maintainability | All thresholds in one config file; one rule class per exercise |
| NFR7 | Portability | Flutter UI; native layer isolated behind platform channels |

### 5.4 Hardware / software requirements

| Development | Deployment |
|---|---|
| PC: Windows 10/11, 8 GB+ RAM | Android 7.0 (API 24)+ phone with a front camera |
| Flutter 3.50, Android Studio, Node.js 20+, PostgreSQL 14+ | Server with Node.js and PostgreSQL |

### 5.5 Use cases (draw a use-case diagram)
Actor **Athlete**: Register, Login, Edit Profile, Browse Exercises, View Exercise Demo, Configure Workout, Perform Workout (includes Detect Pose, Validate Posture, Count Reps, Give Feedback), View Summary, View History, View Progress, Logout.
Secondary actor **Backend server**: Store Session, Compute Analytics.

---

## 6. Chapter 4: System Design: Figure List

All of these diagrams (and more) are ready in **[`docs/diagrams/`](./diagrams/README.md)**: ER, class (6), component + deployment, use case, sequence (7), activity (5), DFD levels 0–2, flowcharts (8) and state diagrams (5). That's 43 Mermaid diagrams, all checked to render with Mermaid CLI. Export them as PNG/SVG from <https://mermaid.live>.

| Fig. | Diagram | Where to get it |
|---|---|---|
| 4.1 | Three-tier architecture | doc 03 *Overview* (ASCII; redraw in draw.io) |
| 4.2 | Full system flowchart | doc 03 Mermaid; render at <https://mermaid.live> and export PNG |
| 4.3 | DFD Level 0 (context) | Athlete ↔ AthletIQ App ↔ Backend/DB (draw yourself) |
| 4.4 | DFD Level 1 | Processes: Authenticate, Manage Profile, Browse Catalogue, Analyse Workout, Store Session, Generate Analytics |
| 4.5 | AI processing pipeline | doc 03 *AI Processing Pipeline* |
| 4.6 | Live workout sequence diagram | doc 03 *Live workout data flow* |
| 4.7 | Rep state machine (state diagram) | doc 06 §2: states TOP → DESCENDING → BOTTOM → ASCENDING → TOP |
| 4.8 | ER diagram | doc 04 §2 |
| 4.9 | Backend request lifecycle | doc 03 *Request lifecycle* |
| 4.10 | Screen-flow / navigation diagram | doc 03 *Screen flow* |
| 4.11 | Security layers | doc 03 *Security Architecture* |
| 4.12 | Class diagram (biomechanics) | `ExerciseAnalyzer` → uses `ExerciseRules` (abstract, 19 subclasses), `RepStateMachine`, `BiomechanicsEngine`, `ExerciseConfig`; `PoseDetectionService` → emits `PoseEvent` (`PoseDetected`/`NoPoseDetected`/`PoseError`) carrying `PoseFrame` of `PoseLandmark` |

### Module list (for the module description section)
1. Authentication module
2. Profile module
3. Exercise catalogue module
4. Pose detection module (native + bridge)
5. Biomechanics analysis module (engine, rules, FSM, analyzer)
6. Visual guidance module (skeleton, ghost pose, demo)
7. Workout session module (config, live HUD, summary, offline queue)
8. History & analytics module
9. Backend API & database module

---

## 7. Chapter 5: Algorithms (pseudocode to include)

### 7.1 Joint angle
```
function ANGLE(A, B, C):            // B is the joint (vertex), world coordinates
    u ← A − B ;  v ← C − B
    if |u| = 0 or |v| = 0: return NULL
    cosθ ← clamp((u · v) / (|u||v|), −1, 1)
    return arccos(cosθ) × 180 / π
```

### 7.2 Exponential moving average
```
s_t = s_{t−1} + α (x_t − s_{t−1}),  α = 0.5
reset s if no sample for 500 ms
```

### 7.3 Per-frame analysis
```
for each frame F:
    if no person: status ← "Waiting for person detection"; continue
    if required landmarks not visible/in frame: show framing hint; continue   // FSM untouched
    angles ← SMOOTH(MEASURE(F))
    if not postureValidated:
        score ← weighted mean of start-pose checks
        if score ≥ 75 % continuously for 1 s: postureValidated ← true
        draw ghost pose; continue
    signal ← exercise-specific angle (e.g. mean knee angle)
    event ← FSM.UPDATE(signal, time)
    techniqueScores ← exercise technique checks (NULL if not visible)
    if event = COMPLETED: score rep; reps++; if reps = target: finish
    feedback ← PRIORITISE(tracking issue, rep event, worst check, phase hint)
```

### 7.4 Repetition state machine
```
states: TOP, DESCENDING, BOTTOM, ASCENDING
TOP        → DESCENDING  when angle < topExit        (held 2 frames)
DESCENDING → BOTTOM      when angle ≤ bottomEnter
DESCENDING → TOP         when angle ≥ topEnter        ⇒ "insufficient depth"
BOTTOM     → ASCENDING   when angle > bottomExit
ASCENDING  → TOP         when angle ≥ topEnter        ⇒ rep COMPLETED
ASCENDING: falls ≥ 20° below its peak                 ⇒ "incomplete return"
reject rep if duration < 500 ms ("too fast"); abandon if > 12 s
inverted exercises (start low, peak high): negate angles, same logic
```

### 7.5 Rep scoring
```
ramp(x, good, bad) = 100 at good, 0 at bad, linear in between
technique = weighted mean of non-NULL technique checks over the rep
ROM       = ramp(deepest angle, romFull, romNone)
repScore  = (0.6 × technique + 0.4 × ROM)
correct   ⇔ repScore ≥ 70
session accuracy = mean repScore
```

### 7.6 Threshold table
Include the 19-row table from doc 06 §2 (signal, view, start enter/exit, far-end enter/exit) as a table in this chapter or an appendix.

---

## 8. Chapter 6–7: Implementation & Testing Pointers

- **Tech stack table** → doc 02 *Overview* table.
- **Code snippets worth showing** (short, 10–25 lines each):
  - `BiomechanicsEngine.angle()` (`frontend/lib/features/biomechanics/biomechanics_engine.dart`)
  - `RepStateMachine.update()` (`rep_state_machine.dart`)
  - One rule class, e.g. `SquatRules` (`exercise_rules.dart`)
  - Kotlin `detectAsync` + EventChannel send (`PoseCameraController.kt`)
  - Express `authenticate` middleware (`backend/src/middleware/auth.middleware.js`)
  - Zod `workoutSessionSchema` (`backend/src/validators/schemas.js`)
  - Prisma `WorkoutSession` model (`backend/prisma/schema.prisma`)
- **API table** → doc 09 *Endpoint Summary* (18 rows).
- **Test-case tables** → doc 10 §2 (backend, with Pass results), §3 (Flutter areas), §4 (19 manual test cases: add an "Actual result" and "Pass/Fail" column after running them).

Test levels to describe: **unit** (angle maths, FSM, scoring), **integration** (analyzer with synthetic pose sequences; API + database via Supertest), **system** (device checklist), **acceptance** (trial with users).

---

## 9. Chapter 8: Results & Discussion

### 9.1 Screenshots to capture (phone, light background)

| # | Screen | Notes |
|---|---|---|
| S1 | Splash | |
| S2 | Login / Register (with a validation error) | |
| S3 | Dashboard | after a few workouts so the chart has data |
| S4 | Exercise catalogue | search "squat" |
| S5 | Exercise detail with GIF and instructions | |
| S6 | Watch Demo (stick figure with angle arc) | |
| S7 | Workout config | |
| S8 | Live: posture validation with ghost skeleton + checklist | |
| S9 | Live: tracking with skeleton, rep counter, form ring | |
| S10 | Live: form error with red joints and message | e.g. knees caving in |
| S11 | Workout summary (score, joint stats, feedback) | |
| S12 | History | |
| S13 | Progress (bar chart, exercise mastery) | |
| S14 | Profile | |
| S15 | Swagger UI (`/api-docs`) | backend proof |
| S16 | Prisma Studio / pgAdmin showing `workout_sessions` rows | database proof |
| S17 | Terminal: `npm test` 16 passed | |
| S18 | Terminal: `flutter test` result | after the tests can run |

### 9.2 Measurements to collect **[MEASURE]**

| Metric | How |
|---|---|
| Rep-count accuracy per exercise | doc 10 §5 trial table (≥ 20 reps × 5–6 exercises) |
| Bad-rep detection rate | deliberately shallow / fast reps flagged ÷ total bad reps |
| Inference time per frame | `PoseFrame.inferenceMs` is already reported by the native layer; log or display its average |
| Effective FPS | count frames per second in the analyzer (add a temporary debug print) |
| Posture validation time | stored per session as metric `posture_validation_s`; query the `session_metrics` table |
| API response time | Swagger / Postman timings or `curl -w "%{time_total}"` |
| Phone model, Android version, lighting, distance | record for every trial |

Useful SQL for results:
```sql
-- average posture validation time per exercise
SELECT e.name, ROUND(AVG(m.metric_value)::numeric, 2) AS avg_validation_s
FROM session_metrics m
JOIN workout_sessions s ON s.id = m.session_id
JOIN exercises e ON e.id = s.exercise_id
WHERE m.metric_name = 'posture_validation_s'
GROUP BY e.name ORDER BY e.name;

-- accuracy and correct-rep ratio per exercise
SELECT e.name, COUNT(*) sessions,
       ROUND(AVG(s.average_form_accuracy)::numeric, 1) avg_accuracy,
       ROUND(100.0 * SUM(s.correct_reps) / NULLIF(SUM(s.completed_reps), 0), 1) correct_pct
FROM workout_sessions s JOIN exercises e ON e.id = s.exercise_id
WHERE s.session_status = 'completed'
GROUP BY e.name ORDER BY e.name;
```

### 9.3 Discussion points
- Why world landmarks give better angles than pixel coordinates.
- Effect of hysteresis/debounce: no double counts from jitter (backed by unit tests).
- Occlusion handling: checks that can't be seen are skipped, not failed.
- Camera placement matters: side view for floor exercises, front view for standing ones.
- **Limitations:** one person only; sensitive to poor lighting, loose clothing and unusual angles; thresholds are fixed rather than personalised; exercises with equipment and timed holds are not supported; scoring is heuristic, not clinically validated; Android only.

---

## 10. Chapter 9: Conclusion (draft)

> AthletIQ shows that a standard Android phone can act as a real-time exercise coach without sending any video to a server. By combining MediaPipe's on-device 3-D pose estimation with a rule-based biomechanics engine, the system validates the starting posture, counts repetitions reliably with a hysteresis-based state machine, scores each repetition on technique and range of motion, and gives focused corrective feedback for 19 bodyweight exercises. A secure REST backend stores every session and turns it into history and progress analytics. Automated tests confirm the core mathematics and counting behaviour, including consistency between each exercise's reference poses and its counting rules. Future work includes voice coaching, timed-hold exercises, personalised thresholds, an iOS version and cloud deployment (see doc 12).

---

## 11. References (IEEE style; verify each one before citing)

[1] V. Bazarevsky, I. Grishchenko, K. Raveendran, T. Zhu, F. Zhang and M. Grundmann, "BlazePose: On-device Real-time Body Pose Tracking," arXiv:2006.10204, 2020.

[2] H. Xu, E. G. Bazavan, A. Zanfir, W. T. Freeman, R. Sukthankar and C. Sminchisescu, "GHUM & GHUML: Generative 3D Human Shape and Articulated Pose Models," in *Proc. IEEE/CVF CVPR*, 2020.

[3] Z. Cao, G. Hidalgo, T. Simon, S.-E. Wei and Y. Sheikh, "OpenPose: Realtime Multi-Person 2D Pose Estimation Using Part Affinity Fields," *IEEE Trans. Pattern Anal. Mach. Intell.*, vol. 43, no. 1, 2021 (arXiv:1812.08008).

[4] C. Lugaresi et al., "MediaPipe: A Framework for Building Perception Pipelines," arXiv:1906.08172, 2019.

[5] K. Sun, B. Xiao, D. Liu and J. Wang, "Deep High-Resolution Representation Learning for Human Pose Estimation," in *Proc. IEEE/CVF CVPR*, 2019.

[6] Google, "MoveNet: Ultra fast and accurate pose detection model," TensorFlow Hub / TensorFlow Blog, 2021.

[7] Google AI Edge, "Pose landmark detection guide (MediaPipe Tasks)," developers.google.com/mediapipe (accessed: add date).

[8] Flutter documentation, flutter.dev; Android CameraX documentation, developer.android.com/training/camerax (accessed: add date).

[9] Prisma documentation, prisma.io/docs; Express documentation, expressjs.com (accessed: add date).

[10] M. Jones, "JSON Web Token (JWT)," RFC 7519, IETF, 2015.

[11] N. Provos and D. Mazières, "A Future-Adaptable Password Scheme," in *Proc. USENIX Annual Technical Conference*, 1999 (bcrypt).

Add 3–5 papers on exercise or rep counting from pose estimation, found on Google Scholar or IEEE Xplore (search "pose estimation exercise repetition counting", "fitness form correction pose estimation"), and cite them in Chapter 2.

---

## 12. Abbreviations

| Abbr. | Meaning |
|---|---|
| AI | Artificial Intelligence |
| API | Application Programming Interface |
| CDN | Content Delivery Network |
| DFD | Data Flow Diagram |
| EMA | Exponential Moving Average |
| ER | Entity Relationship |
| FPS | Frames Per Second |
| FSM | Finite-State Machine |
| GHUM | Generative 3D Human Shape and Articulated Pose Model |
| JWT | JSON Web Token |
| ORM | Object-Relational Mapping |
| REST | Representational State Transfer |
| ROM | Range of Motion |
| SDK | Software Development Kit |
| UUID | Universally Unique Identifier |

---

## 13. Viva Preparation: Likely Questions

| Question | Short answer |
|---|---|
| Why MediaPipe and not OpenPose? | OpenPose needs a GPU and gives 2-D only; BlazePose runs in real time on a phone, gives 33 points and 3-D world coordinates |
| Why world landmarks for angles? | They are in metres and not stretched by the camera aspect ratio, so angles are geometrically correct |
| How do you avoid double counting? | Hysteresis (separate enter/exit thresholds), 2-frame debounce, minimum rep duration |
| What if part of the body is hidden? | Angles touching unreliable landmarks are NULL; such frames neither advance nor reset the FSM; technique checks are skipped, not failed |
| How is accuracy calculated? | Per rep: 0.6 × weighted technique + 0.4 × ROM ramp; session = mean of reps; never uses detection confidence |
| Did you train a model? | No. A pre-trained pose model is used; the exercise logic is interpretable rules, so it needs no labelled dataset and every decision can be explained |
| Why rules instead of ML classification? | No labelled dataset needed, transparent feedback ("knees inward"), easy to tune, deterministic and unit-testable |
| How is privacy ensured? | Inference on-device; only summary numbers are sent; passwords hashed; JWT over the API |
| What happens offline? | The workout works fully; the session is queued in SharedPreferences and uploaded at the next workout |
| How do you know the reference poses are right? | An automated test runs each exercise's ghost/demo pose through the real analyzer: it must validate and count exactly one rep |
| How do you add a new exercise? | Add an `ExerciseType`, thresholds in `exercise_config.dart`, a rule class in `exercise_rules.dart`, reference poses in `target_pose.dart`, and a seed entry |
| Limitations? | See §9.3 |
