# 01 · Project Overview

---

## Project Name

**AthletIQ**

## Tagline

> *Train Smarter. Move Better.*

## Classification

AI-Based Real-Time Athlete Performance, Strength and Biomechanical Analysis System

---

## Problem Statement

Modern athletes — from beginners to semi-professionals — routinely perform resistance and bodyweight training without access to real-time, objective feedback on their movement quality. The consequences are significant:

- **Injury risk**: Incorrect joint angles during squats or lunges place excessive load on knees and spine.
- **Ineffective training**: Poor form reduces muscular activation, limiting strength gains.
- **Absent feedback loop**: Without a personal coach present, athletes have no mechanism to detect and correct errors mid-set.
- **Cost barrier**: Professional biomechanical analysis and personal coaching are financially inaccessible to most people.
- **Reactive (not proactive) correction**: Most fitness apps log data after the fact; they do not intervene in real time.

AthletIQ directly addresses these gaps by embedding a full biomechanical analysis engine into a mobile device that an athlete already carries.

---

## Objectives

1. **Deliver on-device, real-time pose estimation** at ≥ 30 FPS without requiring a cloud round-trip, ensuring privacy and low latency using MediaPipe BlazePose GHUM 3D.

2. **Compute clinically meaningful joint angles** (knee flexion, hip flexion, elbow flexion, spinal alignment) using the law of cosines applied to 3D landmark coordinates.

3. **Provide exercise-specific biomechanical feedback** during 10 bodyweight exercises (Squats, Push-Ups, Lunges, Cross-Armed Sit-Ups, Mountain Climbers, Jumping Jacks, Glute Bridges, Pike Push-Ups, High Knees, Leg Raises), expandable to additional exercises through a modular analysis engine.

4. **Automate repetition counting** via per-exercise state machines, removing the cognitive burden of manual counting from the athlete.

5. **Persist and surface workout analytics** — session history, weekly volume, form accuracy trends, and exercise frequency — to enable long-term performance monitoring and progression tracking.

6. **Maintain a comprehensive exercise catalogue** (~1,324 exercises) with instructional images and videos sourced from the Gym Visual dataset, enabling athletes to learn proper form before training.

7. **Secure all user data** with JWT authentication, bcrypt password hashing, rate limiting, and HTTPS-ready architecture, meeting modern mobile security expectations.

---

## Proposed Solution

AthletIQ is a **three-tier mobile system**:

| Tier | Technology | Role |
|------|-----------|------|
| Mobile Client | Flutter (Android) | UI, camera pipeline, pose rendering |
| AI Engine | MediaPipe + Kotlin (native Android) | On-device landmark detection, angle computation |
| Backend | Node.js + Express + PostgreSQL | Auth, data persistence, analytics |

The athlete opens the app, selects an exercise, and positions their device camera to capture their body. The Kotlin native layer activates CameraX, feeds frames into MediaPipe Pose Landmarker, and streams 33 3D body landmarks to the Flutter UI over an EventChannel at 30 FPS. The Flutter biomechanics engine computes joint angles, runs the exercise state machine, counts reps, evaluates form, and renders live overlay feedback — all without sending video to any server.

After each session, aggregated metrics (reps, sets, form accuracy, duration) are sent to the Node.js backend, where they are stored in PostgreSQL and made available through analytics endpoints.

---

## Core Features

| # | Feature Module | Description |
|---|----------------|-------------|
| 1 | **Authentication** | Email/password registration and login; JWT access tokens; bcrypt hashing; secure token storage |
| 2 | **User Profile** | Persistent profile: name, height, weight, age, fitness level, goals |
| 3 | **Dashboard** | Personalised home screen: today's summary, streak, quick-start workout cards |
| 4 | **Exercise Catalogue** | Searchable and filterable list of ~1,324 exercises with categories, GIF previews, and video links |
| 5 | **Real-Time Pose Detection** | MediaPipe BlazePose GHUM 3D on-device; 33 landmarks streamed at 30 FPS via Kotlin EventChannel |
| 6 | **Biomechanical Analysis** | Joint angle computation using law of cosines; posture matching with normalised landmark coordinates |
| 7 | **Rep Counting** | State-machine-driven automatic rep counter per exercise; supports concurrent bilateral movement |
| 8 | **Form Feedback** | Real-time textual cues displayed on camera overlay; form accuracy score (0–100%) per rep |
| 9 | **Workout Session Management** | Start, pause, resume, and complete sessions; sets × reps configuration |
| 10 | **Workout History** | Chronological list of past sessions; drill-down into per-exercise per-set metrics |
| 11 | **Analytics Dashboard** | Weekly volume chart; exercise frequency heatmap; form accuracy trend over time |
| 12 | **Settings & Preferences** | Unit system (metric/imperial), notification toggle, theme, account deletion |
| 13 | **Dark / Light Theme** | System-aware dynamic theming with AthletIQ brand colour palette |

---

## Project Scope

### In Scope

- Android mobile application (Flutter; API 24+)
- On-device AI inference only (no cloud video upload)
- 10 fully analysed bodyweight exercises (no equipment): Squats, Push-Ups, Lunges, Cross-Armed Sit-Ups, Mountain Climbers, Jumping Jacks, Glute Bridges, Pike Push-Ups, High Knees, Leg Raises
- RESTful backend API with PostgreSQL persistence
- Exercise catalogue seeded from Gym Visual dataset
- User authentication and profile management
- Session history and analytics

### Out of Scope (MVP)

- iOS deployment (architecture supports it; not tested)
- Web or desktop application
- Real-time video streaming to a coach
- Wearable / smartwatch integration
- Nutritional tracking
- Social / community features

---

## Expected Outcomes

| Outcome | Success Criterion |
|---------|------------------|
| **Accurate pose detection** | ≥ 85% landmark visibility confidence across test subjects in indoor lighting |
| **Rep counting accuracy** | ≥ 95% agreement with manually counted ground-truth reps across 4 exercises |
| **Form feedback latency** | Feedback message displayed within 100 ms of a form deviation being detected |
| **API response time** | 95th-percentile response time < 200 ms for all CRUD endpoints under normal load |
| **Session persistence** | 100% of completed sessions saved and retrievable from workout history |
| **Catalogue coverage** | ≥ 1,300 exercises available in the searchable catalogue after seed |

---

## Document Navigation

| Document | Topic |
|----------|-------|
| [02 Technology Stack](./02_Technology_Stack.md) | Detailed rationale for every technology choice |
| [03 System Architecture](./03_System_Architecture.md) | Layered architecture diagrams |
| [04 Database Design](./04_Database_Design.md) | Schema, ER diagram, example records |
| [05 AI and Pose Detection](./05_AI_and_Pose_Detection.md) | MediaPipe integration, landmark pipeline |
| [06 Exercise Analysis](./06_Exercise_Analysis.md) | Angle calculation, state machines, thresholds |
| [07 Project Setup](./07_Project_Setup.md) | Step-by-step installation guide |
| [08 Dataset and Licensing](./08_Dataset_and_Licensing.md) | Gym Visual dataset details and attribution |
| [09 API Documentation](./09_API_Documentation.md) | Full REST endpoint reference |
| [10 Testing Guide](./10_Testing_Guide.md) | Unit, integration, and device testing |
| [11 Backend Architecture](./11_Backend_Architecture.md) | Express internals, middleware, security |
| [12 Future Enhancements](./12_Future_Enhancements.md) | Roadmap: implemented vs. planned |
| [DEVELOPMENT_PROGRESS](./DEVELOPMENT_PROGRESS.md) | Live progress tracker |
