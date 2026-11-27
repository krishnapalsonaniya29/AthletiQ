# 03 · System Architecture

---

## Overview

AthletIQ follows a **three-layer client-server architecture** augmented by an on-device AI processing pipeline that runs entirely within the mobile client.

```
┌─────────────────────────────────────────────────────┐
│               LAYER 1: Flutter Mobile Client         │
│         (UI + State + AI Engine + Camera)            │
├─────────────────────────────────────────────────────┤
│               LAYER 2: Node.js REST API              │
│         (Auth + Business Logic + Analytics)          │
├─────────────────────────────────────────────────────┤
│               LAYER 3: PostgreSQL Database           │
│         (Persistent Storage + Relational Data)       │
└─────────────────────────────────────────────────────┘
```

The key architectural distinction of AthletIQ is that **AI inference happens entirely on-device** (Layer 1). The backend (Layer 2) never receives raw video or landmark data — only summarised session metrics after a workout is complete.

---

## Full System Flowchart

```mermaid
flowchart TD
    subgraph MOBILE["📱 Flutter Mobile App"]
        UI["Flutter UI\n(Screens & Widgets)"]
        PROV["Provider\nState Management"]
        API_SVC["ApiService\nHTTP Client"]
        subgraph NATIVE["Kotlin Native Layer"]
            CAM["CameraX\nCamera Pipeline"]
            MP["MediaPipe\nPose Landmarker"]
        end
        EC["EventChannel\nLandmark Stream"]
        BIO["Biomechanics\nEngine"]
        SM["Exercise\nState Machine"]
        RC["Rep\nCounter"]
        FF["Form\nFeedback"]
        PAINT["CustomPainter\nSkeleton Overlay"]
    end

    subgraph BACKEND["🖥️ Node.js Backend"]
        ROUTES["Express Routes"]
        MW["Middleware\nAuth / Rate-limit / Helmet"]
        CTRL["Controllers"]
        SVC["Services"]
        PRISMA["Prisma ORM"]
    end

    subgraph DB["🗄️ PostgreSQL"]
        USERS["users"]
        PROFILES["user_profiles"]
        EXERCISES["exercises"]
        SESSIONS["workout_sessions"]
        METRICS["session_metrics"]
        FEEDBACK["session_feedback"]
    end

    USER((👤 Athlete)) --> UI
    UI --> PROV
    PROV --> API_SVC
    API_SVC -->|"JWT Bearer\nHTTP REST"| ROUTES

    CAM -->|"ImageProxy\nframes"| MP
    MP -->|"33 Landmarks\nper frame"| EC
    EC -->|"Stream<List>"| BIO
    BIO --> SM
    SM --> RC
    SM --> FF
    BIO --> PAINT
    PAINT --> UI

    ROUTES --> MW
    MW --> CTRL
    CTRL --> SVC
    SVC --> PRISMA

    PRISMA --> USERS
    PRISMA --> PROFILES
    PRISMA --> EXERCISES
    PRISMA --> SESSIONS
    PRISMA --> METRICS
    PRISMA --> FEEDBACK
```

---

## Frontend Architecture

The Flutter app uses a **feature-first** folder structure. Each feature is a self-contained module with its own screens, widgets, providers, and models.

```
lib/
├── core/
│   ├── constants/
│   │   ├── api_constants.dart       # Base URL, endpoint paths
│   │   └── app_constants.dart       # App-wide constants
│   ├── theme/
│   │   ├── app_theme.dart           # Light + dark ThemeData
│   │   └── app_colors.dart          # Brand colour palette
│   └── utils/
│       ├── angle_calculator.dart    # Joint angle math
│       └── validators.dart          # Form input validators
│
├── features/
│   ├── auth/
│   │   ├── screens/                 # LoginScreen, RegisterScreen
│   │   ├── providers/               # AuthProvider (ChangeNotifier)
│   │   └── models/                  # UserModel
│   ├── dashboard/
│   │   ├── screens/                 # DashboardScreen
│   │   └── widgets/                 # TodaySummaryCard, QuickStartCard
│   ├── exercises/
│   │   ├── screens/                 # ExerciseListScreen, ExerciseDetailScreen
│   │   ├── providers/               # ExerciseProvider
│   │   └── models/                  # ExerciseModel
│   ├── pose_detection/
│   │   ├── screens/                 # PoseDetectionScreen
│   │   ├── widgets/                 # SkeletonPainter, FeedbackOverlay
│   │   ├── providers/               # PoseProvider
│   │   └── services/
│   │       ├── mediapipe_service.dart   # EventChannel subscription
│   │       ├── biomechanics_engine.dart # Angle + posture computation
│   │       ├── exercise_state_machine.dart
│   │       └── form_feedback_service.dart
│   ├── workouts/
│   │   ├── screens/                 # WorkoutHistoryScreen, SessionDetailScreen
│   │   ├── providers/               # WorkoutProvider
│   │   └── models/                  # WorkoutSessionModel, SessionMetricModel
│   ├── analytics/
│   │   ├── screens/                 # AnalyticsDashboardScreen
│   │   ├── widgets/                 # WeeklyVolumeChart, AccuracyTrendChart
│   │   └── providers/               # AnalyticsProvider
│   └── profile/
│       ├── screens/                 # ProfileScreen, EditProfileScreen
│       └── providers/               # ProfileProvider
│
└── main.dart                        # App entry point, MultiProvider setup
```

