# AthletIQ · Development Progress Log

> Last updated: 30 Nov 2026

## Project Summary
- **Academic major project**: AI-Based Real-Time Athlete Performance, Strength and Biomechanical Analysis System
- **Product name**: AthletIQ. **Tagline**: *Train Smarter. Move Better.*

---

## Phase Status

| Phase | Description | Status |
|---|---|---|
| 1 | Workspace and tech-stack setup (Flutter, Node, PostgreSQL) | ✅ Done |
| 2 | Database and authentication (Prisma schema, migration, JWT, bcrypt) | ✅ Done |
| 3 | Frontend foundation (theme, router, ApiService, providers, repositories) | ✅ Done |
| 4 | Exercise catalogue and detail screen | ✅ Done |
| 5 | Dashboard and profile | ✅ Done |
| 6 | Native MediaPipe + CameraX integration (Kotlin, platform channels) | ✅ Done |
| 7 | Biomechanics engine, rule system and rep state machine | ✅ Done |
| 8 | Live workout HUD, posture validation, ghost pose, stick-figure demo | ✅ Done |
| 9 | History, progress analytics, workout summary, offline queue | ✅ Done |
| 10 | Expanded to 19 bodyweight exercises; equipment/timed exercises retired | ✅ Done |
| 11 | Exercise media (Cloudinary images and GIFs) in seed; seed now overwrites media URLs | ✅ Done (30 Nov 2026) |
| 12 | Automated tests (backend 16 passing; Flutter engine and pose tests written) | ✅ Done; Flutter run pending (see Open Items) |
| 13 | Documentation update and report preparation | ✅ Done (30 Nov 2026) |

---

## Change History

| Date | Change |
|---|---|
| 26 Nov 2026 | Initial Prisma migration (`20261126195029_init`): 6 tables |
| 27 Nov 2026 | Retired Bicep Curls, Shoulder Press, Deadlift, Tricep Dips, Plank (backup in `prisma/backups/`); Bicep Curls kept as catalogue-only because saved sessions reference it |
| Nov 2026 | Target pose painter (ghost skeleton + animated demo) and reference-pose tests (commit `67ccb15`) |
| 30 Nov 2026 | Cloudinary image + GIF URLs added for all 19 exercises; seed upsert now updates `imagePath`/`gifPath` (commit `9c2c30b`) |
| 30 Nov 2026 | Docs 01–12 rewritten to match the implementation; report guide (doc 13) added |

---

## Component Inventory

### Backend (`/backend`), about 2,200 lines of JavaScript (incl. seed and tests)
- `server.js`, `src/app.js`
- `src/config/`: `database.js` (Prisma singleton), `cloudinary.js`
- `src/routes/`, `src/controllers/`, `src/services/`: auth, profile, exercise, workout, analytics (18 endpoints)
- `src/middleware/`: `auth.middleware.js`, `error.middleware.js`, `notFound.middleware.js`
- `src/validators/schemas.js`: Zod schemas
- `prisma/schema.prisma`, `prisma/migrations/`, `prisma/seed.js` (19 exercises), `prisma/backups/`
- `tests/api.test.js`: 16 Jest + Supertest tests

### Frontend (`/frontend`), about 9,800 lines of Dart in `lib/`, ~750 lines of tests, ~540 lines of Kotlin
- Core: `app_constants.dart`, `app_router.dart`, `api_service.dart`, `app_theme.dart`
- Data: `models.dart`, `repositories.dart` (with offline queue)
- State: `providers.dart` (8 providers)
- Biomechanics: `biomechanics_engine.dart`, `exercise_config.dart`, `rep_state_machine.dart`, `exercise_rules.dart` (19 rule classes, ~1,700 lines), `exercise_analyzer.dart`, `target_pose.dart`
- Pose detection: `pose_landmark.dart`, `pose_detection_service.dart`, `skeleton_painter.dart`, `target_pose_painter.dart`
- Native Android (Kotlin): `MainActivity.kt`, `PoseCameraController.kt`, `CameraPreviewFactory.kt`; model asset `pose_landmarker_full.task`
- Screens (12): splash, login, register, main nav, dashboard, exercise list, exercise detail, workout config, workout (live), workout summary, history, progress, profile
- Tests: `test/biomechanics_test.dart`, `test/target_pose_demo_test.dart`, `test/widget_test.dart`, `test/test/biomechanics_test.dart`, `test/test/models_test.dart`

### Documentation (`/docs`)
`01`–`12` topic docs, `13_Project_Report_Guide.md`, this file.

---

## Open Items

| Item | Notes |
|---|---|
| Run Flutter tests | Blocked on the dev PC by Windows Smart App Control; run elsewhere or add an exclusion |
| Leg Raises media | `imagePath` is the same GIF as `gifPath`; upload a still image |
| Side Bends media | `gifPath` is the same JPG as `imagePath`; upload a GIF |
| Media licensing | Record the source/licence of every Cloudinary image/GIF (see doc 08) |
| Device accuracy trial | Fill in the table in doc 10 §5 for the report |
| `frontend/lib_fresh_backup/` | Leftover backup folder; remove before submission |
| Root `README.md` | Still mentions the 1,324-exercise dataset; update to match these docs |
