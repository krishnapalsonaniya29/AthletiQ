# 02 · Technology Stack

This document lists the technologies AthletIQ actually uses and why each was chosen.

---

## Overview

```
[ Flutter app (Dart) ]  ←HTTP/JSON + JWT→  [ Node.js / Express API ]  ←Prisma→  [ PostgreSQL ]
        ↕ MethodChannel / EventChannel
[ Kotlin: CameraX + MediaPipe Pose Landmarker ]
```

| Layer | Technology | Version (as used) |
|---|---|---|
| Mobile UI | Flutter / Dart | Flutter 3.50 (stable), Dart SDK ^3.14 |
| State management | `provider` (ChangeNotifier) | ^6.1.1 |
| HTTP client | `http` | ^1.1.0 |
| Token storage | `flutter_secure_storage` | ^9.0.0 |
| Local queue | `shared_preferences` | ^2.2.2 |
| Charts | `fl_chart` | ^0.66.1 |
| Camera | AndroidX CameraX | 1.7.0 |
| Pose model | MediaPipe Tasks Vision, `pose_landmarker_full.task` | 0.10.35 |
| Native language | Kotlin | (Android Gradle, Kotlin DSL) |
| Backend runtime | Node.js | developed on v24; v20 LTS or newer |
| Web framework | Express | ^4.18 |
| ORM | Prisma | 5.x |
| Database | PostgreSQL | 14+ |
| Validation | Zod | ^3.22 |
| Auth | jsonwebtoken + bcryptjs | ^9 / ^2.4 |
| Security | Helmet, express-rate-limit, CORS | ^7 / ^7 / ^2.8 |
| API docs | swagger-jsdoc + swagger-ui-express | served at `/api-docs` |
| Media hosting | Cloudinary (exercise images and GIFs) | URLs stored in the database |
| Testing | Jest + Supertest (backend), flutter_test (app) | |

---

## Mobile Layer: Flutter & Dart

**Why Flutter?**

- One Dart codebase for the whole UI, with the option of an iOS port later.
- `CustomPainter` draws the skeleton, the ghost reference pose and the stick-figure demo directly over the camera preview at frame rate.
- Platform channels give a clean bridge to native Android code (CameraX + MediaPipe).
- Mature packages for HTTP, secure storage, preferences and charts.

**Dart** is null-safe and strongly typed. All the biomechanics maths (angles, smoothing, state machines, scoring) is plain Dart, so it is unit-tested without a device.

### Provider (state management)

Eight `ChangeNotifier` classes in `lib/features/providers.dart`: `AuthProvider`, `ProfileProvider`, `DashboardProvider`, `ExerciseProvider`, `WorkoutConfigProvider`, `WorkoutProvider`, `HistoryProvider`, `ProgressProvider`.

- No code generation, simple to reason about, enough for this app's state.
- Screens `watch` providers; providers call repositories; repositories call `ApiService`.

### `http` + `ApiService`

A thin wrapper (`lib/core/services/api_service.dart`) adds the `Authorization: Bearer <token>` header, JSON encoding/decoding and timeouts (30 s).

### `flutter_secure_storage`

Stores the JWT in Android's encrypted storage (Keystore-backed), so other apps can't read it.

### `shared_preferences`

Holds the **offline workout queue**: if `POST /api/workouts` fails, the session is saved locally and uploaded at the start of the next workout.

### `fl_chart`

- Dashboard: weekly trend line chart.
- Progress screen: weekly repetition-volume bar chart.

---

## AI / Vision Layer: MediaPipe & CameraX

### MediaPipe Pose Landmarker (BlazePose GHUM 3D)

| Attribute | Detail |
|-----------|--------|
| Model | BlazePose GHUM 3D, **Full** variant (`pose_landmarker_full.task`, float16, ~9 MB) |
| Output | 33 landmarks: normalised image `(x, y, z, visibility, presence)` + world `(x, y, z)` in metres |
| Running mode | `LIVE_STREAM` (`detectAsync`), 1 pose |
| Delegate | CPU (for maximum device compatibility) |
| Confidence thresholds | detection / presence / tracking = 0.5 (configurable) |

**Why MediaPipe?**

- Runs **on the device**: no video leaves the phone (privacy) and there is no network delay in the feedback loop.
- 33 landmarks cover every joint the analysis needs (shoulders, elbows, wrists, hips, knees, ankles, heels, feet).
- **World landmarks** in metres are not distorted by the camera aspect ratio, so joint angles are more accurate than from 2-D pixels.
- Visibility scores let the engine ignore occluded joints instead of guessing.
- Free and open source (Apache 2.0).

