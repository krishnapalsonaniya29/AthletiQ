# 08 · Flowcharts

## 8.1 Overall system flow

```mermaid
flowchart TD
    S([Start app]) --> SP[Splash screen]
    SP --> T{Valid token?}
    T -->|No| L[Login / Register]
    L --> D
    T -->|Yes| D[Dashboard]
    D --> NAV{User choice}
    NAV -->|Exercises| C[Catalogue] --> DT[Exercise detail] --> CF[Set target reps] --> W[Live AI workout]
    W --> SU[Summary + save session]
    SU --> D
    NAV -->|History| H[History list]
    NAV -->|Progress| PR[Charts & per-exercise stats]
    NAV -->|Profile| PF[View / edit profile]
    PF --> LO{Logout?}
    LO -->|Yes| L
    LO -->|No| D
    H --> D
    PR --> D
```

## 8.2 AI pipeline (camera to feedback)

```mermaid
flowchart TD
    A([Camera frame]) --> B[CameraX ImageAnalysis 4:3 RGBA]
    B --> C{Inference busy or paused?}
    C -->|Yes| Z([Drop frame])
    C -->|No| D[Bitmap → rotate upright]
    D --> E[MediaPipe detectAsync]
    E --> F{Pose found?}
    F -->|No| G[Emit noPose] --> Y([UI: waiting for person])
    F -->|Yes| H[Emit 33 image + 33 world landmarks]
    H --> I[PoseFrame in Dart]
    I --> J[Draw skeleton]
    I --> K[ExerciseAnalyzer.onFrame]
    K --> L([AnalysisSnapshot → HUD])
```

## 8.3 JWT authentication middleware

```mermaid
flowchart TD
    S([Request to protected route]) --> A{Authorization header<br/>starts with 'Bearer '?}
    A -->|No| R1[401 Authentication required]
    A -->|Yes| B[jwt.verify token, JWT_SECRET]
    B --> C{Valid?}
    C -->|Expired| R2[401 TOKEN_EXPIRED]
    C -->|Invalid| R3[401 INVALID_TOKEN]
    C -->|Yes| D[Find user by decoded.userId]
    D --> E{User exists?}
    E -->|No| R4[401 USER_NOT_FOUND]
    E -->|Yes| F[req.user = id, email, name]
    F --> G([next → validation / controller])
```

## 8.4 Request validation and error handling

```mermaid
flowchart TD
    S([Request body]) --> V[Zod schema.parse]
    V --> OK{Parsed?}
    OK -->|No| E400[400 Validation failed<br/>errors: field + message]
    OK -->|Yes| C[Controller → Service]
    C --> X{Error thrown?}
    X -->|No| R[200 / 201 success + data]
    X -->|Yes| H[errorHandler]
    H --> P2002{Prisma P2002?}
    P2002 -->|Yes| R409[409 duplicate]
    P2002 -->|No| P2025{Prisma P2025?}
    P2025 -->|Yes| R404[404 not found]
    P2025 -->|No| SC{err.statusCode set?}
    SC -->|Yes| RS[That status + message<br/>e.g. 403 not owner]
    SC -->|No| R500[500, generic message in production]
```

## 8.5 Starting-posture validation

```mermaid
flowchart TD
    S([Reliable frame, stage = validating]) --> A[Run exercise start-pose checks]
    A --> B[score = weighted mean of check scores<br/>NULL checks excluded]
    B --> C{score ≥ 75 %?}
    C -->|No| D[holdStart = none<br/>show failing checks red, ghost pose] --> E([Next frame])
    C -->|Yes| F{holdStart set?}
    F -->|No| G[holdStart = now] --> E
    F -->|Yes| H{now − holdStart ≥ 1000 ms?}
    H -->|No| I[holdProgress = elapsed / 1000] --> E
    H -->|Yes| J[Stage = tracking<br/>record posture_validation_s] --> K([Start counting])
```

## 8.6 Repetition scoring

```mermaid
flowchart TD
    S([FSM emits COMPLETED]) --> A[technique = mean of weighted<br/>technique scores during the rep]
    A --> B[ROM = ramp deepest angle, romFull → 100, romNone → 0]
    B --> C[repScore = 0.6 × technique + 0.4 × ROM]
    C --> D{Exercise has finishing<br/>requirement?}
    D -->|Yes| E{Finish met within 1.5 s?<br/>e.g. arms ≥ 140° overhead}
    E -->|No| F[repScore − 30<br/>message: reach overhead] --> G
    E -->|Yes| G
    D -->|No| G{repScore ≥ 70?}
    G -->|Yes| H[correct = true]
    G -->|No| I[correct = false<br/>add failing checks to issues]
    H --> J[Store RepRecord, update angle stats]
    I --> J
    J --> K([Session accuracy = mean repScore])
```

## 8.7 Feedback priority

```mermaid
flowchart TD
    S([Choose message for this frame]) --> A{Tracking problem?<br/>no person / not visible / wrong view}
    A -->|Yes| M1[Show tracking message]
    A -->|No| B{Rep event in last ~1.2–1.8 s?}
    B -->|Yes| M2[Show event message<br/>'Rep completed!' / 'Improve squat depth']
    B -->|No| C{Any technique check failing?}
    C -->|Yes| M3[Show worst check by weight × deficit<br/>draw its joints red]
    C -->|No| M4[Show phase hint<br/>'Lower your hips']
```

## 8.8 Seed script (`prisma/seed.js`)

```mermaid
flowchart TD
    S([npm run prisma:seed]) --> A[For each of 19 exercises]
    A --> B{datasetId exists?}
    B -->|No| C[CREATE exercise]
    B -->|Yes| D[UPDATE all fields incl.<br/>imagePath, gifPath]
    C --> N{More?}
    D --> N
    N -->|Yes| A
    N -->|No| R[Find retired exercises<br/>bicep-curl, shoulder-press, deadlift,<br/>tricep-dip, plank]
    R --> F{Referenced by sessions?}
    F -->|No| G[Write JSON backup → DELETE]
    F -->|Yes| H[Keep, set isSupported = false]
    G --> E([Done: 19 AI-tracked exercises])
    H --> E
```
