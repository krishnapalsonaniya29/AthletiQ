# 02 · Class Diagrams

Class, field and method names are taken from the code. Private helpers are left out.

---

## 2.1 Data models (`frontend/lib/data/models/models.dart`)

```mermaid
classDiagram
    class UserModel {
        +String id
        +String name
        +String email
        +DateTime createdAt
        +UserProfile profile
        +fromJson(json) UserModel
        +toJson() Map
    }
    class UserProfile {
        +int age
        +double weight
        +double height
        +fromJson(json) UserProfile
        +toJson() Map
    }
    class ExerciseModel {
        +String id
        +String datasetId
        +String name
        +String category
        +String bodyPart
        +List~String~ targetMuscles
        +String equipment
        +List~String~ instructions
        +String description
        +String imagePath
        +String gifPath
        +bool isSupported
        +String difficulty
        +fromJson(json) ExerciseModel
        +toJson() Map
    }
    class WorkoutSession {
        +String id
        +String exerciseId
        +int targetReps
        +int completedReps
        +int correctReps
        +int incorrectReps
        +double averageFormAccuracy
        +int durationSeconds
        +DateTime startedAt
        +DateTime completedAt
        +String sessionStatus
        +String exerciseName
        +List~SessionMetric~ metrics
        +List~SessionFeedback~ feedback
        +fromJson(json) WorkoutSession
        +toJson() Map
    }
    class SessionMetric {
        +String metricName
        +double metricValue
    }
    class SessionFeedback {
        +String feedbackType
        +String feedbackMessage
    }

    UserModel "1" o-- "0..1" UserProfile
    WorkoutSession "1" *-- "0..*" SessionMetric
    WorkoutSession "1" *-- "0..*" SessionFeedback
    WorkoutSession "0..*" --> "1" ExerciseModel : exerciseId
```

---

## 2.2 Biomechanics engine (`frontend/lib/features/biomechanics/`)