### Frontend Data Flow

```mermaid
flowchart LR
    SCREEN["Screen\n(StatelessWidget)"] -->|"watches"| PROVIDER["Provider\n(ChangeNotifier)"]
    PROVIDER -->|"calls"| API["ApiService\n(HTTP)"]
    API -->|"response"| PROVIDER
    PROVIDER -->|"notifyListeners"| SCREEN
```

### Pose Detection Screen Data Flow

```mermaid
sequenceDiagram
    participant K as Kotlin Native
    participant EC as EventChannel
    participant PP as PoseProvider
    participant BE as BiomechanicsEngine
    participant SM as StateMachine
    participant UI as Flutter UI

    K->>EC: Push landmark list (33 points)
    EC->>PP: Stream<dynamic> event
    PP->>BE: computeAngles(landmarks)
    BE->>SM: updateState(angles)
    SM->>PP: repCount, phase, feedback
    PP->>UI: notifyListeners()
    UI->>UI: Repaint CustomPainter + overlay
```

---

## Backend Architecture

The Node.js backend follows a **layered MVC-like pattern**: Routes → Middleware → Controllers → Services → Prisma.

```
backend/
├── src/
│   ├── app.js                     # Express app factory
│   ├── server.js                  # HTTP server entry point
│   ├── routes/
│   │   ├── auth.routes.js
│   │   ├── profile.routes.js
│   │   ├── exercise.routes.js
│   │   ├── workout.routes.js
│   │   └── analytics.routes.js
│   ├── middleware/
│   │   ├── auth.middleware.js      # JWT verification
│   │   ├── rateLimiter.js         # express-rate-limit config
│   │   ├── validate.js            # Zod schema validation
│   │   └── errorHandler.js        # Global error handler
│   ├── controllers/
│   │   ├── auth.controller.js
│   │   ├── profile.controller.js
│   │   ├── exercise.controller.js
│   │   ├── workout.controller.js
│   │   └── analytics.controller.js
│   ├── services/
│   │   ├── auth.service.js        # Business logic: register, login
│   │   ├── profile.service.js
│   │   ├── exercise.service.js    # Catalogue queries
│   │   ├── workout.service.js     # Session CRUD
│   │   └── analytics.service.js  # Aggregation queries
│   └── utils/
│       ├── jwt.utils.js           # sign / verify helpers
│       ├── hash.utils.js          # bcrypt helpers
│       └── response.utils.js      # Standardised response shapes
│
└── prisma/
    ├── schema.prisma
    ├── seed.js
    └── migrations/
```

### Request Lifecycle

```mermaid
flowchart TD
    REQ["Incoming HTTP Request"] --> HELMET["Helmet\n(Security Headers)"]
    HELMET --> RATELIMIT["Rate Limiter"]
    RATELIMIT --> CORS["CORS Middleware"]
    CORS --> ROUTER["Express Router"]
    ROUTER --> AUTH_MW["Auth Middleware\n(JWT Verify)"]
    AUTH_MW --> VALIDATE["Zod Validation"]
    VALIDATE --> CONTROLLER["Controller\n(HTTP layer)"]
    CONTROLLER --> SERVICE["Service\n(Business logic)"]
    SERVICE --> PRISMA["Prisma\n(DB query)"]
    PRISMA --> SERVICE
    SERVICE --> CONTROLLER
    CONTROLLER --> RESP["JSON Response"]
    VALIDATE -->|"400 error"| ERR["Error Handler"]
    AUTH_MW -->|"401 error"| ERR
    SERVICE -->|"thrown error"| ERR
    ERR --> RESP
```

