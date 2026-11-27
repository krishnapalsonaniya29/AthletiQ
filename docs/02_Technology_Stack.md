# 02 · Technology Stack

This document explains every technology selected for AthletIQ, including the rationale for each choice.

---

## Overview

AthletIQ is composed of three major layers:

```
[ Flutter Mobile App ]  ←→  [ Node.js REST API ]  ←→  [ PostgreSQL ]
         ↕
[ MediaPipe (Kotlin Native) ]
```

Each layer uses a carefully chosen set of technologies that prioritise **performance**, **developer productivity**, **security**, and **long-term maintainability**.

---

## Mobile Layer — Flutter & Dart

### Flutter 3.x

| Attribute | Detail |
|-----------|--------|
| **Type** | UI framework |
| **Language** | Dart |
| **Platforms** | Android, iOS, Web, Desktop (from one codebase) |
| **Rendering** | Skia / Impeller — draws every pixel directly |

**Why Flutter?**

- **Cross-platform from one codebase.** A single Dart codebase targets Android (primary) and iOS (future) without maintaining two separate apps.
- **High-performance camera access.** Flutter's plugin system exposes `CameraX` on Android via platform channels, essential for the real-time pose detection feed.
- **Custom rendering.** The `CustomPainter` API allows drawing the skeleton overlay (landmark dots + bone lines) at 30 FPS directly on the camera preview with zero native-bridge overhead for rendering.
- **Rich ecosystem.** Packages for HTTP, secure storage, charts, and state management are mature and well-maintained.
- **MediaPipe integration path.** Kotlin platform channels expose MediaPipe's native Android API to Flutter seamlessly.

---

### Dart 3.x

- Strongly typed, null-safe language that catches a large class of bugs at compile time.
- Async/await concurrency model aligns naturally with reactive UI updates and HTTP calls.
- AOT-compiled for release builds, delivering near-native performance.

---

### Android (API 24+)

- **Minimum API 24** (Android 7.0 Nougat) covers > 97% of active Android devices.
- API 24 provides stable `CameraX` support and the JVM version required by MediaPipe.
- Higher API levels unlock better camera permissions flows (API 29+).

---

### Provider (State Management)

| Attribute | Detail |
|-----------|--------|
| **Package** | `provider` ^6.x |
| **Pattern** | InheritedWidget wrapper + ChangeNotifier |

**Why Provider?**

- **Lightweight.** Does not require code generation (`build_runner`), keeping the build pipeline simple.
- **Flutter-idiomatic.** Endorsed by the Flutter team; aligns with the widget tree model.
- **Sufficient complexity.** AthletIQ's state (auth status, pose landmarks, workout state) fits cleanly into `ChangeNotifier` classes without needing BLoC or Riverpod complexity.
- **Testable.** Providers can be overridden in widget tests with mock implementations.

---

### HTTP REST Client (`http` package)

- Simple, dart:io-based HTTP client for all backend communication.
- Bearer token injection via a custom `ApiService` wrapper class.
- JSON serialisation/deserialisation with `dart:convert`.
- No code generation required for model classes.

---

### fl_chart

- Renders line charts (form accuracy trend), bar charts (weekly volume), and pie charts (exercise frequency) for the analytics dashboard.
- Pure Dart — no native dependencies, works on all platforms.
- Smooth animations enhance the data visualisation experience.

---

### flutter_secure_storage

- Stores the JWT access token in the platform-native secure enclave:
  - **Android**: Android Keystore (EncryptedSharedPreferences)
  - **iOS**: Keychain (future)
- Prevents token extraction by other apps or via USB debugging on non-rooted devices.

---

## AI / Vision Layer — MediaPipe & CameraX

### MediaPipe Pose Landmarker — BlazePose GHUM 3D

| Attribute | Detail |
|-----------|--------|
| **Model Family** | BlazePose GHUM 3D |
| **Landmarks** | 33 body keypoints |
| **Coordinate Space** | Normalised (x, y) + metric z-depth |
| **Inference** | On-device (CPU/GPU delegate) |
| **Variants** | Lite / Full / Heavy |
| **AthletIQ Uses** | Full |

