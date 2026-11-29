# 01 · Entity-Relationship Diagram

Source: `backend/prisma/schema.prisma`, migration `20261126195029_init`.

## 1.1 Full ER diagram

```mermaid
erDiagram
    USERS ||--o| USER_PROFILES : "has"
    USERS ||--o{ WORKOUT_SESSIONS : "performs"
    EXERCISES ||--o{ WORKOUT_SESSIONS : "is performed in"
    WORKOUT_SESSIONS ||--o{ SESSION_METRICS : "records"
    WORKOUT_SESSIONS ||--o{ SESSION_FEEDBACK : "generates"

    USERS {
        text id PK "UUID"
        text name "2-100 chars"
        text email UK "lower-case, indexed"
        text password_hash "bcrypt, 12 rounds"
        timestamp created_at
        timestamp updated_at
    }

    USER_PROFILES {
        text id PK "UUID"
        text user_id FK "UNIQUE, cascade delete"
        int age "nullable, 1-150"
        float weight "nullable, kg"
        float height "nullable, cm"
        timestamp created_at
        timestamp updated_at
    }

    EXERCISES {
        text id PK "UUID"
        text dataset_id UK "e.g. squat-001"
        text name
        text category "indexed"
        text body_part "indexed"
        jsonb target_muscles "list"
        text equipment "default bodyweight"
        jsonb instructions "list of steps"
        text description
        text image_path "Cloudinary URL"
        text gif_path "Cloudinary URL"
        boolean is_supported "AI-tracked, indexed"
        text difficulty "beginner/intermediate/advanced"
        timestamp created_at
    }

    WORKOUT_SESSIONS {
        text id PK "UUID"
        text user_id FK "cascade delete"
        text exercise_id FK "restrict delete"
        int target_reps
        int completed_reps
        int correct_reps
        int incorrect_reps
        float average_form_accuracy "0-100"
        int duration_seconds
        timestamp started_at "indexed (user_id, started_at)"
        timestamp completed_at "nullable"
        text session_status "completed / interrupted / active"
        timestamp created_at
    }

    SESSION_METRICS {
        text id PK "UUID"
        text session_id FK "cascade delete"
        text metric_name "e.g. leftKnee_min_deg"
        float metric_value
        timestamp recorded_at
    }

    SESSION_FEEDBACK {
        text id PK "UUID"
        text session_id FK "cascade delete"
        text feedback_type "technique / range_of_motion / positive"
        text feedback_message
        timestamp timestamp
    }
```

## 1.2 Relationship summary

| Parent | Child | Cardinality | Foreign key | On delete |
|---|---|---|---|---|
| users | user_profiles | 1 : 0..1 | `user_profiles.user_id` (unique) | CASCADE |
| users | workout_sessions | 1 : 0..N | `workout_sessions.user_id` | CASCADE |
| exercises | workout_sessions | 1 : 0..N | `workout_sessions.exercise_id` | RESTRICT |
| workout_sessions | session_metrics | 1 : 0..N | `session_metrics.session_id` | CASCADE |
| workout_sessions | session_feedback | 1 : 0..N | `session_feedback.session_id` | CASCADE |

## 1.3 Simplified (Chen-style overview)

```mermaid
flowchart LR
    U[USER] ---|1| R1{has} ---|1| P[PROFILE]
    U ---|1| R2{performs} ---|N| S[WORKOUT SESSION]
    E[EXERCISE] ---|1| R3{used in} ---|N| S
    S ---|1| R4{records} ---|N| M[METRIC]
    S ---|1| R5{generates} ---|N| F[FEEDBACK]
```
