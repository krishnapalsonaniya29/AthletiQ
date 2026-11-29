# 09 · REST API Documentation

- **Base URL**: `http://localhost:3000/api`
- **Interactive docs**: `http://localhost:3000/api-docs` (Swagger UI)
- **Health check**: `GET /health` (no `/api` prefix, no auth)
- **Auth**: every endpoint except register/login needs `Authorization: Bearer <JWT>`
- **Response envelope**: `{ "success": true, "data": ..., "message"?: ... }` or `{ "success": false, "message": ..., "errors"?: [{ "field", "message" }] }`

## Endpoint Summary

| # | Method | Path | Auth | Description |
|---|---|---|---|---|
| 1 | POST | `/auth/register` | – (rate limited) | Create account + empty profile, returns JWT |
| 2 | POST | `/auth/login` | – (rate limited) | Returns JWT |
| 3 | GET | `/auth/me` | ✔ | Current user + profile |
| 4 | POST | `/auth/logout` | ✔ | Acknowledges logout (client deletes token) |
| 5 | GET | `/profile` | ✔ | Get profile |
| 6 | PUT | `/profile` | ✔ | Update name, age, weight, height |
| 7 | GET | `/exercises` | ✔ | Paginated list with search / filters |
| 8 | GET | `/exercises/categories` | ✔ | Distinct categories |
| 9 | GET | `/exercises/supported` | ✔ | AI-tracked exercises |
| 10 | GET | `/exercises/:id` | ✔ | Full exercise record |
| 11 | POST | `/workouts` | ✔ | Save a finished session with metrics + feedback |
| 12 | GET | `/workouts` | ✔ | Paginated session history |
| 13 | GET | `/workouts/:id` | ✔ (owner) | One session with metrics + feedback |
| 14 | PUT | `/workouts/:id` | ✔ (owner) | Update status / reps / accuracy / completedAt |
| 15 | GET | `/analytics/overview` | ✔ | Lifetime totals |
| 16 | GET | `/analytics/weekly` | ✔ | Last 7 days, per day |
| 17 | GET | `/analytics/exercises` | ✔ | Per-exercise aggregates |
| 18 | GET | `/analytics/today` | ✔ | Today's sessions |

---

## 1. Authentication

### 1.1 Register: `POST /auth/register`

Validation: name 2–100 chars; valid email (lower-cased); password 8–128 chars with at least one uppercase letter, one lowercase letter and one digit; `confirmPassword` must match.

```json
{ "name": "Alex Athlete", "email": "alex@example.com", "password": "Password1", "confirmPassword": "Password1" }
```

`201 Created`
```json
{
  "success": true,
  "message": "Registration successful. Welcome to AthletIQ!",
  "data": {
    "user": { "id": "e4b58e77-…", "name": "Alex Athlete", "email": "alex@example.com", "createdAt": "…" },
    "token": "eyJhbGciOiJIUzI1NiIs…"
  }
}
```
Errors: `400` validation, `409` email already registered, `429` too many attempts.

### 1.2 Login: `POST /auth/login`
```json
{ "email": "alex@example.com", "password": "Password1" }
```
`200 OK` → `{ user, token }`. `401` "Invalid email or password." (the same message for an unknown email and a wrong password).

### 1.3 Current user: `GET /auth/me`
`200 OK` → `{ id, name, email, createdAt, profile: { age, weight, height } }`

Token errors (`401`): no header, `INVALID_TOKEN`, `TOKEN_EXPIRED`, `USER_NOT_FOUND`.

### 1.4 Logout: `POST /auth/logout`
Tokens are stateless, so the client deletes its token. Returns `200`.

---

## 2. Profile

### `GET /profile`
`200 OK` → `{ id, name, email, age, weight, height, createdAt, updatedAt }`

### `PUT /profile`
All fields optional; `age` int 1–150, `weight` 1–500 kg, `height` 50–300 cm (nullable).
```json
{ "name": "Alex Athlete", "age": 24, "weight": 78.5, "height": 182 }
```
`200 OK` → "Profile updated successfully." + updated profile.

---

## 3. Exercises

### `GET /exercises`
Query: `page` (default 1), `limit` (default 20, max 100), `search` (name / category / body part, case-insensitive), `category`, `bodyPart`, `isSupported=true|false`. Sorted by AI-supported first, then name.