```mermaid
classDiagram
    direction TB

    class ExerciseAnalyzer {
        +ExerciseType type
        +int targetReps
        +ExerciseConfig config
        +ExerciseRules rules
        -EmaSmoother _smoother
        -Map~String,RepStateMachine~ _fsms
        -List~RepRecord~ _reps
        -Map~String,AngleStat~ _angleStats
        +int correctReps
        +onFrame(PoseFrame f) AnalysisSnapshot
        +onNoPose(int ts) AnalysisSnapshot
        +requireRevalidation() void
        +buildSummary() WorkoutAnalysisSummary
    }

    class ExerciseRules {
        <<abstract>>
        +ExerciseType type
        +List~String~ phaseLabels
        +String startInstruction
        +String setupTip
        +String signalLabel
        +FinishRequirement finishRequirement
        +ExercisePoses poses
        +visibilityIssue(PoseFrame f)* String
        +measure(PoseFrame f)* Map
        +repSignals(Map a)* Map
        +startPosture(PoseFrame f, Map a)* PostureAssessment
        +technique(PoseFrame f, Map a, RepPhase p)* List~Check~
        +phaseHint(RepPhase p)* String
        +eventMessage(RepEventType e)* String
    }

    class SquatRules
    class PushupRules
    class LungeRules
    class OtherRules["... 16 more rule classes"]

    class RepStateMachine {
        +RepAngleThresholds thresholds
        +int confirmFrames
        +int minRepDurationMs
        +int maxRepDurationMs
        +RepPhase phase
        +update(double angle, int ts) RepEvent
        +reset() void
    }

    class RepEvent {
        +RepEventType type
        +double minAngle
        +double maxAngle
        +int durationMs
    }

    class BiomechanicsEngine {
        <<static utility>>
        +reliable(PoseFrame f, indices) bool
        +angle(Vec3 a, Vec3 b, Vec3 c) double
        +kneeAngle(f, left) double
        +hipAngle(f, left) double
        +elbowAngle(f, left) double
        +shoulderAngle(f, left) double
        +bodyLineAngle(f, left) double
        +torsoLean(f) double
        +lateralLean(f) double
        +upperArmElevation(f, left) double
        +ramp(value, good, bad) double
        +weightedMean(parts) double
    }

    class EmaSmoother {
        +double alpha
        +int resetAfterMs
        +smooth(String key, double sample, int ts) double
        +reset() void
    }

    class Vec3 {
        +double x
        +double y
        +double z
        +dot(Vec3 o) double
    }

    class ExerciseConfig {
        +ExerciseType type
        +RepAngleThresholds rep
        +FormWeights weights
        +double postureThreshold
        +int postureHoldMs
        +int confirmFrames
        +int minRepDurationMs
        +int maxRepDurationMs
        +double correctRepThreshold
        +double smoothingAlpha
        +forType(ExerciseType t) ExerciseConfig
    }

    class RepAngleThresholds {
        +double topEnter
        +double topExit
        +double bottomEnter
        +double bottomExit
        +double romFull
        +double romNone
        +double reversalMargin
        +bool inverted
    }

    class FormWeights {
        +double technique = 0.6
        +double rangeOfMotion = 0.4
    }

    class Check {
        +String label
        +double score
        +double weight
        +String message
        +List~int~ joints
    }

    class PostureAssessment {
        +double score
        +List~Check~ checks
    }

    class FinishRequirement {
        +String key
        +double threshold
        +String prompt
        +String missedMessage
        +isMet(Map a) bool
    }

    class AnalysisSnapshot {
        +WorkoutStage stage
        +ValidationStatus validation
        +double postureScore
        +double holdProgress
        +int reps
        +int correctReps
        +String phaseLabel
        +double formAccuracy
        +String feedback
        +FeedbackLevel feedbackLevel
        +Set~int~ flaggedJoints
        +List~CheckView~ postureChecks
        +SignalView signal
    }

    class WorkoutAnalysisSummary {
        +int completedReps
        +int correctReps
        +double averageFormAccuracy
        +double averageRepDurationS
        +int incompleteAttempts
        +double postureValidationS
        +Map~String,AngleStat~ angleStats
        +Map~String,int~ issueCounts
        +List~RepRecord~ reps
        +toMetrics() List
        +toFeedback() List
    }

    class RepRecord {
        +double score
        +bool correct
        +double depthAngle
        +int durationMs
        +Set~String~ issues
    }

    class ExerciseType {
        <<enumeration>>
        squat
        pushup
        lunge
        situp
        mountainClimber
        jumpingJack
        gluteBridge
        pikePushup
        highKnees
        legRaise
        armRaise
        lateralRaise
        sideBend
        sumoSquat
        goodMorning
        elbowCircle
        squatReach
        inclinePushup
        diamondPushup
    }

    class RepPhase {
        <<enumeration>>
        top
        descending
        bottom
        ascending
    }

    ExerciseRules <|-- SquatRules
    ExerciseRules <|-- PushupRules
    ExerciseRules <|-- LungeRules
    ExerciseRules <|-- OtherRules

    ExerciseAnalyzer --> ExerciseRules : uses
    ExerciseAnalyzer --> ExerciseConfig : uses
    ExerciseAnalyzer "1" *-- "1..2" RepStateMachine : one per leg for alternating
    ExerciseAnalyzer *-- EmaSmoother
    ExerciseAnalyzer ..> AnalysisSnapshot : creates per frame
    ExerciseAnalyzer ..> WorkoutAnalysisSummary : creates at end
    ExerciseAnalyzer ..> BiomechanicsEngine : calls
    WorkoutAnalysisSummary *-- RepRecord
    RepStateMachine --> RepAngleThresholds
    RepStateMachine ..> RepEvent : emits
    RepStateMachine --> RepPhase
    ExerciseConfig *-- RepAngleThresholds
    ExerciseConfig *-- FormWeights
    ExerciseConfig --> ExerciseType
    ExerciseRules ..> PostureAssessment : returns
    ExerciseRules ..> Check : returns
    ExerciseRules --> FinishRequirement
    PostureAssessment *-- Check
    BiomechanicsEngine ..> Vec3
```

> `toMetrics()` / `toFeedback()` produce the `metrics` and `feedback` arrays posted to `/api/workouts`.

---

## 2.3 Pose detection & visual guidance (`frontend/lib/features/pose_detection/`, `target_pose.dart`)

