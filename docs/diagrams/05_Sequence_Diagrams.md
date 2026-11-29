# 05 · Sequence Diagrams

## 5.1 User registration

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant RS as RegisterScreen
    participant AP as AuthProvider
    participant AR as AuthRepository
    participant API as ApiService
    participant EX as Express (/api/auth)
    participant V as validate(registerSchema)
    participant AS as auth.service
    participant DB as PostgreSQL

    U->>RS: Enter name, email, password, confirm
    RS->>AP: register(name, email, password, confirmPassword)
    AP->>AR: register(...)
    AR->>API: post('/auth/register', body)
    API->>EX: POST /api/auth/register
    EX->>EX: authLimiter (10 / 15 min)
    EX->>V: parse body
    alt invalid input
        V-->>API: 400 Validation failed + errors[]
        API-->>AP: ApiResponse(success=false)
        AP-->>RS: show error
    else valid
        V->>AS: register({name, email, password})
        AS->>DB: findUnique(email)
        alt email exists
            AS-->>API: 409 email already exists
        else new email
            AS->>AS: bcrypt.hash(password, 12)
            AS->>DB: transaction: INSERT users + INSERT user_profiles
            AS->>AS: jwt.sign({userId}, secret, 7d)
            AS-->>API: 201 {user, token}
            API->>API: saveToken(token) → secure storage
            API-->>AP: success
            AP-->>RS: navigate to Dashboard
        end
    end
```

## 5.2 Login and auto-login

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant SP as SplashScreen
    participant LS as LoginScreen
    participant AP as AuthProvider
    participant API as ApiService
    participant BE as Backend
    participant AM as authenticate()

    U->>SP: Open app
    SP->>SP: logo animation (2.5 s)
    SP->>AP: loadCurrentUser()
    AP->>API: isLoggedIn() → hasToken()
    alt token stored
        AP->>API: get('/auth/me')
        API->>BE: GET /api/auth/me (Bearer)
        BE->>AM: jwt.verify + user exists?
        alt valid
            AM-->>API: 200 user + profile
            AP->>AP: isAuthenticated = true
            SP-->>U: Dashboard
        else expired / invalid
            AM-->>API: 401 TOKEN_EXPIRED / INVALID_TOKEN
            API->>API: delete stored token (any 401)
            SP-->>U: Login screen
        end
    else no token
        SP-->>U: Login screen
    end

    U->>LS: email + password
    LS->>AP: login(email, password)
    AP->>API: post('/auth/login')
    API->>BE: POST /api/auth/login
    BE->>BE: find user, bcrypt.compare
    alt correct
        BE-->>API: 200 {user, token}
        API->>API: saveToken
        LS-->>U: Dashboard
    else wrong
        BE-->>API: 401 Invalid email or password
        LS-->>U: Error message
    end
```

## 5.3 Browse catalogue and view exercise

```mermaid
sequenceDiagram
    autonumber
    actor U as Athlete
    participant EL as ExerciseListScreen
    participant EP as ExerciseProvider
    participant ER as ExerciseRepository
    participant BE as Backend
    participant DB as PostgreSQL
    participant ED as ExerciseDetailScreen
    participant CDN as Cloudinary

    U->>EL: Open catalogue
    EL->>EP: loadExercises()
    EP->>ER: getExercises(page=1)
    ER->>BE: GET /api/exercises?page=1&limit=20
    BE->>DB: SELECT … ORDER BY is_supported DESC, name
    DB-->>BE: rows + count
    BE-->>EP: {exercises, pagination}
    EP-->>EL: notifyListeners → list
    U->>EL: type "squat"
    EL->>EP: search("squat")
    EP->>BE: GET /api/exercises?search=squat
    BE-->>EL: filtered list
    U->>ED: tap exercise
    ED->>BE: GET /api/exercises/:id
    BE-->>ED: full record (instructions, imagePath, gifPath)
    ED->>CDN: GET gif / image URL
    CDN-->>ED: media
    U->>ED: WATCH DEMO
    ED-->>U: animated stick-figure (TargetPoseDemo)
```

## 5.4 Starting the camera and pose model

```mermaid
sequenceDiagram
    autonumber
    participant WS as WorkoutScreen
    participant PDS as PoseDetectionService
    participant MC as MethodChannel pose_control
    participant PC as PoseCameraController (Kotlin)
    participant CX as CameraX
    participant MP as MediaPipe PoseLandmarker

    WS->>PDS: hasCameraPermission()
    PDS->>MC: checkCameraPermission
    MC->>PC: onMethodCall
    alt not granted
        WS->>PDS: requestCameraPermission()
        PC-->>WS: system dialog → granted / denied
    end
    WS->>PDS: start(PoseDetectorConfig(lensFacing: front))
    PDS->>MC: startPoseDetection {lensFacing, confidences}
    MC->>PC: start(args)
    PC->>MP: createPoseLandmarker(full model, LIVE_STREAM, CPU) [background thread]
    PC->>CX: bindCamera(Preview + ImageAnalysis 4:3, KEEP_ONLY_LATEST)
    CX-->>WS: preview visible in platform view
    PC-->>PDS: {mirrored, lensFacing}
    PDS-->>WS: CameraStartInfo
    WS->>PDS: listen events (EventChannel pose_landmarks)
```

