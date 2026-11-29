# 07 · Project Setup & Installation

## 1. Prerequisites

| Tool | Version used in development | Minimum |
|---|---|---|
| Flutter SDK (includes Dart) | 3.50.1 stable | Dart SDK ^3.14 |
| Android Studio + Android SDK | recent | device/emulator with Android 7.0 (API 24)+ |
| Node.js | v24.18 | v20 LTS |
| PostgreSQL | local install | 14+ |
| Git | any | |

A **physical Android phone** is strongly recommended: the emulator camera is not good enough for pose detection.

---

## 2. Backend

```bash
cd backend
npm install
cp .env.example .env
```

Edit `.env`:

```env
NODE_ENV=development
PORT=3000
DATABASE_URL="postgresql://USERNAME:PASSWORD@localhost:5432/athleteiq_db?schema=public"
JWT_SECRET=<a random string of at least 32 characters>
JWT_EXPIRES_IN=7d
BCRYPT_ROUNDS=12
RATE_LIMIT_WINDOW_MS=900000
RATE_LIMIT_MAX_REQUESTS=100
AUTH_RATE_LIMIT_MAX=10
CORS_ORIGIN=*
# Only needed for future media uploads (src/config/cloudinary.js)
CLOUDINARY_CLOUD_NAME=
CLOUDINARY_API_KEY=
CLOUDINARY_API_SECRET=
```

Create the database schema and load the exercises:

```bash
npx prisma generate          # generate Prisma client
npx prisma migrate dev       # apply migrations (creates the 6 tables)
npm run prisma:seed          # upsert the 19 AI-tracked exercises (+ media URLs)
```

Start the server:

```bash
npm run dev                  # nodemon, auto-restart
# API:        http://localhost:3000/api
# Health:     http://localhost:3000/health
# Swagger UI: http://localhost:3000/api-docs
```

Other scripts: `npm start` (no reload), `npm test` (Jest), `npm run prisma:studio` (database GUI).

> Re-running the seed is safe. It overwrites exercise details and media URLs from `seed.js`. Edit media links in `seed.js`, not directly in the database.

---

## 3. Flutter App (Android)

```bash
cd frontend
flutter pub get
```

### Point the app at your backend

Edit `lib/core/constants/app_constants.dart`:

```dart
static const String baseUrl = 'http://<your-PC-LAN-IP>:3000/api';
```

| Where the app runs | Base URL |
|---|---|
| Physical phone on the same Wi-Fi | `http://<PC LAN IP>:3000/api` (find it with `ipconfig`) |
| Android emulator | `http://10.0.2.2:3000/api` |

Allow port 3000 through the Windows firewall if the phone can't connect.

### MediaPipe model

`android/app/src/main/assets/pose_landmarker_full.task` must exist (it is in the repository, ~9 MB). It is stored uncompressed via `noCompress += "task"` in `android/app/build.gradle.kts`.

### Run

```bash
flutter devices
flutter run                  # debug build on the connected phone
flutter build apk --release  # installable APK in build/app/outputs/flutter-apk/
```

Grant the camera permission when asked.

---

## 4. Typical Problems

| Symptom | Fix |
|---|---|
| App shows network errors | Wrong `baseUrl`, phone not on the same network, firewall blocking port 3000, backend not running |
| `P1001` / can't reach database | PostgreSQL not running or wrong `DATABASE_URL` |
| Exercise images/GIFs missing | Run `npm run prisma:seed` again; check that the URLs in `seed.js` open in a browser |
| "Camera could not start" | Close other camera apps; check the permission in Android settings |
| Skeleton not shown | Stand 2–3 m away with good light so the whole body is visible |
| `flutter test` fails with "Application Control policy has blocked this file" | Windows Smart App Control / WDAC is blocking `flutter_tester.exe`; add an exclusion for the Flutter SDK folder or run the tests on another machine |
