# 06 · Activity Diagrams

Notation: circle = start/end, rounded box = action, diamond = decision, swimlanes = subgraphs.

## 6.1 Complete workout (swimlanes)

```mermaid
flowchart TB
    subgraph ATH["Athlete"]
        A0((Start)) --> A1(Open exercise catalogue)
        A1 --> A2(Select exercise)
        A2 --> A3(Read instructions / watch demo)
        A3 --> A4(Choose target reps)
        A4 --> A5(Tap START EXERCISE)
        A6(Stand in starting position)
        A7(Perform repetitions)
        A8(View summary)
        A8 --> A9{Another set?}
        A9 -->|Yes| A4
        A9 -->|No| A10((End))
    end

    subgraph APP["Mobile app"]
        B1{Camera permission?}
        B2(Request permission)
        B3(Start camera + pose model)
        B4{AI rules exist for exercise?}
        B5(Show 'AI tracking unavailable')
        B6(Validate starting posture)
        B7{Score ≥ 75 % for 1 s?}
        B8(Count reps + score form + feedback)
        B9{Target reached or ended?}
        B10(Build session summary)
        B11(Show summary screen)
    end

    subgraph SRV["Backend"]
        C1(Validate + store session)
        C2[(PostgreSQL)]
    end

    A5 --> B4
    B4 -->|No| B5 --> A10
    B4 -->|Yes| B1
    B1 -->|No| B2 --> B1
    B1 -->|Yes| B3 --> B6
    B6 --> A6 --> B7
    B7 -->|No| B6
    B7 -->|Yes| B8
    B8 --> A7 --> B9
    B9 -->|No| B8
    B9 -->|Yes| B10 --> B11
    B10 --> C1 --> C2
    B11 --> A8
```

## 6.2 Per-frame analysis

```mermaid
flowchart TD
    S((Frame arrives)) --> P{Paused?}
    P -->|Yes| X((Ignore))
    P -->|No| D{Person detected?}
    D -->|No| W(Status: Waiting for person detection) --> E((Next frame))
    D -->|Yes| V{Required landmarks visible<br/>and in frame?}
    V -->|No| H(Show framing hint:<br/>'Move backward…' / 'Adjust camera') --> E
    V -->|Yes| M(Measure angles from world landmarks)
    M --> SM(EMA smoothing, α = 0.5)
    SM --> ST{Stage?}

    ST -->|validating| PS(Compute starting-posture score)
    PS --> PC{Score ≥ 75 %?}
    PC -->|No| RH(Reset hold timer,<br/>show checklist + ghost pose) --> E
    PC -->|Yes| HT{Held ≥ 1 s?}
    HT -->|No| HP(Update hold progress) --> E
    HT -->|Yes| GO(Stage = tracking<br/>'Correct posture detected') --> E

    ST -->|tracking| SG(Get rep signal angle)
    SG --> FSM(RepStateMachine.update)
    FSM --> EV{Rep event?}
    EV -->|completed| SC(Rep score = 0.6 technique + 0.4 ROM)
    SC --> CR{Score ≥ 70?}
    CR -->|Yes| OK(correct rep ++)
    CR -->|No| BAD(incorrect rep ++, record issues)
    OK --> TG
    BAD --> TG
    EV -->|insufficient depth / too fast /<br/>incomplete return / timed out| MSG(Show event message, no count) --> TC
    EV -->|none| TC
    TC(Evaluate technique checks) --> FB(Choose one feedback message,<br/>flag failing joints red) --> E
    TG{reps = target?}
    TG -->|No| TC
    TG -->|Yes| DONE((Stage = complete))
```

## 6.3 Registration and login

```mermaid
flowchart TD
    S((Start)) --> T{Has account?}
    T -->|No| R1(Fill name, email, password, confirm)
    R1 --> R2{Client fields filled?}
    R2 -->|No| R1
    R2 -->|Yes| R3(POST /auth/register)
    R3 --> R4{Server validation OK?}
    R4 -->|No: 400| R5(Show field errors) --> R1
    R4 -->|Yes| R6{Email unique?}
    R6 -->|No: 409| R7(Show 'account exists') --> L1
    R6 -->|Yes| R8(Hash password, create user + profile,<br/>issue JWT)
    R8 --> TK

    T -->|Yes| L1(Enter email + password)
    L1 --> L2(POST /auth/login)
    L2 --> L3{Rate limit OK?}
    L3 -->|No: 429| L4(Show 'try again in 15 min') --> E((End))
    L3 -->|Yes| L5{Credentials valid?}
    L5 -->|No: 401| L6(Show 'Invalid email or password') --> L1
    L5 -->|Yes| TK(Store JWT in secure storage)
    TK --> D(Open Dashboard) --> E
```

## 6.4 Saving a session and offline sync

```mermaid
flowchart TD
    S((Workout ends)) --> B(Build summary: reps, accuracy,<br/>metrics, feedback)
    B --> ST{Ended before target?}
    ST -->|Yes| I(status = interrupted)
    ST -->|No| C(status = completed)
    I --> P
    C --> P(POST /api/workouts)
    P --> N{Request succeeded?}
    N -->|Yes| OK(Show 'Session saved to your history') --> E((End))
    N -->|No| Q(Append to pending_workouts<br/>in SharedPreferences)
    Q --> W(Show 'Saved on this device…') --> E

    S2((Next workout starts)) --> R(syncPendingWorkouts)
    R --> L{Pending items?}
    L -->|No| E2((Done))
    L -->|Yes| U(POST each item)
    U --> RM(Remove uploaded items,<br/>keep failed + newly added) --> E2
```

## 6.5 Profile update

```mermaid
flowchart TD
    S((Open Profile)) --> G(GET /profile)
    G --> SH(Show name, email, age, weight, height)
    SH --> ED{Edit?}
    ED -->|No| E((End))
    ED -->|Yes| F(Change fields) --> SV(PUT /profile)
    SV --> V{Valid ranges?<br/>age 1–150, weight 1–500,<br/>height 50–300}
    V -->|No: 400| ER(Show error) --> F
    V -->|Yes| TX(Transaction: update name,<br/>upsert profile)
    TX --> MSG(Show 'Profile updated successfully!') --> E
```