## 5.5 Live frame processing (one frame)

```mermaid
sequenceDiagram
    autonumber
    participant CX as CameraX ImageAnalysis
    participant PC as PoseCameraController
    participant MP as PoseLandmarker
    participant EC as EventChannel
    participant PDS as PoseDetectionService
    participant WS as WorkoutScreen
    participant AN as ExerciseAnalyzer
    participant RU as ExerciseRules
    participant FSM as RepStateMachine
    participant SK as SkeletonPainter

    CX->>PC: analyzeFrame(ImageProxy)
    alt paused or inference in flight
        PC->>PC: drop frame
    else
        PC->>PC: toBitmap, rotate upright
        PC->>MP: detectAsync(MPImage, ts)
        MP-->>PC: onPoseResult(33 image + 33 world landmarks)
        PC->>EC: emit {type: pose, norm[], world[], inferenceMs}
        EC->>PDS: event
        PDS->>WS: PoseDetected(PoseFrame)
        WS->>SK: update ValueNotifier → repaint skeleton
        WS->>AN: onFrame(frame)
        AN->>RU: visibilityIssue(frame)
        alt body not visible
            AN-->>WS: snapshot (framing hint, FSM untouched)
        else visible
            AN->>RU: measure(frame) → angles
            AN->>AN: EMA smooth
            alt stage = validating
                AN->>RU: startPosture(frame, angles)
                AN-->>WS: postureScore, holdProgress, checks (ghost pose)
            else stage = tracking
                AN->>RU: repSignals(angles)
                AN->>FSM: update(angle, ts)
                FSM-->>AN: RepEvent? (completed / insufficientDepth / tooFast …)
                AN->>RU: technique(frame, angles, phase)
                AN->>AN: score rep, pick feedback, flag joints
                AN-->>WS: AnalysisSnapshot (reps, form %, feedback)
            end
        end
        WS-->>WS: update HUD, if reps = target → finish
    end
```

## 5.6 Finishing and saving a session (online and offline)

```mermaid
sequenceDiagram
    autonumber
    actor U as Athlete
    participant WS as WorkoutScreen
    participant AN as ExerciseAnalyzer
    participant WP as WorkoutProvider
    participant WR as WorkoutRepository
    participant SPF as SharedPreferences
    participant BE as Backend
    participant ZV as validate(workoutSessionSchema)
    participant WSV as workout.service
    participant DB as PostgreSQL
    participant SUM as WorkoutSummaryScreen

    alt target reached
        WS->>WS: stage = complete
    else user taps End
        U->>WS: End workout → confirm
    end
    WS->>AN: buildSummary()
    AN-->>WS: WorkoutAnalysisSummary
    WS->>WP: finalizeSession(summary, status)
    WS->>SUM: navigate
    SUM->>WP: endSession() (memoised, runs once)
    WP->>WR: createWorkout(data + toMetrics() + toFeedback())
    WR->>BE: POST /api/workouts
    alt server reachable
        BE->>ZV: validate body
        ZV->>WSV: createWorkoutSession(userId, data)
        WSV->>DB: check exercise exists
        WSV->>DB: INSERT session + nested metrics + feedback
        DB-->>WSV: session
        WSV-->>SUM: 201 Created → saveState = saved
        SUM-->>U: "Session saved to your history"
    else network error
        WP->>WR: savePendingWorkout(data)
        WR->>SPF: append to pending_workouts
        WP->>WP: saveState = pendingSync
        SUM-->>U: "Saved on this device — will sync when the server is reachable"
    end

    Note over WP,SPF: Next startSession() (start of the next workout)
    WP->>WR: syncPendingWorkouts()
    WR->>SPF: read pending list
    loop each pending session
        WR->>BE: POST /api/workouts
    end
    WR->>SPF: remove uploaded items
```

## 5.7 Dashboard and progress analytics

```mermaid
sequenceDiagram
    autonumber
    participant DS as DashboardScreen
    participant DP as DashboardProvider
    participant AR as AnalyticsRepository
    participant BE as Backend
    participant AS as analytics.service
    participant DB as PostgreSQL

    DS->>DP: loadDashboard()
    par
        DP->>AR: getOverview()
        AR->>BE: GET /api/analytics/overview
        BE->>AS: getOverview(userId)
        AS->>DB: completed sessions → totals
    and
        DP->>AR: getWeekly()
        AR->>BE: GET /api/analytics/weekly
        BE->>AS: getWeeklyAnalytics(userId)
        AS->>DB: sessions since 6 days ago → 7 day buckets
    and
        DP->>AR: getTodaySessions()
        AR->>BE: GET /api/analytics/today
        BE->>AS: getTodayAnalytics(userId)
    end
    AS-->>DP: results
    DP-->>DS: notifyListeners → stat cards + line chart
```
