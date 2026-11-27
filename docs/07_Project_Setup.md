# AthletIQ - Project Setup & Installation Guide

## 1. Prerequisites

- **Flutter SDK**: Version 3.19.0 or higher
- **Dart SDK**: Included with Flutter
- **Android Studio**: Arctic Fox or newer with Android SDK 34 and NDK
- **Node.js**: LTS v20.x or v24.x
- **PostgreSQL**: Version 14, 15, or 16
- **Git**

---

## 2. Backend Setup

### Step 1: Navigate to backend directory

```bash
cd backend
```

### Step 2: Install dependencies

```bash
npm install
```

### Step 3: Configure Environment

Copy `.env.example` to `.env`:

```bash
cp .env.example .env
```

Update `DATABASE_URL` with your local PostgreSQL credentials:

```env
DATABASE_URL="postgresql://postgres:password@localhost:5432/athletiq_db?schema=public"
JWT_SECRET="athletiq_super_secret_jwt_key_with_at_least_32_characters"
PORT=3000
```

### Step 4: Run Prisma Migrations & Seed Data

```bash
# Generate Prisma client
npx prisma generate

# Run migrations
npx prisma migrate dev --name init

# Seed exercise catalogue
npm run prisma:seed
```

### Step 5: Start the Backend Server

```bash
npm run dev
# Server runs at http://localhost:3000
# Swagger API docs at http://localhost:3000/api-docs
```

---

## 3. Android & Flutter Frontend Setup

### Step 1: Navigate to frontend directory

```bash
cd frontend
```

### Step 2: Fetch dependencies

```bash
flutter pub get
```

### Step 3: Configure API Endpoint

- **Android Emulator**: Uses `http://10.0.2.2:3000/api` (default in `app_constants.dart`).
- **Physical Android Device**: Update `baseUrl` in `lib/core/constants/app_constants.dart` to your computer's local LAN IP (e.g. `http://192.168.1.100:3000/api`).

### Step 4: Run on Android

```bash
flutter run
```