```mermaid
classDiagram
    class PoseDetectionService {
        -MethodChannel _methodChannel
        -EventChannel _eventChannel
        +Stream~PoseEvent~ events
        +hasCameraPermission() Future~bool~
        +requestCameraPermission() Future~bool~
        +start(PoseDetectorConfig c) Future~CameraStartInfo~
        +pause() Future
        +resume() Future
        +switchCamera() Future~bool~
        +stop() Future
    }

    class PoseDetectorConfig {
        +String lensFacing = front
        +double minDetectionConfidence = 0.5
        +double minPresenceConfidence = 0.5
        +double minTrackingConfidence = 0.5
    }

    class CameraStartInfo {
        +bool mirrored
        +String lensFacing
    }

    class PoseEvent {
        <<sealed>>
    }
    class PoseDetected {
        +PoseFrame frame
    }
    class NoPoseDetected {
        +int timestampMs
    }
    class PoseError {
        +String message
    }

    class PoseFrame {
        +List~PoseLandmark~ landmarks
        +Size imageSize
        +bool mirrored
        +int timestampMs
        +int inferenceMs
        +bool hasWorld
    }

    class PoseLandmark {
        +int index
        +double x
        +double y
        +double z
        +double visibility
        +double presence
        +double wx
        +double wy
        +double wz
    }

    class SkeletonOverlayData {
        +PoseFrame frame
        +Set~int~ flaggedJoints
        +bool showGhost
    }
    class SkeletonPainter {
        +ValueListenable~SkeletonOverlayData~ data
        +paint(Canvas c, Size s) void
    }
    class GhostPosePainter {
        +TargetPose pose
        +ValueListenable~SkeletonOverlayData~ data
        +paint(Canvas c, Size s) void
    }
    class TargetPoseDemo {
        <<StatefulWidget>>
        +ExercisePoses poses
        +String startLabel
        +String peakLabel
        +String angleLabel
        +bool compact
        +VoidCallback onTap
    }
    class ExercisePoses {
        +TargetPose ghost
        +TargetPose demoStart
        +TargetPose demoPeak
        +List~int~ angleJoints
    }
    class TargetPose {
        +PoseView view
        +double torso
        +bool supine
        +LimbPose leftArm
        +LimbPose rightArm
        +LimbPose leftLeg
        +LimbPose rightLeg
        +lerp(TargetPose o, double t) TargetPose
        +joints() Map~int,Offset~
    }
    class LimbPose {
        +double upper
        +double lower
        +lerp(LimbPose o, double t) LimbPose
    }

    PoseEvent <|-- PoseDetected
    PoseEvent <|-- NoPoseDetected
    PoseEvent <|-- PoseError
    PoseDetectionService ..> PoseEvent : emits
    PoseDetectionService ..> CameraStartInfo : returns
    PoseDetectionService --> PoseDetectorConfig
    PoseDetected *-- PoseFrame
    PoseFrame "1" *-- "33" PoseLandmark
    SkeletonPainter --> SkeletonOverlayData
    GhostPosePainter --> SkeletonOverlayData
    SkeletonOverlayData --> PoseFrame
    GhostPosePainter --> TargetPose
    TargetPoseDemo --> ExercisePoses
    ExercisePoses *-- "3" TargetPose
    TargetPose *-- "4" LimbPose
```

---

## 2.4 App layer: providers, repositories, services

