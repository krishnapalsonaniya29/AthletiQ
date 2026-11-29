# 03 · Component & Deployment Diagrams

## 3.1 System component diagram

```mermaid
flowchart LR
    subgraph PHONE["«device» Android phone"]
        direction TB
        subgraph FLUTTER["«component» Flutter App"]
            UI["«component»<br/>UI Screens"]
            STATE["«component»<br/>State (Providers)"]
            DATA["«component»<br/>Data Layer<br/>(Repositories, ApiService)"]
            BIO["«component»<br/>Biomechanics Engine"]
            VIS["«component»<br/>Visual Guidance<br/>(Skeleton, Ghost, Demo)"]
            BRIDGE["«component»<br/>PoseDetectionService"]
            LOCAL[("«store»<br/>Secure Storage +<br/>SharedPreferences")]
        end
        subgraph NATIVE["«component» Native Pose Layer (Kotlin)"]
            CTRL["PoseCameraController"]
            CAMX["CameraX"]
            MPIPE["MediaPipe<br/>Pose Landmarker"]
            MODEL[("pose_landmarker_full.task")]
        end
    end

    subgraph SERVER["«node» Application server"]
        API["«component»<br/>Express REST API"]
        PRISMA["«component»<br/>Prisma ORM"]
    end

    DB[("«database»<br/>PostgreSQL")]
    CDN[("«external»<br/>Cloudinary CDN")]

    UI --> STATE --> DATA
    UI --> VIS
    UI --> BRIDGE
    BRIDGE --> BIO
    BIO --> STATE
    DATA --> LOCAL

    BRIDGE <-->|"MethodChannel<br/>pose_control"| CTRL
    CTRL -->|"EventChannel<br/>pose_landmarks"| BRIDGE
    CTRL --> CAMX --> MPIPE
    MPIPE --> MODEL

    DATA <-->|"REST / JSON<br/>Bearer JWT"| API
    API --> PRISMA --> DB
    UI -->|"HTTPS image/GIF"| CDN
```

### Interfaces between components

| Provider | Interface | Consumer |
|---|---|---|
| Native Pose Layer | MethodChannel `com.athletiq/pose_control` (start, stop, pause, resume, switch, permission) | PoseDetectionService |
| Native Pose Layer | EventChannel `com.athletiq/pose_landmarks` (Float64 landmark arrays) | PoseDetectionService |
| Native Pose Layer | Platform view `athletiq_camera_preview` | Workout screen |
| PoseDetectionService | `Stream<PoseEvent>` | ExerciseAnalyzer, SkeletonPainter |
| Biomechanics Engine | `AnalysisSnapshot` per frame, `WorkoutAnalysisSummary` at end | Workout screen, WorkoutProvider |
| Express API | 18 REST endpoints under `/api` | Data layer |
| Prisma | Typed client | Services |
| Cloudinary | HTTPS URLs | Exercise detail screen |

---

## 3.2 Mobile app components (internal)

```mermaid
flowchart TB
    subgraph UI["Presentation"]
        AUTHS["Auth screens<br/>splash · login · register"]
        NAV["MainNavScreen<br/>Home · History · Progress · Profile"]
        EXS["Exercise screens<br/>list · detail"]
        WKS["Workout screens<br/>config · live · summary"]
        ANS["History · Progress · Dashboard · Profile"]
    end

    subgraph ST["State (ChangeNotifier)"]
        P1[AuthProvider]
        P2[ProfileProvider]
        P3[DashboardProvider]
        P4[ExerciseProvider]
        P5[WorkoutConfigProvider]
        P6[WorkoutProvider]
        P7[HistoryProvider]
        P8[ProgressProvider]
    end

    subgraph DL["Data"]
        R1[AuthRepository]
        R2[ExerciseRepository]
        R3[WorkoutRepository]
        R4[AnalyticsRepository]
        API[ApiService]
    end

    subgraph AI["AI / Biomechanics"]
        PDS[PoseDetectionService]
        ANA[ExerciseAnalyzer]
        RUL["ExerciseRules ×19"]
        FSM[RepStateMachine]
        ENG[BiomechanicsEngine]
        CFG[ExerciseConfig]
        TP["TargetPose / ExercisePoses"]
    end

    subgraph VG["Visual guidance"]
        SK[SkeletonPainter]
        GH[GhostPosePainter]
        DM[TargetPoseDemo]
    end

    AUTHS --> P1
    NAV --> P3
    EXS --> P4
    WKS --> P5 & P6
    ANS --> P2 & P3 & P7 & P8

    P1 --> R1
    P2 --> API
    P3 --> R4
    P4 --> R2
    P6 --> R3
    P7 --> R3
    P8 --> R4
    R1 & R2 & R3 & R4 --> API

    WKS --> PDS
    WKS --> ANA
    ANA --> RUL & FSM & ENG & CFG
    RUL --> TP
    WKS --> SK & GH & DM
    EXS --> DM
    GH --> TP
    DM --> TP
```

---

## 3.3 Backend components (internal)

```mermaid
flowchart LR
    CLIENT([Mobile client])

    subgraph EXPRESS["Express application"]
        direction TB
        SEC["Security<br/>Helmet · CORS · Rate limiter"]
        DOCS["Swagger UI<br/>/api-docs"]
        HEALTH["/health"]
        subgraph ROUTERS["Routers"]
            RA["/api/auth"]
            RP["/api/profile"]
            RE["/api/exercises"]
            RW["/api/workouts"]
            RN["/api/analytics"]
        end
        MW["Middleware<br/>authenticate · validate(Zod)"]
        subgraph CTRL["Controllers"]
            CA[auth] 
            CP[profile]
            CE[exercise]
            CW[workout]
            CN[analytics]
        end
        subgraph SVC["Services"]
            SA[auth]
            SP[profile]
            SE[exercise]
            SW[workout]
            SN[analytics]
        end
        ERR["errorHandler · notFound"]
    end

    PRISMA["Prisma Client"]
    DB[("PostgreSQL")]
    SEED["prisma/seed.js"]
    CLD["Cloudinary config<br/>(future uploads)"]

    CLIENT --> SEC --> ROUTERS
    SEC --> DOCS
    SEC --> HEALTH
    ROUTERS --> MW --> CTRL --> SVC --> PRISMA --> DB
    CTRL -.->|errors| ERR
    SEED --> PRISMA
    EXPRESS -.- CLD
```

---

## 3.4 Deployment diagram

```mermaid
flowchart LR
    subgraph DEV["«device» Android phone (API 24+)"]
        APK["«artifact» athletiq.apk<br/>Flutter engine + Dart AOT<br/>Kotlin native layer<br/>pose_landmarker_full.task"]
        CAMHW["«hardware» Front/back camera"]
        KS["«execution env» Android Keystore"]
    end

    subgraph PC["«node» Server (dev: laptop on LAN)"]
        NODE["«execution env» Node.js 20+"]
        APP["«artifact» athletiq-backend<br/>server.js"]
        PG[("«execution env» PostgreSQL 14+<br/>athleteiq_db")]
    end

    subgraph CLOUD["«node» Cloudinary"]
        MEDIA[("Exercise images / GIFs")]
    end

    CAMHW --> APK
    APK --> KS
    APK <-->|"HTTP :3000 (dev) / HTTPS (prod)<br/>JSON + JWT"| APP
    NODE --- APP
    APP <-->|"TCP :5432"| PG
    APK -->|HTTPS| MEDIA
```