**Why MediaPipe Pose Landmarker?**

- **On-device inference.** No video ever leaves the device, ensuring athlete privacy and eliminating network latency from the feedback loop.
- **33 anatomically meaningful landmarks.** Covers all major joints required for exercise analysis: shoulders, elbows, wrists, hips, knees, ankles, and heels.
- **3D coordinates.** The z-axis provides depth information enabling more accurate angle estimation for exercises where the athlete faces the camera at an angle.
- **Production-ready.** Used in production by Google Meet, YouTube, and other large-scale products. Well-documented, actively maintained.
- **Visibility confidence scores.** Each landmark includes a visibility score (0–1), allowing the engine to discard occluded or uncertain landmarks gracefully.
- **Free and open source.** Apache 2.0 license; no per-inference cost.

**BlazePose GHUM 3D — Model Selection:**

| Model | Speed | Accuracy | Use Case |
|-------|-------|----------|----------|
| Lite | Fastest | Lower | Low-end devices |
| **Full** | **Balanced** | **High** | **AthletIQ (chosen)** |
| Heavy | Slowest | Highest | Research / high-end |

The **Full** model provides the best accuracy-performance balance for mid-range Android devices at 30 FPS.

---

### CameraX

- Jetpack camera library that abstracts camera hardware differences across Android OEMs.
- Provides `ImageAnalysis` use case that delivers `ImageProxy` frames to the MediaPipe `PoseLandmarker` without decoding to bitmap, minimising memory allocations.
- Supports front and rear cameras; AthletIQ defaults to the rear camera for full-body capture.
- Handles lifecycle management automatically (pauses/resumes with the app).

---

### Kotlin Platform Channels

- **MethodChannel**: Used for one-shot calls (start/stop camera, get model status).
- **EventChannel**: Used for the high-frequency landmark stream. Each frame's 33 landmarks are serialised to a `List<Map>` and pushed to the Flutter `StreamSubscription`.
- Zero-copy is not possible across the channel boundary; the serialisation overhead is acceptable at 30 FPS on modern hardware (~2–5 ms per frame).

---

## Backend Layer — Node.js & Express

### Node.js 20 LTS

| Attribute | Detail |
|-----------|--------|
| **Runtime** | V8 JavaScript engine |
| **I/O Model** | Non-blocking event loop |
| **Version** | 20 LTS (Active) |

**Why Node.js?**

- **Fast non-blocking I/O.** The event loop model handles many concurrent HTTP connections efficiently — suitable for a mobile API that may receive bursts of requests (session saves, analytics queries).
- **Unified JavaScript ecosystem.** Sharing a language with the Prisma schema (TypeScript/JS), seed scripts, and validation reduces context-switching.
- **Rich npm ecosystem.** Express, JWT, bcrypt, Zod, Helmet, and Swagger all have mature, battle-tested npm packages.
- **LTS stability.** Node.js 20 LTS is supported until April 2026, providing a long maintenance window.

---

### Express.js

- Minimal, unopinionated HTTP framework.
- Router-based architecture maps cleanly to AthletIQ's resource-oriented API (`/auth`, `/profile`, `/exercises`, `/workouts`, `/analytics`).
- Middleware pipeline (`use()`) provides a clean insertion point for auth verification, rate limiting, logging, and error handling.
- Large community; every required capability has a well-maintained middleware library.

---

### JSON Web Tokens (JWT) + bcrypt

| Component | Purpose |
|-----------|---------|
| **JWT** (`jsonwebtoken`) | Stateless access token; signed with `HS256`; 7-day expiry |
| **bcrypt** (`bcryptjs`) | Password hashing; cost factor 12; rainbow-table resistant |

- **Stateless authentication** means the backend does not need a session store; any horizontally-scaled instance can verify a token.
- **bcrypt with cost factor 12** takes ~300 ms per hash on a modern server — slow enough to defeat brute-force attacks, fast enough to not impact UX.

---

### Zod (Validation)

- TypeScript-first schema declaration and runtime validation library.
- Request bodies for registration, profile updates, and workout creation are validated against Zod schemas before reaching controller logic.
- Provides clear, structured validation errors returned as `400 Bad Request` responses.
- Type inference eliminates the need to maintain separate TypeScript interface definitions for validated data.