```mermaid
classDiagram
    direction LR

    class ChangeNotifier {
        <<Flutter>>
        +notifyListeners()
    }

    class AuthProvider {
        +UserModel user
        +bool isLoading
        +String errorMessage
        +bool isAuthenticated
        +register(name, email, password, confirmPassword) Future~bool~
        +login(email, password) Future~bool~
        +loadCurrentUser() Future
        +logout() Future
        +clearError() void
    }
    class ProfileProvider {
        +Map profile
        +bool isLoading
        +loadProfile() Future
        +updateProfile(name, age, weight, height) Future~bool~
    }
    class DashboardProvider {
        +Map overview
        +List weekly
        +List todaySessions
        +loadDashboard() Future
        +refresh() Future
    }
    class ExerciseProvider {
        +List exercises
        +loadExercises() Future
        +loadMore() Future
        +search(String query) Future
        +filterByCategory(String category) Future
        +loadCategories() Future
        +selectExercise(String id) Future
    }
    class WorkoutConfigProvider {
        +Map selectedExercise
        +int targetReps
        +setExercise(Map exercise) void
        +setTargetReps(int reps) void
    }
    class WorkoutProvider {
        +Map currentExercise
        +int targetReps
        +int completedReps
        +int correctReps
        +double formAccuracy
        +String sessionStatus
        +WorkoutAnalysisSummary summary
        +WorkoutSaveState saveState
        +startSession(exercise, targetReps) void
        +finalizeSession(summary, status) void
        +endSession() Future~Map~
    }
    class HistoryProvider {
        +List sessions
        +loadHistory() Future
        +loadMore() Future
    }
    class ProgressProvider {
        +Map overview
        +List weekly
        +List exerciseStats
        +loadProgress() Future
    }

    class AuthRepository {
        +register(name, email, password, confirm) Future~Map~
        +login(email, password) Future~Map~
        +getCurrentUser() Future~Map~
        +logout() Future
        +isLoggedIn() Future~bool~
    }
    class ExerciseRepository {
        +getExercises(page, search, ...) Future~Map~
        +getExerciseById(id) Future~Map~
        +getCategories() Future~List~
        +getSupportedExercises() Future~List~
    }
    class WorkoutRepository {
        +createWorkout(data) Future~Map~
        +getWorkouts(page, limit) Future~Map~
        +getWorkoutById(id) Future~Map~
        +savePendingWorkout(data) Future
        +syncPendingWorkouts() Future
    }
    class AnalyticsRepository {
        +getOverview() Future~Map~
        +getWeekly() Future~List~
        +getExerciseAnalytics() Future~List~
        +getTodaySessions() Future~List~
    }
    class ApiService {
        +String baseUrl
        +get(endpoint) Future~ApiResponse~
        +post(endpoint, body) Future~ApiResponse~
        +put(endpoint, body) Future~ApiResponse~
        +delete(endpoint) Future~ApiResponse~
        +saveToken(token) Future
        +clearToken() Future
        +hasToken() Future~bool~
    }
    class ApiResponse {
        +bool success
        +dynamic data
        +String message
        +int statusCode
    }

    ChangeNotifier <|-- AuthProvider
    ChangeNotifier <|-- ProfileProvider
    ChangeNotifier <|-- DashboardProvider
    ChangeNotifier <|-- ExerciseProvider
    ChangeNotifier <|-- WorkoutConfigProvider
    ChangeNotifier <|-- WorkoutProvider
    ChangeNotifier <|-- HistoryProvider
    ChangeNotifier <|-- ProgressProvider

    AuthProvider --> AuthRepository
    ProfileProvider --> ApiService
    DashboardProvider --> AnalyticsRepository
    ExerciseProvider --> ExerciseRepository
    WorkoutProvider --> WorkoutRepository
    HistoryProvider --> WorkoutRepository
    ProgressProvider --> AnalyticsRepository

    AuthRepository --> ApiService
    ExerciseRepository --> ApiService
    WorkoutRepository --> ApiService
    AnalyticsRepository --> ApiService
    ApiService ..> ApiResponse : returns
```

> Parameter types are omitted for readability; see `frontend/lib/features/providers.dart`.

---

## 2.5 Backend modules (Node.js, `backend/src/`)

JavaScript modules shown as classes (each file exports functions).