| Variant | Speed | Accuracy | Chosen? |
|---|---|---|---|
| Lite | fastest | lower | |
| **Full** | balanced | high | ✅ |
| Heavy | slowest | highest | |

### CameraX

- Jetpack library that hides OEM camera differences and binds to the activity lifecycle.
- Two use cases: `Preview` (shown in Flutter as a native `PreviewView` platform view) and `ImageAnalysis` (4:3, ~640×480, RGBA_8888, `KEEP_ONLY_LATEST`).
- Front camera by default; the user can switch lens.

### Kotlin platform channels

- **MethodChannel** `com.athletiq/pose_control`: permission, start / stop, pause / resume, switch camera.
- **EventChannel** `com.athletiq/pose_landmarks`: per-frame landmark stream packed as `Float64` arrays (no JSON, no images).

---

## Backend Layer: Node.js & Express

**Why Node.js + Express?**

- Non-blocking I/O suits a JSON API with many small requests.
- Small, flexible framework; routes map directly to resources (`/auth`, `/profile`, `/exercises`, `/workouts`, `/analytics`).
- The middleware pipeline is a natural place for security, validation and error handling.
- One language (JavaScript) for the API, seed script and tests.

### JWT + bcrypt

| Component | Setting |
|---|---|
| `jsonwebtoken` | HS256, payload `{ userId }`, expiry `JWT_EXPIRES_IN` (default 7 days) |
| `bcryptjs` | cost factor `BCRYPT_ROUNDS` (default 12) |

Stateless tokens mean no server-side session store. The auth middleware also checks that the user still exists.

### Zod

Request bodies for register, login, profile update and workout creation are validated by Zod schemas (`src/validators/schemas.js`). Errors come back as `400` with a list of `{ field, message }`.

### Helmet, CORS, rate limiting

- Helmet sets secure HTTP headers (`crossOriginResourcePolicy: cross-origin`).
- CORS origin from `CORS_ORIGIN` (default `*`).
- Global limit: 100 requests / 15 min per IP on `/api/`; auth endpoints: 10 / 15 min.

### Swagger

OpenAPI 3.0 spec generated from route annotations, served at **`/api-docs`**.

### Cloudinary

Exercise demo images and GIFs are uploaded to Cloudinary and the full `https://res.cloudinary.com/...` URLs are stored in `exercises.image_path` / `gif_path` by the seed script. `src/config/cloudinary.js` configures the SDK (and `multer` is installed) for a future upload endpoint; no upload route exists yet.

---

## Database Layer: PostgreSQL & Prisma

**Why PostgreSQL?**

- Relational integrity between users, profiles, sessions, metrics and feedback (foreign keys, cascades).
- Analytics need grouping and aggregation (`groupBy`, `_avg`, `_sum`), which SQL does well.
- `JSONB` for list fields (target muscles, instructions).
- Free and production-grade.

**Why Prisma?**

- Schema-first (`prisma/schema.prisma`) with generated, typed client.
- Versioned SQL migrations (`prisma/migrations/20261126195029_init`).
- Seed support (`npx prisma db seed` → `prisma/seed.js`).
- Prisma Studio for browsing data during development.
- Parameterised queries, so no SQL injection.

---

## Summary of Decisions

| Concern | Chosen | Alternatives | Reason |
|---------|--------|--------------|--------|
| Mobile UI | Flutter | React Native, native Android | One codebase, CustomPainter overlays |
| State | Provider | BLoC, Riverpod | Simple, no code generation |
| Pose detection | MediaPipe BlazePose | OpenPose, MoveNet, PoseNet | On-device, 33 landmarks + 3-D world coordinates |
| Camera | CameraX | Camera2, `camera` plugin | Lifecycle-safe, direct frame access for MediaPipe |
| Backend | Node.js + Express | FastAPI, Spring Boot | Lightweight, fast to build, JS tooling |
| Validation | Zod | Joi, express-validator | Declarative schemas, clear errors |
| Database | PostgreSQL | MySQL, MongoDB | Relational integrity, aggregation |
| ORM | Prisma | Sequelize, Knex | Migrations, typed client, seeding |
| Auth | JWT + bcrypt | Sessions, Firebase Auth | Stateless, no external dependency |
| Media | Cloudinary | Bundled assets, S3 | Free tier, CDN delivery, no large files in the repo |