---

## Database Architecture

See [04 Database Design](./04_Database_Design.md) for full schema details.

```mermaid
flowchart LR
    U["users"] --> UP["user_profiles"]
    U --> WS["workout_sessions"]
    WS --> SM["session_metrics"]
    WS --> SF["session_feedback"]
    E["exercises"] --> SM
    E --> SF
```

---

## AI Processing Pipeline

The on-device AI pipeline runs entirely within the Android process, isolated from the backend.

```mermaid
flowchart TD
    CAM["📷 CameraX\nImageAnalysis"] -->|"YUV_420_888\nImageProxy"| CONV["Frame Converter\n(to Bitmap)"]
    CONV -->|"Bitmap"| MPL["MediaPipe\nPoseLandmarker\n.detect()"]
    MPL -->|"PoseLandmarkerResult\n33 × (x,y,z,visibility)"| FILT["Landmark Filter\n(visibility > 0.5)"]
    FILT -->|"validated landmarks"| NORM["Coordinate\nNormaliser"]
    NORM -->|"normalised coords"| ANGLE["Joint Angle\nCalculator\n(law of cosines)"]
    ANGLE -->|"joint angles (°)"| STATE["Exercise\nState Machine"]
    STATE -->|"phase transition"| REPC["Rep Counter\n+1"]
    STATE -->|"current phase"| FORM["Form Accuracy\nEvaluator"]
    FORM -->|"score (0-100)"| FB["Feedback\nMessage Generator"]
    ANGLE --> PAINT["CustomPainter\nSkeleton Renderer"]
    FB --> UI["Flutter Overlay UI"]
    PAINT --> UI
```

**Pipeline Performance Targets:**

| Stage | Target Latency |
|-------|---------------|
| CameraX frame delivery | ≤ 33 ms (30 FPS) |
| MediaPipe inference | ≤ 20 ms (Full model, mid-range device) |
| Landmark serialisation | ≤ 3 ms |
| Flutter Dart processing | ≤ 5 ms |
| **End-to-end** | **≤ 61 ms** |

---

## Security Architecture

```mermaid
flowchart TD
    subgraph CLIENT["Mobile Client"]
        FSS["flutter_secure_storage\n(Keystore-backed)"]
        TOKEN["JWT Access Token"]
        FSS --> TOKEN
    end

    subgraph TRANSPORT["Transport"]
        HTTPS["HTTPS / TLS\n(production)"]
    end

    subgraph SERVER["Backend"]
        HL["Helmet Headers"]
        RL["Rate Limiter\n10 req/15 min auth\n100 req/15 min API"]
        JV["JWT Verification\nHS256 + expiry check"]
        ZOD["Zod Schema\nInput Validation"]
        BCRYPT["bcrypt\nCost Factor 12"]
        PRISMA["Prisma\nParameterised Queries\n(no SQL injection)"]
    end

    TOKEN -->|"Authorization: Bearer"| HTTPS
    HTTPS --> HL
    HL --> RL
    RL --> JV
    JV --> ZOD
    ZOD --> PRISMA
    BCRYPT -.->|"used at register/login"| PRISMA
```

**Security layers summary:**

| Threat | Mitigation |
|--------|-----------|
| Brute-force login | Rate limiting (10 req/15 min) + bcrypt delay |
| Token theft | Secure storage (Android Keystore) |
| XSS / header injection | Helmet security headers |
| SQL injection | Prisma parameterised queries |
| Weak passwords | Zod validation (min 8 chars, complexity) |
| Expired tokens | JWT `exp` claim; 7-day TTL |
| MITM attacks | HTTPS/TLS (production deployment) |
| Credential brute force | bcrypt cost factor 12 (~300 ms/hash) |

---

## Deployment Architecture (Development vs Production)

| Aspect | Development | Production (Target) |
|--------|-------------|---------------------|
| Backend host | `localhost:3000` | Cloud VM / container |
| Database | Local PostgreSQL | Managed PostgreSQL (e.g., Supabase) |
| TLS | None | Nginx reverse proxy + Let's Encrypt |
| Env secrets | `.env` file | Secret manager / env vars |
| Flutter API URL | `10.0.2.2:3000` (emulator) | Production domain |
| Logging | Console | Structured log aggregator |
