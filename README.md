# AthletIQ

```
   ___  _   _     _      _   _      ___    ___
  / _ \| |_| |__ | | ___| |_| |   / _ \  / _ \
 | |_| | __| '_ \| |/ _ \ __| |  | |_| || | | |
 |  _  | |_| | | | |  __/ |_| |__|  _  || |_| |
 |_| |_|\__|_| |_|_|\___|\__|_____|_| |_| \__\_\

   🏃  🏋️  🤸  🚴  ⚡  Real-Time AI Performance Analysis
```

<div align="center">

**Train Smarter. Move Better.**

*AI-Based Real-Time Athlete Performance, Strength and Biomechanical Analysis System*

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-LTS-339933?logo=node.js&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15-4169E1?logo=postgresql&logoColor=white)
![MediaPipe](https://img.shields.io/badge/MediaPipe-BlazePose-FF6F00?logo=google&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green)

</div>

---

## 📸 Screenshots

> **Placeholder** — Screenshots will be added after UI implementation is complete.

| Splash / Login | Dashboard | Real-Time Pose | Analytics |
|:-:|:-:|:-:|:-:|
| *(coming soon)* | *(coming soon)* | *(coming soon)* | *(coming soon)* |

---

## ✨ Features

| Module | Description |
|--------|-------------|
| 🔐 **Authentication** | Secure JWT-based register/login/logout with bcrypt password hashing |
| 👤 **User Profiles** | Height, weight, age, fitness goals, experience level, avatar |
| 📊 **Dashboard** | Personalized home screen with today's summary and quick-start cards |
| 📚 **Exercise Catalogue** | ~1,324 exercises from Gym Visual dataset with images and videos |
| 🤖 **Real-Time Pose Detection** | On-device MediaPipe BlazePose GHUM 3D — 33 body landmarks at 30 FPS |
| 📐 **Biomechanical Analysis** | Joint angle computation using law of cosines; posture matching engine |
| 🔁 **Rep Counting** | State-machine-driven rep counter for each supported exercise |
| 💬 **Form Feedback** | Real-time textual and visual cues for correcting exercise form |
| 🏋️ **Workout Sessions** | Start, pause, complete and save full workout sessions with metadata |
| 📜 **Workout History** | Browse and review all past sessions with per-exercise breakdowns |
| 📈 **Analytics** | Weekly volume charts, exercise frequency, form accuracy trends |
| ⚙️ **Settings** | Notification preferences, unit system, account management |
| 🌙 **Dark / Light Theme** | System-aware theming with custom AthletIQ colour palette |

---

## 🛠️ Tech Stack

| Layer | Technology | Version | Purpose |
|-------|-----------|---------|---------|
| **Mobile** | Flutter | 3.x | Cross-platform UI framework |
| **Language** | Dart | 3.x | Flutter primary language |
| **Platform** | Android | API 24+ | Target runtime |
| **State Mgmt** | Provider | 6.x | Lightweight reactive state |
| **HTTP Client** | http (Dart) | Latest | REST API communication |
| **Charts** | fl_chart | Latest | Analytics visualisations |
| **Storage** | flutter_secure_storage | Latest | Secure token persistence |
| **AI / Vision** | MediaPipe Pose Landmarker | Latest | On-device pose detection |
| **Camera** | CameraX | Latest | Android camera pipeline |
| **Platform Bridge** | Kotlin + EventChannel | — | Native ↔ Flutter streaming |
| **Backend** | Node.js LTS + Express.js | 20 LTS | REST API server |
| **Auth** | JWT + bcrypt | — | Token auth & password hashing |
| **Validation** | Zod | Latest | Schema validation |
| **Security** | Helmet + rate-limit | Latest | HTTP hardening |
| **Docs** | Swagger / OpenAPI 3 | — | API documentation |
| **Database** | PostgreSQL | 15 | Relational data store |
| **ORM** | Prisma | 5.x | Type-safe DB access + migrations |

---

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                      FLUTTER APP (Mobile)                        │
│                                                                  │
│  ┌──────────┐  ┌──────────┐  ┌──────────────────────────────┐  │
│  │   Auth   │  │ Exercise │  │      Pose Detection Screen    │  │
│  │ Provider │  │Catalogue │  │  CameraX → MediaPipe (Kotlin) │  │
│  └────┬─────┘  └────┬─────┘  │  EventChannel → Flutter UI   │  │
│       │              │        └──────────────┬───────────────┘  │
│       │   HTTP REST  │                        │ Landmarks        │
│       └──────┬───────┘           Biomechanics Engine            │
│              │                   Rep Counter / Form Feedback     │
└──────────────┼──────────────────────────────────────────────────┘
               │ JSON over HTTP (Bearer JWT)
┌──────────────▼──────────────────────────────────────────────────┐
│                   NODE.JS + EXPRESS BACKEND                      │
│                                                                  │
│  Routes → Middleware (Auth/Rate-limit) → Controllers → Services  │
│                              │                                   │
│                         Prisma ORM                               │
└──────────────────────────────┬──────────────────────────────────┘
                               │ SQL
┌──────────────────────────────▼──────────────────────────────────┐
│                  POSTGRESQL DATABASE (athletiq_db)               │
│                                                                  │
│  users │ user_profiles │ exercises │ workout_sessions            │
│  session_metrics │ session_feedback                              │
└─────────────────────────────────────────────────────────────────┘
```

---

## 🚀 Installation

### Prerequisites

- Flutter SDK 3.x with Dart 3.x
- Android Studio (Flamingo or newer) with Android SDK API 24+
- Node.js 20 LTS
- PostgreSQL 15
- Git

---

### 1 · PostgreSQL Setup

```sql
-- Connect as superuser (psql)
CREATE DATABASE athletiq_db;
CREATE USER athletiq_user WITH ENCRYPTED PASSWORD 'your_password';
GRANT ALL PRIVILEGES ON DATABASE athletiq_db TO athletiq_user;
```

---

### 2 · Backend Setup

```bash
cd backend

# Install dependencies
npm install

# Copy environment template
cp .env.example .env
```

Edit `.env`:

```env
DATABASE_URL="postgresql://athletiq_user:your_password@localhost:5432/athletiq_db"
JWT_SECRET="your_super_secret_jwt_key_min_32_chars"
PORT=3000
NODE_ENV=development
```

```bash
# Run migrations
npx prisma migrate dev --name init

# Seed exercise data (~1,324 records)
npx prisma db seed

# Start development server
npm run dev
```

The API will be available at `http://localhost:3000`.

---

### 3 · Flutter Frontend Setup

```bash
cd frontend

# Install Dart packages
flutter pub get

# Place MediaPipe model in assets
# Copy pose_landmarker_full.task to:
# android/app/src/main/assets/pose_landmarker_full.task

# Run on emulator or device
flutter run
```

---

## 📱 Android Networking Note

> **Important!** Flutter communicates with the backend over HTTP.

| Environment | API Base URL |
|-------------|-------------|
| Android Emulator | `http://10.0.2.2:3000/api` |
| Physical Device (same LAN) | `http://<YOUR_LAN_IP>:3000/api` |

Find your LAN IP on Windows:
```powershell
ipconfig | findstr "IPv4"
```

Update the base URL constant in:
```
lib/core/constants/api_constants.dart
```

---

## 📂 Project Structure

```
AthletiQ/
├── README.md
├── docs/                          # Full documentation suite
│   ├── 01_Project_Overview.md
│   ├── 02_Technology_Stack.md
│   ├── 03_System_Architecture.md
│   ├── 04_Database_Design.md
│   ├── 05_AI_and_Pose_Detection.md
│   ├── 06_Exercise_Analysis.md
│   ├── 07_Project_Setup.md
│   ├── 08_Dataset_and_Licensing.md
│   ├── 09_API_Documentation.md
│   ├── 10_Testing_Guide.md
│   ├── 11_Backend_Architecture.md
│   ├── 12_Future_Enhancements.md
│   └── DEVELOPMENT_PROGRESS.md
│
├── backend/                       # Node.js + Express API
│   ├── src/
│   │   ├── routes/
│   │   ├── controllers/
│   │   ├── services/
│   │   ├── middleware/
│   │   └── utils/
│   ├── prisma/
│   │   ├── schema.prisma
│   │   ├── migrations/
│   │   └── seed.js
│   ├── .env.example
│   └── package.json
│
└── frontend/                      # Flutter app
    ├── lib/
    │   ├── core/
    │   │   ├── constants/
    │   │   ├── theme/
    │   │   └── utils/
    │   ├── features/
    │   │   ├── auth/
    │   │   ├── dashboard/
    │   │   ├── exercises/
    │   │   ├── pose_detection/
    │   │   ├── workouts/
    │   │   ├── analytics/
    │   │   └── profile/
    │   └── main.dart
    ├── android/
    │   └── app/src/main/
    │       ├── kotlin/           # MediaPipe + CameraX native code
    │       └── assets/           # pose_landmarker_full.task
    └── pubspec.yaml
```

---

## 🔮 Future Enhancements

- [ ] Jump performance analysis (height, hang time)
- [ ] Sprint biomechanics and gait analysis
- [ ] Movement speed and acceleration tracking
- [ ] Left-right symmetry analysis
- [ ] Advanced range of motion assessment
- [ ] Fatigue indicators from landmark drift
- [ ] Voice coaching with text-to-speech
- [ ] 10+ additional exercises (deadlifts, pull-ups, shoulder press…)
- [ ] Smartwatch integration (Wear OS / Apple Watch)
- [ ] Cloud AI backup and cross-device sync
- [ ] Coach / trainer dashboard (web)
- [ ] Workout plan builder and periodisation

---

## 📄 Dataset Attribution

Exercise data provided by the **Gym Visual Exercises Dataset**.

> **© Gym Visual** — [https://gymvisual.com/](https://gymvisual.com/)
>
> Dataset repository: [https://github.com/hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset)
>
> All exercise images and videos are the intellectual property of Gym Visual.
> Attribution is required when using or redistributing any media from this dataset.
> The MIT license of AthletIQ **does not** extend to third-party media assets.

---

## 📝 License

```
MIT License

Copyright (c) 2024 AthletIQ Contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
```

> **Note:** The MIT license applies to AthletIQ source code only.
> Third-party assets (Gym Visual exercise media) retain their original licensing.

---

<div align="center">
Built with ❤️ for athletes everywhere · <strong>Train Smarter. Move Better.</strong>
</div>
