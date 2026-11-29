# 03 · System Architecture

---

## Overview

AthletIQ is a **three-tier client–server system** with an **on-device AI pipeline** inside the mobile client.

```
┌──────────────────────────────────────────────────────────┐
│  TIER 1 · Mobile client (Android)                         │
│  Flutter UI + Provider state + Dart biomechanics engine   │
│  Kotlin native layer: CameraX + MediaPipe Pose Landmarker │
├──────────────────────────────────────────────────────────┤
│  TIER 2 · REST API (Node.js / Express)                    │
│  Auth · Profile · Exercises · Workouts · Analytics        │
├──────────────────────────────────────────────────────────┤
│  TIER 3 · PostgreSQL (via Prisma ORM)                     │
│  users · user_profiles · exercises · workout_sessions ·   │
│  session_metrics · session_feedback                       │
└──────────────────────────────────────────────────────────┘
          External: Cloudinary CDN (exercise images / GIFs)
```

**Key design decision:** all AI inference happens **on the phone**. The backend never receives video frames or landmarks, only the session summary after a workout (reps, accuracy, duration, joint statistics, feedback messages).

---

## Full System Flowchart

```mermaid
flowchart TD
    USER((Athlete)) --> UI

    subgraph MOBILE["Flutter app (Android)"]
        UI["Screens & widgets"]
        PROV["Providers (ChangeNotifier)"]
        REPO["Repositories"]
        API_SVC["ApiService (http + JWT)"]
        PREF["SharedPreferences (offline queue)"]
        subgraph NATIVE["Kotlin native layer"]
            CAM["CameraX Preview + ImageAnalysis"]
            MP["MediaPipe Pose Landmarker (Full)"]
        end
        PDS["PoseDetectionService (Stream of PoseEvent)"]
        ANA["ExerciseAnalyzer"]
        RULES["ExerciseRules (19 exercises)"]
        FSM["RepStateMachine"]
        PAINT["SkeletonPainter / GhostPosePainter"]
    end

    subgraph BACKEND["Node.js backend"]
        MW["Helmet · CORS · Rate limit"]
        ROUTES["Express routers"]
        AUTH["JWT auth + Zod validation"]
        CTRL["Controllers"]
        SVC["Services"]
        PRISMA["Prisma Client"]
    end

    subgraph DB["PostgreSQL"]
        T1["users / user_profiles"]
        T2["exercises"]
        T3["workout_sessions"]
        T4["session_metrics / session_feedback"]
    end

    CDN[("Cloudinary CDN")]

    UI --> PROV --> REPO --> API_SVC
    REPO <--> PREF
    API_SVC -->|"HTTPS/HTTP JSON, Bearer token"| MW
    MW --> ROUTES --> AUTH --> CTRL --> SVC --> PRISMA
    PRISMA --> T1 & T2 & T3 & T4
    UI -->|"Image.network"| CDN

    CAM -->|"frames"| MP
    MP -->|"33 landmarks / frame (EventChannel)"| PDS
    PDS --> ANA
    ANA --> RULES
    ANA --> FSM
    ANA -->|"state, feedback, rep events"| UI
    PDS --> PAINT --> UI
```

---

## Frontend Architecture

The Flutter app uses a **feature-first** layout with a shared data layer.

```
frontend/lib/
├── main.dart                         # Entry point
├── app.dart                          # MaterialApp, MultiProvider, theme, router
├── core/
│   ├── constants/app_constants.dart  # API base URL, storage keys, routes, rep options
│   ├── routing/app_router.dart       # Named-route table (12 routes)
│   ├── services/api_service.dart     # HTTP wrapper, JWT header, secure storage
│   └── theme/app_theme.dart          # Colours (blue #2563EB / white), text styles
├── data/
│   ├── models/models.dart            # UserModel, ExerciseModel, WorkoutSession, …
│   └── repositories/repositories.dart# Auth, Exercise, Workout (+offline queue), Analytics
├── shared/widgets/widgets.dart       # Reusable cards, buttons, empty states
└── features/
    ├── providers.dart                # 8 ChangeNotifier providers
    ├── main_nav_screen.dart          # Bottom nav: Home · History · Progress · Profile
    ├── authentication/screens/       # splash, login, register
    ├── dashboard/screens/            # dashboard_screen
    ├── exercises/screens/            # exercise_list, exercise_detail
    ├── workout/screens/              # workout_config, workout (live), workout_summary
    ├── history/screens/              # history_screen
    ├── progress/screens/             # progress_screen
    ├── profile/screens/              # profile_screen
    ├── pose_detection/
    │   ├── models/pose_landmark.dart          # PoseLandmark, PoseFrame, landmark indices
    │   ├── services/pose_detection_service.dart # Method/EventChannel bridge
    │   └── widgets/
    │       ├── skeleton_painter.dart          # Live skeleton overlay
    │       └── target_pose_painter.dart       # Ghost pose + animated demo
    └── biomechanics/
        ├── biomechanics_engine.dart  # Angles, lean, ramp scoring, EMA smoothing
        ├── exercise_config.dart      # ExerciseType enum + all thresholds
        ├── rep_state_machine.dart    # Generic rep FSM
        ├── exercise_rules.dart       # Per-exercise visibility/posture/technique rules
        ├── exercise_analyzer.dart    # Orchestrator + session summary
        └── target_pose.dart          # Reference poses (forward kinematics)

frontend/android/app/src/main/
├── kotlin/com/athletiq/athletiq/
│   ├── MainActivity.kt               # Registers controller + platform view
│   ├── PoseCameraController.kt       # CameraX, MediaPipe, channels
│   └── CameraPreviewFactory.kt       # Native PreviewView as a Flutter platform view
└── assets/pose_landmarker_full.task  # MediaPipe model (~9 MB)
```

