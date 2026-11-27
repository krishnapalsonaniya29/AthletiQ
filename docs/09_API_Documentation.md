# AthletIQ - REST API Documentation

Base URL: `http://localhost:3000/api` (Interactive Swagger docs available at `/api-docs`)

---

## 1. Authentication Endpoints

### 1.1 Register User
- **POST** `/auth/register`
- **Request Body**:
  ```json
  {
    "name": "Alex Athlete",
    "email": "alex@athletiq.com",
    "password": "Password1!",
    "confirmPassword": "Password1!"
  }
  ```
- **Response** (`201 Created`):
  ```json
  {
    "success": true,
    "message": "Registration successful. Welcome to AthletIQ!",
    "data": {
      "user": {
        "id": "e4b58e77-...",
        "name": "Alex Athlete",
        "email": "alex@athletiq.com"
      },
      "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
    }
  }
  ```

### 1.2 Login User
- **POST** `/auth/login`
- **Request Body**:
  ```json
  {
    "email": "alex@athletiq.com",
    "password": "Password1!"
  }
  ```
- **Response** (`200 OK`): Token and user object.

### 1.3 Get Current User
- **GET** `/auth/me`
- **Headers**: `Authorization: Bearer <token>`
- **Response** (`200 OK`): User details and associated profile.

---

## 2. Profile Endpoints

### 2.1 Get Profile
- **GET** `/profile`
- **Headers**: `Authorization: Bearer <token>`

### 2.2 Update Profile
- **PUT** `/profile`
- **Headers**: `Authorization: Bearer <token>`
- **Request Body**:
  ```json
  {
    "name": "Alex Athlete",
    "age": 24,
    "weight": 78.5,
    "height": 182.0
  }
  ```

---

## 3. Exercise Endpoints

### 3.1 List Exercises
- **GET** `/exercises?page=1&limit=20&search=squat&category=strength&isSupported=true`
- **Headers**: `Authorization: Bearer <token>`

### 3.2 Get Exercise by ID
- **GET** `/exercises/:id`

### 3.3 Get Categories
- **GET** `/exercises/categories`

### 3.4 Get AI-Supported Exercises
- **GET** `/exercises/supported`

---

## 4. Workout Session Endpoints

### 4.1 Record Completed Workout
- **POST** `/workouts`
- **Headers**: `Authorization: Bearer <token>`
- **Request Body**:
  ```json
  {
    "exerciseId": "sq-001",
    "targetReps": 10,
    "completedReps": 10,
    "correctReps": 9,
    "incorrectReps": 1,
    "averageFormAccuracy": 89.5,
    "durationSeconds": 52,
    "startedAt": "2026-11-26T10:00:00.000Z",
    "completedAt": "2026-11-26T10:00:52.000Z",
    "sessionStatus": "completed",
    "metrics": [
      { "metricName": "min_knee_angle", "metricValue": 88.0 }
    ],
    "feedback": [
      { "feedbackType": "form_error", "feedbackMessage": "Keep your back straight" }
    ]
  }
  ```

### 4.2 List User Workouts
- **GET** `/workouts?page=1&limit=20`

---

## 5. Analytics Endpoints

- **GET** `/analytics/overview`: Overall statistics (total workouts, total reps, average accuracy, total duration).
- **GET** `/analytics/weekly`: Day-by-day metrics for the last 7 days.
- **GET** `/analytics/exercises`: Per-exercise aggregation.
- **GET** `/analytics/today`: All sessions performed today.
