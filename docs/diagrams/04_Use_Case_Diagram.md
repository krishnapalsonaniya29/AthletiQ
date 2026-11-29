# 04 · Use Case Diagrams

Mermaid has no native use-case notation, so these are drawn as flowcharts: **actor** = circle, **use case** = rounded box, **system boundary** = box around the use cases.

## 4.1 Main use-case diagram

```mermaid
flowchart LR
    ATH((Athlete))
    NEW((New user))

    subgraph SYS["AthletIQ System"]
        direction TB
        UC1([Register])
        UC2([Login])
        UC3([Logout])
        UC4([View / Edit Profile])
        UC5([View Dashboard])
        UC6([Browse & Search Exercises])
        UC7([View Exercise Details & Demo])
        UC8([Configure Workout - target reps])
        UC9([Perform AI-Tracked Workout])
        UC10([View Workout Summary])
        UC11([View Workout History])
        UC12([View Progress Analytics])
    end

    SRV((Backend server))
    CAM((Camera + Pose model))

    NEW --- UC1
    ATH --- UC2
    ATH --- UC3
    ATH --- UC4
    ATH --- UC5
    ATH --- UC6
    ATH --- UC7
    ATH --- UC8
    ATH --- UC9
    ATH --- UC10
    ATH --- UC11
    ATH --- UC12

    UC9 --- CAM
    UC1 --- SRV
    UC2 --- SRV
    UC4 --- SRV
    UC5 --- SRV
    UC6 --- SRV
    UC10 --- SRV
    UC11 --- SRV
    UC12 --- SRV

    NEW -.->|generalises to| ATH
```

## 4.2 Live workout use cases (include / extend)

```mermaid
flowchart LR
    ATH((Athlete))

    subgraph SYS["AthletIQ · Workout"]
        direction TB
        W([Perform AI-Tracked Workout])
        I1([Grant Camera Permission])
        I2([Detect Body Pose])
        I3([Validate Starting Posture])
        I4([Count Repetitions])
        I5([Score Form per Rep])
        I6([Show Live Feedback])
        I7([Save Session])
        E1([Pause / Resume])
        E2([Switch Camera])
        E3([End Workout Early])
        E4([Queue Session Offline])
        E5([View Animated Demo])
    end

    ATH --- W

    W -.->|include| I1
    W -.->|include| I2
    W -.->|include| I3
    W -.->|include| I4
    W -.->|include| I5
    W -.->|include| I6
    W -.->|include| I7

    E1 -.->|extend| W
    E2 -.->|extend| W
    E3 -.->|extend| W
    E5 -.->|extend| W
    E4 -.->|"extend (server unreachable)"| I7
```

## 4.3 Use-case descriptions

| ID | Use case | Actor | Pre-condition | Main flow | Post-condition / alternatives |
|---|---|---|---|---|---|
| UC1 | Register | New user | App installed | Enter name, email, password, confirm → validate → `POST /auth/register` | Account + empty profile created, logged in. *Alt:* validation error, email exists (409) |
| UC2 | Login | Athlete | Account exists | Enter email/password → `POST /auth/login` → store JWT | Dashboard shown. *Alt:* invalid credentials (401), rate limited (429) |
| UC3 | Logout | Athlete | Logged in | Tap logout → delete token | Login screen |
| UC4 | View / Edit Profile | Athlete | Logged in | `GET /profile` → edit fields → `PUT /profile` | "Profile updated successfully!" *Alt:* invalid ranges (400) |
| UC5 | View Dashboard | Athlete | Logged in | Load overview, weekly, today in parallel | Stats + chart shown |
| UC6 | Browse & Search Exercises | Athlete | Logged in | `GET /exercises` → type in search | Filtered list with AI badge |
| UC7 | View Exercise Details | Athlete | UC6 | `GET /exercises/:id` → show GIF, image, instructions; Watch Demo | Detail shown. *Alt:* media missing → placeholder |
| UC8 | Configure Workout | Athlete | UC7 | Choose 5/10/15/20 or custom reps | Live workout opens |
| UC9 | Perform Workout | Athlete | UC8, camera available | Grant permission → camera + pose start → validate posture → count reps with feedback → target reached | Summary. *Alt:* no tracking rules → "AI tracking unavailable"; permission denied; end early → `interrupted` |
| UC10 | View Summary | Athlete | UC9 finished | Show reps, accuracy, score, joint stats, feedback; `POST /workouts` | Saved. *Alt:* offline → queued |
| UC11 | View History | Athlete | Logged in | `GET /workouts` | Sessions grouped by date |
| UC12 | View Progress | Athlete | Logged in | `GET /analytics/overview`, `/weekly`, `/exercises` | Bar chart + per-exercise accuracy |