```mermaid
classDiagram
    direction TB

    class App {
        <<app.js>>
        +helmet()
        +cors()
        +globalLimiter
        +swagger /api-docs
        +GET /health
        +mount routers
    }

    class AuthRoutes {<<auth.routes.js>>}
    class ProfileRoutes {<<profile.routes.js>>}
    class ExerciseRoutes {<<exercise.routes.js>>}
    class WorkoutRoutes {<<workout.routes.js>>}
    class AnalyticsRoutes {<<analytics.routes.js>>}

    class AuthMiddleware {
        <<auth.middleware.js>>
        +authenticate(req, res, next)
    }
    class Validators {
        <<schemas.js>>
        +registerSchema
        +loginSchema
        +profileUpdateSchema
        +workoutSessionSchema
        +validate(schema)
    }
    class ErrorMiddleware {
        <<error.middleware.js>>
        +errorHandler(err, req, res, next)
        +notFound(req, res, next)
    }

    class AuthController {
        +register()
        +login()
        +getMe()
        +logout()
    }
    class ProfileController {
        +getProfile()
        +updateProfile()
    }
    class ExerciseController {
        +getExercises()
        +getExerciseById()
        +getCategories()
        +getSupportedExercises()
    }
    class WorkoutController {
        +createWorkout()
        +getWorkouts()
        +getWorkoutById()
        +updateWorkout()
    }
    class AnalyticsController {
        +getOverview()
        +getWeekly()
        +getExercises()
        +getToday()
    }

    class AuthService {
        +register(name, email, password)
        +login(email, password)
        +getMe(userId)
        +generateToken(userId)
    }
    class ProfileService {
        +getProfile(userId)
        +updateProfile(userId, data)
    }
    class ExerciseService {
        +getExercises(filters)
        +getExerciseById(id)
        +getCategories()
        +getSupportedExercises()
    }
    class WorkoutService {
        +createWorkoutSession(userId, data)
        +getUserWorkouts(userId, page)
        +getWorkoutById(userId, id)
        +updateWorkoutSession(userId, id, data)
    }
    class AnalyticsService {
        +getOverview(userId)
        +getWeeklyAnalytics(userId)
        +getExerciseAnalytics(userId)
        +getTodayAnalytics(userId)
    }
    class PrismaClient {
        <<database.js singleton>>
        +user
        +userProfile
        +exercise
        +workoutSession
        +sessionMetric
        +sessionFeedback
        +$transaction()
    }

    App --> AuthRoutes
    App --> ProfileRoutes
    App --> ExerciseRoutes
    App --> WorkoutRoutes
    App --> AnalyticsRoutes
    App --> ErrorMiddleware

    AuthRoutes --> Validators
    ProfileRoutes --> Validators
    WorkoutRoutes --> Validators
    AuthRoutes --> AuthMiddleware
    ProfileRoutes --> AuthMiddleware
    ExerciseRoutes --> AuthMiddleware
    WorkoutRoutes --> AuthMiddleware
    AnalyticsRoutes --> AuthMiddleware

    AuthRoutes --> AuthController
    ProfileRoutes --> ProfileController
    ExerciseRoutes --> ExerciseController
    WorkoutRoutes --> WorkoutController
    AnalyticsRoutes --> AnalyticsController

    AuthController --> AuthService
    ProfileController --> ProfileService
    ExerciseController --> ExerciseService
    WorkoutController --> WorkoutService
    AnalyticsController --> AnalyticsService

    AuthService --> PrismaClient
    ProfileService --> PrismaClient
    ExerciseService --> PrismaClient
    WorkoutService --> PrismaClient
    AnalyticsService --> PrismaClient
    AuthMiddleware --> PrismaClient
```

---

## 2.6 Native Android layer (Kotlin)

```mermaid
classDiagram
    class MainActivity {
        <<FlutterActivity>>
        -PoseCameraController controller
        +configureFlutterEngine(engine)
        +cleanUpFlutterEngine(engine)
        +onRequestPermissionsResult()
    }
    class PoseCameraController {
        <<MethodCallHandler, StreamHandler>>
        -MethodChannel methodChannel
        -EventChannel eventChannel
        -PoseLandmarker landmarker
        +attachPreview(PreviewView v)
        +detachPreview()
        +onMethodCall(call, result)
        +onListen(args, sink)
        +onCancel(args)
        +onRequestPermissionsResult()
        -hasCameraPermission()
        -requestCameraPermission()
        -start(args)
        -createPoseLandmarker()
        -bindCamera()
        -analyzeFrame(ImageProxy image)
        -onPoseResult(result, input)
        -onPoseError(error)
        -emit(event)
        +stop()
        +dispose()
    }
    class CameraPreviewFactory {
        <<PlatformViewFactory>>
        +create(context, id, args) PlatformView
        +getView() View
        +dispose()
    }
    class PreviewView {
        <<CameraX>>
    }
    class PoseLandmarker {
        <<MediaPipe Tasks>>
        +detectAsync(MPImage, timestamp)
    }

    MainActivity *-- PoseCameraController
    MainActivity ..> CameraPreviewFactory : registers athletiq_camera_preview
    CameraPreviewFactory ..> PreviewView : creates
    PoseCameraController --> PoseLandmarker
    PoseCameraController --> PreviewView : binds Preview use case
```

Channels: MethodChannel `com.athletiq/pose_control` (`checkCameraPermission`, `requestCameraPermission`, `startPoseDetection`, `pauseAnalysis`, `resumeAnalysis`, `switchCamera`, `stopPoseDetection`), EventChannel `com.athletiq/pose_landmarks`.
