# AthletIQ - Database Design

## 1. Overview

AthletIQ uses **PostgreSQL** as its persistent relational database, managed via **Prisma ORM**. The database is designed with strict relational constraints, UUID primary keys, cascaded deletions where appropriate, and indexes for fast analytical aggregations.

---

## 2. Entity-Relationship Diagram (ERD)

```mermaid
erDiagram
    users ||--o| user_profiles : "has"
    users ||--o{ workout_sessions : "performs"
    exercises ||--o{ workout_sessions : "used in"
    workout_sessions ||--o{ session_metrics : "records"
    workout_sessions ||--o{ session_feedback : "generates"

    users {
        uuid id PK
        string name
        string email UK
        string password_hash
        timestamp created_at
        timestamp updated_at
    }

    user_profiles {
        uuid id PK
        uuid user_id FK, UK
        int age
        float weight
        float height
        timestamp created_at
        timestamp updated_at
    }

    exercises {
        uuid id PK
        string dataset_id UK
        string name
        string category
        string body_part
        json target_muscles
        string equipment
        json instructions
        string description
        string image_path
        string gif_path
        boolean is_supported
        string difficulty
        timestamp created_at
    }

    workout_sessions {
        uuid id PK
        uuid user_id FK
        uuid exercise_id FK
        int target_reps
        int completed_reps
        int correct_reps
        int incorrect_reps
        float average_form_accuracy
        int duration_seconds
        timestamp started_at
        timestamp completed_at
        string session_status
        timestamp created_at
    }

    session_metrics {
        uuid id PK
        uuid session_id FK
        string metric_name
        float metric_value
        timestamp recorded_at
    }

    session_feedback {
        uuid id PK
        uuid session_id FK
        string feedback_type
        string feedback_message
        timestamp timestamp
    }
```

---

## 3. Tables & Schema Specifications

### 3.1 `users`
Stores core authentication credentials. Plaintext passwords are never stored.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | UUID | PRIMARY KEY, default uuid() | Unique identifier |
| `name` | VARCHAR(100) | NOT NULL | User's full name |
| `email` | VARCHAR(255) | UNIQUE, NOT NULL, INDEXED | Email address |
| `password_hash` | VARCHAR(255) | NOT NULL | Bcrypt hash (12 salt rounds) |
| `created_at` | TIMESTAMPTZ | DEFAULT now() | Record creation time in UTC |
| `updated_at` | TIMESTAMPTZ | AUTO-UPDATE | Record update time in UTC |

### 3.2 `user_profiles`
Stores physical attributes for reference skeleton scaling.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | UUID | PRIMARY KEY | Profile ID |
| `user_id` | UUID | UNIQUE, FOREIGN KEY (`users.id` CASCADE) | Associated user |
| `age` | INT | CHECK (age > 0 AND age < 150) | Age in years |
| `weight` | FLOAT | CHECK (weight > 0) | Body weight in kg |
| `height` | FLOAT | CHECK (height > 50 AND height < 300) | Height in cm (avatar scaling) |

### 3.3 `exercises`
Exercise catalogue records with AI support flag.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | UUID | PRIMARY KEY | Exercise ID |
| `dataset_id` | VARCHAR(50) | UNIQUE, NULLABLE | Reference ID in exercises-dataset |
| `name` | VARCHAR(100) | NOT NULL | Exercise name |
| `category` | VARCHAR(50) | NOT NULL, INDEXED | Category (strength, cardio, etc.) |
| `body_part` | VARCHAR(50) | NOT NULL, INDEXED | Primary body part |
| `target_muscles` | JSONB | DEFAULT '[]' | List of targeted muscle names |
| `equipment` | VARCHAR(50) | NOT NULL | Equipment required |
| `instructions` | JSONB | DEFAULT '[]' | Step-by-step instructions |
| `description` | TEXT | NULLABLE | Detailed description |
| `image_path` | VARCHAR(255) | NULLABLE | Thumbnail URI |
| `gif_path` | VARCHAR(255) | NULLABLE | Demonstration GIF URI |
| `is_supported` | BOOLEAN | DEFAULT false, INDEXED | Flag indicating on-device AI support |
| `difficulty` | VARCHAR(20) | DEFAULT 'beginner' | beginner / intermediate / advanced |

### 3.4 `workout_sessions`
Completed and interrupted exercise sessions.

| Column | Type | Constraints | Description |
|---|---|---|---|
| `id` | UUID | PRIMARY KEY | Session ID |
| `user_id` | UUID | FOREIGN KEY (`users.id` CASCADE), INDEXED | User who performed session |
| `exercise_id` | UUID | FOREIGN KEY (`exercises.id`), INDEXED | Exercise performed |
| `target_reps` | INT | NOT NULL | Target repetition count |
| `completed_reps` | INT | DEFAULT 0 | Count of total completed reps |
| `correct_reps` | INT | DEFAULT 0 | Count of biomechanically valid reps |
| `incorrect_reps`| INT | DEFAULT 0 | Count of flawed form reps |
| `average_form_accuracy` | FLOAT | DEFAULT 0.0 | Overall accuracy percentage (0-100) |
| `duration_seconds` | INT | DEFAULT 0 | Total active time in seconds |
| `started_at` | TIMESTAMPTZ | NOT NULL, INDEXED | Session start time |
| `completed_at` | TIMESTAMPTZ | NULLABLE | Session completion time |
| `session_status` | VARCHAR(20) | DEFAULT 'completed' | completed, interrupted, active |

---

## 4. Example Database Record

```json
{
  "id": "e6a2b341-9a7f-4c56-89d2-e5b128537ef4",
  "userId": "d1326463-bdf5-46eb-a5a4-5ccae9cf434e",
  "exerciseId": "sq-001",
  "targetReps": 10,
  "completedReps": 10,
  "correctReps": 9,
  "incorrectReps": 1,
  "averageFormAccuracy": 91.4,
  "durationSeconds": 48,
  "startedAt": "2026-11-26T10:30:00.000Z",
  "completedAt": "2026-11-26T10:30:48.000Z",
  "sessionStatus": "completed"
}
```