`200 OK`
```json
{
  "success": true,
  "data": {
    "exercises": [
      { "id": "…", "datasetId": "squat-001", "name": "Squats", "category": "strength", "bodyPart": "upper legs",
        "targetMuscles": ["quadriceps", "glutes", "hamstrings", "calves"], "equipment": "body weight",
        "imagePath": "https://res.cloudinary.com/…/squat_nv0njh.jpg",
        "gifPath": "https://res.cloudinary.com/…/squats_rbmfr5.gif",
        "isSupported": true, "difficulty": "beginner" }
    ],
    "pagination": { "page": 1, "limit": 20, "total": 19, "totalPages": 1, "hasNext": false, "hasPrev": false }
  }
}
```

### `GET /exercises/categories`
`200 OK` → `["cardio", "strength", …]`

### `GET /exercises/supported`
All exercises with `isSupported = true`, sorted by name.

### `GET /exercises/:id`
Full record, including `description` and `instructions`. `404` if not found.

---

## 4. Workout Sessions

### `POST /workouts`
Sent by the app when a workout ends (or later from the offline queue).

| Field | Rule |
|---|---|
| `exerciseId` | UUID of an existing exercise |
| `targetReps` | int 1–1000 |
| `completedReps`, `correctReps`, `incorrectReps` | int 0–1000 |
| `averageFormAccuracy` | 0–100 |
| `durationSeconds` | int ≥ 0 |
| `startedAt` | ISO date-time |
| `completedAt` | ISO date-time, optional |
| `sessionStatus` | `completed` \| `interrupted` \| `active` (default `completed`) |
| `metrics[]` | `{ metricName (≤100 chars), metricValue (number) }` |
| `feedback[]` | `{ feedbackType (≤50), feedbackMessage (≤500) }` |

```json
{
  "exerciseId": "0b8c7c4e-1d1f-4b55-9a0e-3f1c2a9d7e11",
  "targetReps": 10, "completedReps": 10, "correctReps": 9, "incorrectReps": 1,
  "averageFormAccuracy": 86.4, "durationSeconds": 48,
  "startedAt": "2026-11-26T10:30:00.000Z", "completedAt": "2026-11-26T10:30:48.000Z",
  "sessionStatus": "completed",
  "metrics": [
    { "metricName": "average_rep_score", "metricValue": 86.4 },
    { "metricName": "best_depth_angle", "metricValue": 92.0 },
    { "metricName": "leftKnee_min_deg", "metricValue": 91.5 }
  ],
  "feedback": [
    { "feedbackType": "technique", "feedbackMessage": "Your knees are moving inward (1 rep)" }
  ]
}
```
`201 Created` → the stored session including exercise name, metrics and feedback. `404` if the exercise doesn't exist.

### `GET /workouts?page=1&limit=20`
The user's sessions, newest first, each with `exercise { id, name, category, bodyPart }`, `metrics`, `feedback`, plus `pagination`.

### `GET /workouts/:id`
`403` if the session belongs to another user, `404` if missing.

### `PUT /workouts/:id`
Updates `sessionStatus`, `completedReps`, `averageFormAccuracy`, `completedAt` (owner only).

---

## 5. Analytics

Overview, weekly and per-exercise analytics count only `completed` sessions.

### `GET /analytics/overview`
```json
{ "totalWorkouts": 12, "totalReps": 134, "totalDurationSeconds": 1520, "averageFormAccuracy": 82.7 }
```

### `GET /analytics/weekly`
Seven entries, oldest first (days with no workouts are zero):
```json
[ { "date": "2026-11-24", "workouts": 2, "reps": 20, "averageFormAccuracy": 84.5, "durationSeconds": 130 }, … ]
```

### `GET /analytics/exercises`
```json
[ { "exercise": { "id": "…", "name": "Squats", "category": "strength" },
    "totalSessions": 5, "totalReps": 50, "totalDurationSeconds": 400, "averageFormAccuracy": 85.2 } ]
```

### `GET /analytics/today`
Today's sessions (any status), newest first, with exercise name.

---

## 6. Status Codes

| Code | Meaning |
|---|---|
| 200 / 201 | OK / created |
| 400 | Validation failed (Zod) |
| 401 | Missing, invalid or expired token; wrong credentials |
| 403 | Not the owner of the resource |
| 404 | Resource or route not found |
| 409 | Duplicate (email) |
| 429 | Rate limit exceeded |
| 500 | Server error (message hidden in production) |