### Screen flow

```mermaid
flowchart LR
    SPL[Splash] -->|token valid| NAV
    SPL -->|no token| LOG[Login]
    LOG <--> REG[Register]
    LOG --> NAV
    REG --> NAV
    subgraph NAV["Main navigation"]
        HOME[Dashboard]
        HIS[History]
        PRO[Progress]
        PRF[Profile]
    end
    HOME --> CAT[Exercise catalogue]
    CAT --> DET[Exercise detail]
    DET --> CFG[Workout config]
    CFG --> WRK[Live workout]
    WRK --> SUM[Workout summary]
    SUM -->|Do another set| CFG
    SUM -->|Continue| HOME
```

### Data flow (UI ↔ backend)

```mermaid
flowchart LR
    SCREEN["Screen"] -->|"context.watch"| PROVIDER["Provider"]
    PROVIDER -->|"calls"| REPO["Repository"]
    REPO --> API["ApiService"]
    API -->|"JSON"| REPO
    REPO --> PROVIDER
    PROVIDER -->|"notifyListeners()"| SCREEN
```

### Live workout data flow

```mermaid
sequenceDiagram
    participant K as Kotlin (CameraX + MediaPipe)
    participant EC as EventChannel
    participant PS as PoseDetectionService
    participant AN as ExerciseAnalyzer
    participant RS as ExerciseRules + RepStateMachine
    participant UI as WorkoutScreen (HUD + painters)
    participant WP as WorkoutProvider
    participant API as Backend

    K->>EC: Float64 arrays (33 image + 33 world landmarks)
    EC->>PS: event {type: pose | noPose | error}
    PS->>UI: PoseFrame (skeleton repaint via ValueNotifier)
    PS->>AN: process(frame)
    AN->>RS: visibility → posture → signals → FSM update
    RS-->>AN: phase, rep events, technique checks
    AN-->>UI: state (status, reps, form %, feedback, red joints)
    Note over AN,UI: target reached or user ends
    UI->>WP: endSession(summary)
    WP->>API: POST /api/workouts
    API-->>WP: 201 Created (or queued offline on failure)
```

---

## Backend Architecture

Layered pattern: **Routes → Middleware → Controllers → Services → Prisma**.

```
backend/
├── server.js                    # Starts HTTP server, graceful shutdown
├── src/
│   ├── app.js                   # Express app: Helmet, CORS, rate limit, Swagger, routes
│   ├── config/
│   │   ├── database.js          # Prisma client singleton
│   │   └── cloudinary.js        # Cloudinary SDK config (not yet used by a route)
│   ├── routes/                  # auth, profile, exercise, workout, analytics
│   ├── middleware/
│   │   ├── auth.middleware.js   # JWT verification + user existence check
│   │   ├── error.middleware.js  # Central error handler (Prisma, JWT, Zod)
│   │   └── notFound.middleware.js
│   ├── controllers/             # HTTP layer: parse request, send JSON
│   ├── services/                # Business logic + Prisma queries
│   └── validators/schemas.js    # Zod schemas + validate() middleware
├── prisma/
│   ├── schema.prisma
│   ├── migrations/20261126195029_init/
│   ├── seed.js                  # 19 exercises (upsert) + retire old ones
│   └── backups/                 # JSON backups of retired exercises
└── tests/api.test.js            # Jest + Supertest
```

