# 12 · Implemented Features & Future Enhancements

## 1. Implemented (current version)

**App & backend**
- Registration, login, auto-login, logout (JWT + bcrypt, secure token storage)
- Profile management (name, age, weight, height)
- Dashboard (totals, weekly trend chart, today's sessions)
- Exercise catalogue with search and AI badge; detail page with instructions, Cloudinary demo GIF and image
- Workout configuration (5/10/15/20 or custom reps)
- Workout summary with performance score, joint-angle statistics and feedback
- History grouped by date; progress analytics (weekly bar chart, per-exercise accuracy)
- Offline queue for unsent sessions
- REST API with 18 endpoints, Swagger docs, Zod validation, Helmet, rate limiting
- Idempotent seed script; retired exercises backed up or kept for history

**AI / biomechanics**
- Native CameraX + MediaPipe BlazePose GHUM 3D (Full), 33 landmarks, world coordinates
- Joint-angle engine with reliability gating and EMA smoothing
- Generic rep state machine with hysteresis, debouncing, duration limits, inverted movements, per-leg counting and finishing-movement support
- 19 tracked bodyweight exercises with exercise-specific posture, technique and ROM rules
- Starting-posture validation (≥ 75 % for 1 s) with ghost reference skeleton
- Per-rep score (60 % technique + 40 % range of motion), correct/incorrect reps
- Single prioritised feedback message, failing joints drawn red
- Animated stick-figure demo with live angle arc
- Automated tests that check every exercise's reference poses against the counting rules

## 2. Planned

### 2.1 Coaching
- **Voice coaching** (text-to-speech): "Go lower", "Chest up", rep count read aloud.
- **Rep tempo** feedback (eccentric/concentric timing).
- **Multi-set workouts and routines**: several exercises and rest timers in one session.

### 2.2 Biomechanics
- **Left–right symmetry index** reported per session.
- **Velocity / fatigue detection**: rep speed dropping across a set.
- **Timed holds** (Plank, Wall Sit) using a hold-time tracker instead of a rep counter.
- **Personalised thresholds** calibrated from the user's own range of motion and height.
- **GPU delegate** with CPU fallback for faster inference on capable phones.

### 2.3 Platform
- **iOS** native pose layer (AVFoundation + MediaPipe iOS).
- **Admin media upload** endpoint using the existing Cloudinary/multer setup.
- **Refresh tokens** and token revocation.
- **Cloud deployment** with HTTPS and a managed database.
- **Dark theme** and localisation.

### 2.4 Integrations
- Wearables (WearOS / BLE heart-rate straps).
- Export of workout data (CSV/PDF) and sharing with a coach.