---

### Helmet

- Sets 11+ HTTP security headers automatically:
  - `Content-Security-Policy`
  - `X-XSS-Protection`
  - `X-Frame-Options: DENY`
  - `Strict-Transport-Security`
  - `X-Content-Type-Options: nosniff`
- One-line integration: `app.use(helmet())`.

---

### express-rate-limit

- Prevents brute-force attacks on auth endpoints.
- Configuration:
  - Auth endpoints: 10 requests per 15 minutes per IP.
  - General API: 100 requests per 15 minutes per IP.
- Returns `429 Too Many Requests` with `Retry-After` header.

---

### Swagger / OpenAPI 3.0

- API documentation generated from JSDoc-style annotations on route files.
- Served at `/api/docs` in development mode.
- Enables frontend developers and testers to explore and test endpoints interactively.

---

## Database Layer — PostgreSQL & Prisma

### PostgreSQL 15

| Attribute | Detail |
|-----------|--------|
| **Type** | Relational RDBMS |
| **ACID** | Fully compliant |
| **JSON support** | `jsonb` column type |
| **Indexing** | B-tree, GiST, partial indexes |

**Why PostgreSQL?**

- **Relational integrity.** Foreign key constraints between `users`, `workout_sessions`, `session_metrics`, and `session_feedback` enforce data consistency that a NoSQL store cannot guarantee.
- **Complex analytics queries.** The analytics endpoints use `GROUP BY`, `DATE_TRUNC`, `AVG`, and `SUM` aggregations — SQL's native strengths. Equivalent aggregation pipelines in MongoDB are significantly more verbose and less performant.
- **JSONB columns.** Flexible structured data (e.g., per-exercise landmark snapshots) can be stored in `jsonb` columns without sacrificing query capability.
- **Mature ecosystem.** Prisma, Sequelize, and Knex all support PostgreSQL as a first-class target.
- **Open source.** No licensing cost; production-grade; runs on all major cloud providers.

---

### Prisma ORM 5.x

| Attribute | Detail |
|-----------|--------|
| **Type** | Next-generation ORM |
| **Language** | TypeScript / JavaScript |
| **Features** | Schema-first, migrations, type-safe client, studio GUI |

**Why Prisma?**

- **Type-safe query builder.** Auto-generated TypeScript types from the schema mean that a misspelled column name is a compile error, not a runtime bug.
- **Declarative migrations.** `prisma migrate dev` generates timestamped SQL migration files from schema changes, providing a clear audit trail of database evolution.
- **Seed support.** `prisma/seed.js` runs `npx prisma db seed`, loading all 1,324 exercises from the Gym Visual JSON dataset in a single command.
- **Prisma Studio.** Web GUI for browsing and editing the database in development — invaluable for debugging session and metric records.
- **Relation loading.** `include` and `select` options allow eager or selective relation loading with zero N+1 query risk.

---

## Summary Comparison Table

| Concern | Technology Chosen | Alternatives Considered | Decision Rationale |
|---------|------------------|------------------------|-------------------|
| Mobile UI | Flutter | React Native, native Android | Single codebase, CustomPainter for overlay |
| State management | Provider | BLoC, Riverpod | Simplicity; no code-gen needed |
| Pose detection | MediaPipe BlazePose | OpenPose, PoseNet | On-device, 33 landmarks, production-ready |
| Camera pipeline | CameraX | Camera1/2 API | Lifecycle-safe, OEM-agnostic |
| Backend runtime | Node.js | Python/FastAPI, Go | JS ecosystem, fast I/O, Prisma compatibility |
| HTTP framework | Express.js | Fastify, NestJS | Minimal, flexible, familiar |
| Validation | Zod | Joi, express-validator | TypeScript-first, type inference |
| Database | PostgreSQL | MySQL, MongoDB | ACID, complex analytics, relational integrity |
| ORM | Prisma | Sequelize, Knex | Type-safety, migrations, seed tooling |
| Auth | JWT + bcrypt | Passport, Auth0 | Stateless, no external service dependency |