### Request lifecycle

```mermaid
flowchart TD
    REQ["HTTP request"] --> HELMET["Helmet headers"]
    HELMET --> CORS["CORS"]
    CORS --> RL["Global rate limit (100 / 15 min)"]
    RL --> JSON["express.json (10 MB)"]
    JSON --> ROUTER["Router"]
    ROUTER --> ARL["Auth rate limit (10 / 15 min, auth routes only)"]
    ARL --> AUTH_MW["authenticate (JWT)"]
    ROUTER --> AUTH_MW
    AUTH_MW --> VAL["validate(Zod schema)"]
    VAL --> CTRL["Controller"]
    CTRL --> SVC["Service"]
    SVC --> DB["Prisma → PostgreSQL"]
    DB --> SVC --> CTRL --> RES["{ success, data }"]
    AUTH_MW -->|401| ERR["errorHandler"]
    VAL -->|400| RES
    SVC -->|"throws (404/403/409)"| ERR
    ERR --> RES
```

---

## Database Architecture

See [04 Database Design](./04_Database_Design.md).

```mermaid
flowchart LR
    U["users"] -->|1:1| UP["user_profiles"]
    U -->|1:N| WS["workout_sessions"]
    E["exercises"] -->|1:N| WS
    WS -->|1:N| SM["session_metrics"]
    WS -->|1:N| SF["session_feedback"]
```

---

## AI Processing Pipeline

```mermaid
flowchart TD
    CAM["CameraX ImageAnalysis (4:3, RGBA, keep latest)"] --> BMP["toBitmap() + rotate upright"]
    BMP --> MPL["PoseLandmarker.detectAsync (LIVE_STREAM)"]
    MPL --> PACK["Pack 33 image + 33 world landmarks as Float64"]
    PACK --> EC["EventChannel"]
    EC --> PF["PoseFrame (Dart)"]
    PF --> VIS["Visibility & framing check (visibility ≥ 0.5, in frame)"]
    VIS --> MEAS["Measure angles (world coords) + EMA smoothing"]
    MEAS --> POST{"Posture validated?"}
    POST -->|"no: score ≥ 75 % for 1 s?"| GHOST["Ghost pose + checklist"]
    POST -->|yes| FSM["RepStateMachine (hysteresis, debounce)"]
    FSM --> REP["Rep event: completed / too shallow / too fast / timed out"]
    MEAS --> TECH["Technique checks (weighted)"]
    TECH --> SCORE["Rep score = 0.6 technique + 0.4 ROM"]
    REP --> SCORE
    SCORE --> FB["Feedback priority → one message"]
    FB --> HUD["HUD + red joints on skeleton"]
```

---

## Security Architecture

```mermaid
flowchart TD
    subgraph CLIENT["Mobile client"]
        FSS["flutter_secure_storage (Keystore)"] --> TOKEN["JWT"]
    end
    subgraph SERVER["Backend"]
        HL["Helmet"] --> RL["Rate limiting"]
        RL --> JV["JWT verify (HS256, expiry) + user exists"]
        JV --> ZOD["Zod validation"]
        ZOD --> OWN["Ownership check (sessions)"]
        OWN --> PRISMA["Prisma (parameterised SQL)"]
        BCRYPT["bcrypt (12 rounds)"] -.-> PRISMA
    end
    TOKEN -->|"Authorization: Bearer"| HL
```

| Threat | Mitigation |
|--------|-----------|
| Brute-force login | Auth rate limit (10 / 15 min) + bcrypt cost |
| Password leak from DB | bcrypt hashes only, never plaintext |
| Token theft on device | Encrypted secure storage |
| Forged / expired token | HS256 signature + `exp` check; deleted users rejected |
| Malformed input | Zod schemas, 400 errors |
| SQL injection | Prisma parameterised queries |
| Reading another user's sessions | Service-level ownership check → 403 |
| Header attacks | Helmet |
| Video privacy | Frames never leave the device |

---

## Deployment (development vs production)

| Aspect | Development (current) | Production (target) |
|--------|-------------|---------------------|
| Backend | `npm run dev` on `localhost:3000` | Cloud VM / container behind Nginx |
| Database | Local PostgreSQL (`athleteiq_db`) | Managed PostgreSQL |
| TLS | None (HTTP on LAN) | HTTPS (Let's Encrypt) |
| Secrets | `.env` file | Environment / secret manager |
| App API URL | LAN IP in `app_constants.dart` (e.g. `http://192.168.x.x:3000/api`) | Production domain |
| Media | Cloudinary | Cloudinary |
